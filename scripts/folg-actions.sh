#!/usr/bin/env bash
#
# Følger GitHub Actions-kjøringene for den siste pushen i repoene som er sjekket ut i sas-meta,
# og sier fra med en linje (og med stemme på macOS) når hvert repo er ferdig.
#
# Uten argumenter følges repoene du har pushet til den siste timen. Skriptet leser det fra
# reflogen til upstream-branchen (update by push), så det ser bare pushes gjort fra denne maskinen.
# Med argumenter følges commiten i @{u} i repoene du nevner (. er metarepoet).
#
# Alle workflowene som startet for commiten, følges, ikke bare én. Et repo er grønt når alle
# kjøringene er ferdige uten feil.
#
# Bruk (fra hvor som helst):
#   scripts/folg-actions.sh                     # repoene du har pushet til den siste timen
#   scripts/folg-actions.sh sp-speil sp-spleis  # bare disse repoene
#   STILLE=1 scripts/folg-actions.sh            # uten stemme
#
# Krever gh (GitHub CLI) og jq.

set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

command -v gh >/dev/null || { echo "Fant ikke gh (GitHub CLI)" >&2; exit 1; }

intervall=15
vent_paa_start=90
siste_push_innen=3600

# Repoene følges parallelt, så en lås hindrer at stemmene snakker i munnen på hverandre
las=$(mktemp -d)/las
trap 'rm -rf "$(dirname "$las")"' EXIT

si() {
  [[ -z "${STILLE:-}" ]] && command -v say >/dev/null || return 0
  until mkdir "$las" 2>/dev/null; do sleep 0.2; done
  say -v Nora "$1"
  rmdir "$las"
}

# Skriver ut sha-en fra siste push hvis den var innen tidsgrensen
sist_pushet() {
  local linje tid
  linje=$(git -C "$1" reflog show --date=unix -1 --format='%H %gd %gs' '@{u}' 2>/dev/null) || return 1
  [[ "$linje" == *"update by push" ]] || return 1
  tid=$(sed -E 's/.*@\{([0-9]+)\}.*/\1/' <<< "$linje")
  (( $(date +%s) - tid <= siste_push_innen )) || return 1
  echo "${linje%% *}"
}

folg() {
  local repo=$1 sha=$2 navn kjoringer ventet=0 feilet
  navn=$([[ "$repo" == . ]] && basename "$PWD" || echo "$repo")

  while true; do
    kjoringer=$(cd "$repo" && gh run list --commit "$sha" --json status,conclusion,workflowName,url 2>/dev/null) || kjoringer='[]'
    if [[ $(jq length <<< "$kjoringer") -eq 0 ]]; then
      if (( ventet >= vent_paa_start )); then
        echo "– $navn: ingen kjøringer for ${sha:0:7}"
        return 0
      fi
    elif [[ $(jq '[.[] | select(.status != "completed")] | length' <<< "$kjoringer") -eq 0 ]]; then
      break
    fi
    sleep "$intervall"
    (( ventet += intervall ))
  done

  feilet=$(jq -r '.[] | select(.conclusion | IN("success", "skipped", "neutral") | not) | "\(.workflowName) (\(.conclusion)): \(.url)"' <<< "$kjoringer")
  if [[ -z "$feilet" ]]; then
    echo "✓ $navn ($(jq -r '[.[].workflowName] | join(", ")' <<< "$kjoringer"))"
    si "$navn grønn"
  else
    echo "✗ $navn"
    while IFS= read -r linje; do echo "    │ $linje"; done <<< "$feilet"
    si "$navn rød"
    return 1
  fi
}

declare -a repoer shaer
if [[ $# -gt 0 ]]; then
  for repo in "${@%/}"; do
    if ! sha=$(git -C "$repo" rev-parse '@{u}' 2>/dev/null); then
      echo "Fant ingen upstream-branch i $repo" >&2
      exit 1
    fi
    repoer+=("$repo"); shaer+=("$sha")
  done
else
  while IFS= read -r repo; do
    [[ -d "$repo/.git" ]] || continue
    sha=$(sist_pushet "$repo") && { repoer+=("$repo"); shaer+=("$sha"); }
  done < <(echo .; jq -r '.projects | keys[]' .meta.yaml)
fi

if [[ ${#repoer[@]} -eq 0 ]]; then
  echo "Fant ingen repoer du har pushet til den siste timen. Nevn repoene du vil følge."
  exit 0
fi

echo "Følger: ${repoer[*]}"

pider=()
for i in "${!repoer[@]}"; do
  folg "${repoer[$i]}" "${shaer[$i]}" &
  pider+=($!)
done

feil=0
for pid in "${pider[@]}"; do
  wait "$pid" || feil=1
done
wait
exit $feil
