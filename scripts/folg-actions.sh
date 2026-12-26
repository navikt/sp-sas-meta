#!/usr/bin/env bash
#
# Følger GitHub Actions-kjøringene for pushene dine i repoene som er sjekket ut i sas-meta, og sier
# fra med en linje (og med stemme på macOS) når hvert repo er ferdig. Skriptet går til du stopper
# det med Ctrl+C, så du kan ha det stående i en egen terminal.
#
# Ved oppstart følges repoene du har pushet til de siste fem minuttene. Med argumenter følges i stedet
# commiten i @{u} i repoene du nevner (. er metarepoet), og bare de repoene overvåkes videre.
# Etterpå ser skriptet etter nye pushes hvert 15. sekund og begynner å følge dem. En ny push til et
# repo som allerede følges, erstatter den forrige. Pushes leses fra reflogen til upstream-branchen
# (update by push), så skriptet ser bare pushes gjort fra denne maskinen.
#
# Når skriptet starter, sier det fra at det følger GitHub Actions. Både da og hver gang det endres
# hvilke repoer det venter på, skriver og leser det opp hvor mange og hvilke det venter på.
#
# Alle workflowene som startet for commiten, følges, ikke bare én. Et repo er grønt når alle
# kjøringene er ferdige uten feil, og ingen nye har dukket opp på to sjekker etter hverandre.
# Deployen er med: i app-repoene er den en jobb i main-workflowen, og GitHub Pages-deployen
# (pages-build-deployment) følges som en egen workflow. Kjøres samme workflow flere ganger for
# commiten, teller bare den siste. Workflows som startes senere av workflow_run, kommer ikke med.
# Feiler gh tre ganger på rad, for eksempel fordi du er logget ut, meldes repoet som feil.
#
# Bruk (fra hvor som helst):
#   scripts/folg-actions.sh                     # alle repoene
#   scripts/folg-actions.sh sp-speil sp-spleis  # bare disse repoene
#   STILLE=1 scripts/folg-actions.sh            # uten stemme
#   STEMME=Nora scripts/folg-actions.sh         # med en annen stemme enn systemstemmen
#
# Er PAUSEFIL satt og fila finnes, holder skriptet igjen alle meldinger og venter med å følge nye
# pushes til fila er borte. Kjøringene det allerede følger, følges videre. gjennomga-og-folg.sh bruker
# dette mens du går gjennom commits.
#
# Utskriften og opplesingen er på engelsk. Uten STEMME brukes systemstemmen. De beste stemmene er
# Siri-stemmene, som du velger under Systeminnstillinger → Tilgjengelighet → Opplest innhold →
# Systemstemme. say -v kan ikke velge dem.
#
# Krever gh (GitHub CLI) og jq.

set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

command -v gh >/dev/null || { echo "gh (GitHub CLI) not found" >&2; exit 1; }
command -v jq >/dev/null || { echo "jq not found" >&2; exit 1; }

intervall=15
vent_paa_start=90
maks_gh_feil=3
siste_push_innen=300

tmp=$(mktemp -d)
trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$tmp"' EXIT
trap 'exit 0' INT TERM

navn() {
  [[ "$1" == . ]] && basename "$PWD" || echo "$1"
}

si() {
  [[ -z "${STILLE:-}" ]] && command -v say >/dev/null || return 0
  say ${STEMME:+-v "$STEMME"} "$1"
}

# Skriver ut «tid sha» for siste push til upstream-branchen, eventuelt bare hvis den er nyere enn $2
# sekunder. Leser hele reflogen, så en pull eller fetch etter pushen ikke skjuler den.
sist_pushet() {
  local repo=$1 innen=${2:-} sha ref melding tid na
  na=$(date +%s)
  while read -r sha ref melding; do
    tid=$(sed -E 's/.*@\{([0-9]+)\}.*/\1/' <<< "$ref")
    [[ -n "$innen" ]] && (( na - tid > innen )) && return 1
    [[ "$melding" == "update by push" ]] && { echo "$tid $sha"; return 0; }
  done < <(git -C "$repo" reflog show --date=unix --format='%H %gd %gs' '@{u}' 2>/dev/null)
  return 1
}

# Følger kjøringene for commiten $2 i repoet $1. Skriver resultatet til stdout og det som skal
# leses opp, til variabelen stemme.
folg() {
  local repo=$1 sha=$2 navn kjoringer ventet=0 feilet gh_feil=0 antall ferdig_sist=-1 gh_logg
  navn=$(navn "$repo")
  gh_logg=$(mktemp "$tmp/gh.XXXXXX")

  while true; do
    if ! kjoringer=$(cd "$repo" && gh run list --commit "$sha" --json status,conclusion,workflowName,url,createdAt 2>"$gh_logg"); then
      if (( ++gh_feil >= maks_gh_feil )); then
        echo "✗ $navn: gh failed"
        while IFS= read -r linje; do echo "    │ $linje"; done < "$gh_logg"
        stemme="$navn failed"
        return 1
      fi
    else
      gh_feil=0
      # Dependabot Updates startes av Dependabot, ikke av pushen. Den har event dynamic, men det har
      # også pages-build-deployment, så filtrer på navnet. Kjøres en workflow flere ganger for samme
      # commit, for eksempel når Pages avbryter en kjøring og starter en ny, teller bare den siste.
      kjoringer=$(jq '[.[] | select(.workflowName != "Dependabot Updates")] | group_by(.workflowName) | map(max_by(.createdAt))' <<< "$kjoringer")
      antall=$(jq length <<< "$kjoringer")
      if (( antall == 0 )); then
        if (( ventet >= vent_paa_start )); then
          echo "– $navn: no runs for ${sha:0:7}"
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
    stemme="$navn green"
  else
    echo "✗ $navn"
    while IFS= read -r linje; do echo "    │ $linje"; done <<< "$feilet"
    stemme="$navn red"
    return 1
  fi
}

# Repoene som overvåkes. For repo nummer i er siste_push_tid[i] tiden for den siste pushen skriptet
# har fulgt, eller oppstartstiden, og pid[i] er prosessen som følger repoet, eller tom når repoet
# ikke følges.
repoer=()
siste_push_tid=()
pid=()
oppstart=$(date +%s)

stopp() {
  local i=$1
  [[ -n "${pid[$i]}" ]] && kill "${pid[$i]}" 2>/dev/null
  pid[i]=""
  rm -f "$tmp/ut.$i" "$tmp/stemme.$i" "$tmp/ferdig.$i"
}

start() {
  local i=$1 sha=$2
  stopp "$i"
  echo "→ $(navn "${repoer[$i]}") (${sha:0:7})"
  {
    stemme=""
    folg "${repoer[$i]}" "$sha" > "$tmp/ut.$i"
    printf '%s' "$stemme" > "$tmp/stemme.$i"
    touch "$tmp/ferdig.$i"
  } &
  pid[i]=$!
}

# Skriver ut og leser opp resultatet for repoene som er ferdige. Returnerer 1 hvis ingen var det.
meld_ferdige() {
  local i stemme ingen=1
  for i in "${!repoer[@]}"; do
    [[ -n "${pid[$i]}" && -e "$tmp/ferdig.$i" ]] || continue
    wait "${pid[$i]}" 2>/dev/null
    cat "$tmp/ut.$i"
    stemme=$(cat "$tmp/stemme.$i")
    pid[i]=""
    rm -f "$tmp/ut.$i" "$tmp/stemme.$i" "$tmp/ferdig.$i"
    [[ -n "$stemme" ]] && si "$stemme"
    ingen=0
  done
  return $ingen
}

# Begynner å følge nye pushes. Returnerer 1 hvis det ikke var noen.
folg_nye_pushes() {
  local i push tid ingen=1
  for i in "${!repoer[@]}"; do
    push=$(sist_pushet "${repoer[$i]}") || continue
    tid=${push%% *}
    # Etter et branchbytte peker @{u} på en annen branch, og siste push dit kan være gammel
    (( tid > siste_push_tid[i] )) || continue
    siste_push_tid[i]=$tid
    start "$i" "${push#* }"
    ingen=0
  done
  return $ingen
}

# Skriver ut og leser opp hvor mange og hvilke repoer skriptet venter på, med $1 først i opplesingen
meld_venter() {
  local i venter=() innledning=${1:-} opplest
  for i in "${!repoer[@]}"; do
    [[ -n "${pid[$i]}" ]] && venter+=("$(navn "${repoer[$i]}")")
  done
  if [[ ${#venter[@]} -eq 0 ]]; then
    echo "  … waiting for none, watching for new pushes"
    si "${innledning}Waiting for none"
  else
    echo "  … waiting for ${#venter[@]}: ${venter[*]}"
    # «a», «a and b», «a, b and c»
    opplest=${venter[*]: -1}
    if [[ ${#venter[@]} -gt 1 ]]; then
      printf -v opplest '%s, ' "${venter[@]:0:${#venter[@]}-1}"
      opplest="${opplest%, } and ${venter[*]: -1}"
    fi
    si "${innledning}Waiting for ${#venter[@]}: $opplest"
  fi
}

if [[ $# -gt 0 ]]; then
  for repo in "${@%/}"; do
    if ! sha=$(git -C "$repo" rev-parse '@{u}' 2>/dev/null); then
      echo "No upstream branch in $repo" >&2
      exit 1
    fi
    i=${#repoer[@]}
    repoer+=("$repo"); siste_push_tid+=("$oppstart"); pid+=("")
    start "$i" "$sha"
  done
else
  while IFS= read -r repo; do
    [[ -e "$repo/.git" ]] || continue
    i=${#repoer[@]}
    repoer+=("$repo"); siste_push_tid+=("$oppstart"); pid+=("")
    push=$(sist_pushet "$repo" "$siste_push_innen") && start "$i" "${push#* }"
  done < <(echo .; meta --json project list | jq -r '.results[] | select(.project != ".") | .data.path')
fi

meld_venter "Watching GitHub Actions. "

while true; do
  # sleep i bakgrunnen, så Ctrl+C og TERM ikke venter på at den er ferdig
  sleep "$intervall" &
  wait $!
  [[ -n "${PAUSEFIL:-}" && -e "$PAUSEFIL" ]] && continue
  endret=0
  meld_ferdige && endret=1
  folg_nye_pushes && endret=1
  (( endret )) && meld_venter
done
