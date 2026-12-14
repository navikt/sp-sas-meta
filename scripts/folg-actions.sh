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
# kjøringene er ferdige uten feil, og ingen nye har dukket opp på to sjekker etter hverandre.
# Workflows som startes senere av workflow_run, for eksempel en egen deploy, kommer ikke med.
# Feiler gh tre ganger på rad, for eksempel fordi du er logget ut, meldes repoet som feil.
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
maks_gh_feil=3
siste_push_innen=3600

# Repoene følges parallelt, så en lås hindrer at stemmene snakker i munnen på hverandre
tmp=$(mktemp -d)
las="$tmp/las"
trap 'rm -rf "$tmp"' EXIT

navn() {
  [[ "$1" == . ]] && basename "$PWD" || echo "$1"
}

# Skriver ut resultatet for repo nummer $1 sammen med repoene som ikke er ferdige ennå
vis_resultat() {
  local i gjenstaende=()
  until mkdir "$tmp/ferdiglas" 2>/dev/null; do sleep 0.1; done
  cat "$tmp/ut.$1"
  touch "$tmp/ferdig.$1"
  for i in "${!repoer[@]}"; do
    [[ -e "$tmp/ferdig.$i" ]] || gjenstaende+=("$(navn "${repoer[$i]}")")
  done
  if [[ ${#gjenstaende[@]} -gt 0 ]]; then
    echo "  … venter på ${#gjenstaende[@]}: ${gjenstaende[*]}"
  fi
  rmdir "$tmp/ferdiglas"
}

si() {
  [[ -z "${STILLE:-}" ]] && command -v say >/dev/null || return 0
  until mkdir "$las" 2>/dev/null; do sleep 0.2; done
  say -v Nora "$1"
  rmdir "$las"
}

# Skriver ut sha-en fra siste push innen tidsgrensen. Leser hele reflogen, så en pull eller
# fetch etter pushen ikke skjuler den.
sist_pushet() {
  local sha ref melding tid na
  na=$(date +%s)
  while read -r sha ref melding; do
    tid=$(sed -E 's/.*@\{([0-9]+)\}.*/\1/' <<< "$ref")
    (( na - tid <= siste_push_innen )) || return 1
    [[ "$melding" == "update by push" ]] && { echo "$sha"; return 0; }
  done < <(git -C "$1" reflog show --date=unix --format='%H %gd %gs' '@{u}' 2>/dev/null)
  return 1
}

folg() {
  local repo=$1 sha=$2 navn kjoringer ventet=0 feilet gh_feil=0 antall ferdig_sist=-1 gh_logg
  navn=$(navn "$repo")
  gh_logg=$(mktemp "$tmp/gh.XXXXXX")

  while true; do
    if ! kjoringer=$(cd "$repo" && gh run list --commit "$sha" --json status,conclusion,workflowName,url,event 2>"$gh_logg"); then
      if (( ++gh_feil >= maks_gh_feil )); then
        echo "✗ $navn: gh feilet"
        while IFS= read -r linje; do echo "    │ $linje"; done < "$gh_logg"
        stemme="$navn feil"
        return 1
      fi
    else
      gh_feil=0
      # Dependabot Updates (event dynamic) startes av Dependabot, ikke av pushen
      kjoringer=$(jq '[.[] | select(.event != "dynamic")]' <<< "$kjoringer")
      antall=$(jq length <<< "$kjoringer")
      if (( antall == 0 )); then
        if (( ventet >= vent_paa_start )); then
          echo "– $navn: ingen kjøringer for ${sha:0:7}"
          return 0
        fi
      elif [[ $(jq '[.[] | select(.status != "completed")] | length' <<< "$kjoringer") -eq 0 ]]; then
        # En workflow kan bli registrert etter at de andre er ferdige, så vent én runde til
        (( antall == ferdig_sist )) && break
        ferdig_sist=$antall
      else
        ferdig_sist=-1
      fi
    fi
    sleep "$intervall"
    (( ventet += intervall ))
  done

  feilet=$(jq -r '.[] | select(.conclusion | IN("success", "skipped", "neutral") | not) | "\(.workflowName) (\(.conclusion)): \(.url)"' <<< "$kjoringer")
  if [[ -z "$feilet" ]]; then
    echo "✓ $navn ($(jq -r '[.[].workflowName] | unique | join(", ")' <<< "$kjoringer"))"
    stemme="$navn grønn"
  else
    echo "✗ $navn"
    while IFS= read -r linje; do echo "    │ $linje"; done <<< "$feilet"
    stemme="$navn rød"
    return 1
  fi
}

repoer=()
shaer=()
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
    [[ -e "$repo/.git" ]] || continue
    sha=$(sist_pushet "$repo") && { repoer+=("$repo"); shaer+=("$sha"); }
  done < <(echo .; jq -r '.projects | keys[]' .meta.yaml)
fi

if [[ ${#repoer[@]} -eq 0 ]]; then
  echo "Fant ingen repoer du har pushet til den siste timen. Nevn repoene du vil følge."
  exit 0
fi

visningsnavn=()
for repo in "${repoer[@]}"; do visningsnavn+=("$(navn "$repo")"); done
echo "Følger ${#repoer[@]}: ${visningsnavn[*]}"

pider=()
for i in "${!repoer[@]}"; do
  {
    stemme=""
    folg "${repoer[$i]}" "${shaer[$i]}" > "$tmp/ut.$i"
    status=$?
    vis_resultat "$i"
    [[ -n "$stemme" ]] && si "$stemme"
    exit $status
  } &
  pider+=($!)
done

feil=0
for pid in "${pider[@]}"; do
  wait "$pid" || feil=1
done
exit $feil
