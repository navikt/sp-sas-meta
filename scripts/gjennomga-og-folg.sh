#!/usr/bin/env bash
#
# Samler review-unpushed, push-approved og watch-actions i én prosess som du kan ha stående i et
# eget vindu. Skriptet går til du stopper det med Ctrl+C.
#
# folg-actions.sh følger GitHub Actions i bakgrunnen. Hvert 15. sekund ser skriptet etter repoer med
# upushede commits som ikke er approved. Når det har kommet nye, og ingenting har endret seg siden
# forrige sjekk, sier skriptet hvilke repoer det gjelder, og starter gjennomga-upushet.sh av seg selv
# for dem. Etterpå starter push-approved.sh, som spør før den pusher. Ventetiden gjør at
# gjennomgangen ikke starter midt i en serie commits.
# Pushene blir fulgt som andre pushes.
#
# Mens du går gjennom og pusher, holder folg-actions.sh igjen meldingene sine og sier dem når du er
# ferdig. Skipper du et repo eller avslutter med q, starter gjennomgangen ikke på nytt før det kommer
# nye commits.
#
# Bruk (fra hvor som helst):
#   scripts/gjennomga-og-folg.sh                     # alle repoene, også metarepoet
#   scripts/gjennomga-og-folg.sh sp-speil sp-spleis  # bare disse repoene (. er metarepoet)
#
# STILLE og STEMME virker som i folg-actions.sh. Krever gitui, gh og jq.

set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

intervall=15
repoargs=()
[[ $# -gt 0 ]] && repoargs=("${@%/}")

tmp=$(mktemp -d)
export PAUSEFIL="$tmp/pause"
trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$tmp"' EXIT
trap 'exit 0' INT TERM

si() {
  [[ -z "${STILLE:-}" ]] && command -v say >/dev/null || return 0
  say ${STEMME:+-v "$STEMME"} "$1"
}

# Skriver ut «repo HEAD» for hvert repo med noe å gå gjennom
upushet() {
  local repo
  while IFS= read -r repo; do
    echo "$repo $(git -C "$repo" rev-parse HEAD)"
  done < <(scripts/gjennomga-upushet.sh --liste ${repoargs[@]+"${repoargs[@]}"})
}

scripts/folg-actions.sh ${repoargs[@]+"${repoargs[@]}"} &

# Første sjekk kommer etter én runde, så oppstartsmeldingene fra folg-actions.sh er ferdige. Det som
# allerede var der da skriptet startet, gås gjennom da.
gjennomgatt=""
forrige=$(upushet)

while true; do
  # sleep i bakgrunnen, så Ctrl+C og TERM ikke venter på at den er ferdig
  sleep "$intervall" &
  wait $!
  naa=$(upushet)
  if [[ -n "$naa" && "$naa" != "$gjennomgatt" && "$naa" == "$forrige" ]]; then
    repoer=()
    navn=()
    while read -r repo _; do
      repoer+=("$repo")
      [[ "$repo" == . ]] && navn+=("$(basename "$PWD")") || navn+=("$repo")
    done <<< "$naa"
    # «a», «a and b», «a, b and c»
    opplest=${navn[*]: -1}
    if [[ ${#navn[@]} -gt 1 ]]; then
      printf -v opplest '%s, ' "${navn[@]:0:${#navn[@]}-1}"
      opplest="${opplest%, } and ${navn[*]: -1}"
    fi
    touch "$PAUSEFIL"
    echo
    echo "════ Unpushed commits in ${#repoer[@]} $([[ ${#repoer[@]} -eq 1 ]] && echo repo || echo repos): ${navn[*]}"
    si "Unpushed commits to review in $opplest"
    scripts/gjennomga-upushet.sh "${repoer[@]}"
    scripts/push-approved.sh ${repoargs[@]+"${repoargs[@]}"}
    echo "════ Back to watching"
    rm -f "$PAUSEFIL"
    gjennomgatt=$(upushet)
    naa=$gjennomgatt
  fi
  forrige=$naa
done
