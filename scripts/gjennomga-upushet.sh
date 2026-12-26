#!/usr/bin/env bash
#
# Går gjennom upushede commits ett repo om gangen i gitui, i repoene som er sjekket ut i sas-meta.
# For hvert repo med upushede commits vises commitene, og du velger med én tast (uten Enter):
#   g  åpner repoet i gitui, og du får spørsmålet på nytt når du lukker gitui
#   a  approve: merker commitene som gjennomgått og går videre
#   s  skip: går videre uten å merke noe, så repoet kommer med igjen neste gang
#   q  avslutter
#
# Approve lagrer HEAD i den lokale refen refs/approved/<branch>, som git push ikke tar med.
# Repoer der alt er approved, hoppes over. Kommer det nye commits etterpå, vises bare de nye.
# Angre en approve med: git update-ref -d refs/approved/<branch>
#
# Med --liste skrives bare repoene som har noe å gå gjennom, ut, én per linje, uten gjennomgang.
#
# Bruk (fra hvor som helst):
#   scripts/gjennomga-upushet.sh                     # alle repoene, også metarepoet
#   scripts/gjennomga-upushet.sh sp-speil sp-spleis  # bare disse repoene (. er metarepoet)
#   scripts/gjennomga-upushet.sh --liste             # bare list repoene
#
# Krever gitui (brew install gitui) og jq.

set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

liste=false
if [[ "${1:-}" == --liste ]]; then
  liste=true
  shift
fi

$liste || command -v gitui >/dev/null || { echo "Fant ikke gitui. Installer med: brew install gitui" >&2; exit 1; }

if [[ $# -gt 0 ]]; then
  kandidater=("${@%/}")
else
  kandidater=(.)
  while IFS= read -r repo; do kandidater+=("$repo"); done < <(meta --json project list | jq -r '.results[] | select(.project != ".") | .data.path')
fi

approved_ref() {
  local branch
  branch=$(git -C "$1" symbolic-ref --short -q HEAD) || return 1
  echo "refs/approved/$branch"
}

# Skriver ut commiten de nye commitene skal vises fra: den approvede hvis den ligger
# mellom upstream og HEAD, ellers upstream
vis_fra() {
  local ref approved
  if ref=$(approved_ref "$1") && approved=$(git -C "$1" rev-parse -q --verify "$ref") &&
    git -C "$1" merge-base --is-ancestor '@{u}' "$approved" 2>/dev/null &&
    git -C "$1" merge-base --is-ancestor "$approved" HEAD; then
    echo "$approved"
  else
    git -C "$1" rev-parse '@{u}'
  fi
}

repoer=()
ferdige=()
for repo in "${kandidater[@]}"; do
  [[ -e "$repo/.git" ]] || continue
  [[ -n "$(git -C "$repo" log --oneline '@{u}..HEAD' 2>/dev/null)" ]] || continue
  if [[ "$(vis_fra "$repo")" == "$(git -C "$repo" rev-parse HEAD)" ]]; then
    ferdige+=("$repo")
  else
    repoer+=("$repo")
  fi
done

if $liste; then
  [[ ${#repoer[@]} -gt 0 ]] && printf '%s\n' "${repoer[@]}"
  exit 0
fi

[[ ${#ferdige[@]} -gt 0 ]] && echo "Allerede approved: ${ferdige[*]}"

if [[ ${#repoer[@]} -eq 0 ]]; then
  echo "Ingen upushede commits å gå gjennom."
  exit 0
fi

vis() {
  local repo=$1 fra
  fra=$(vis_fra "$repo")
  if [[ "$fra" != "$(git -C "$repo" rev-parse '@{u}')" ]]; then
    echo "Approved til ${fra:0:7}. Nye commits:"
  fi
  git -C "$repo" --no-pager log --oneline --stat "$fra..HEAD"
}

for i in "${!repoer[@]}"; do
  repo=${repoer[$i]}
  navn=$([[ "$repo" == . ]] && basename "$PWD" || echo "$repo")
  echo
  echo "━━ $navn ($((i + 1))/${#repoer[@]})"
  vis "$repo"
  head=$(git -C "$repo" rev-parse HEAD)
  while true; do
    printf "g: gitui · a: approve · s: skip · q: quit › "
    read -r -n 1 svar || { echo; exit 1; }
    echo
    case "$svar" in
      q) exit 0 ;;
      s) break ;;
      a)
        if ! ref=$(approved_ref "$repo"); then
          echo "HEAD er ikke på en branch, så $navn kan ikke approves."
          continue
        fi
        if git -C "$repo" update-ref -m "approved i review-unpushed" "$ref" "$head"; then
          echo "✓ approved $navn til ${head:0:7}"
          break
        fi
        echo "Fikk ikke lagret approve i $navn."
        ;;
      g)
        (cd "$repo" && gitui)
        if [[ "$(git -C "$repo" rev-parse HEAD)" != "$head" ]]; then
          echo "HEAD er endret i gitui:"
          vis "$repo"
          head=$(git -C "$repo" rev-parse HEAD)
        fi
        ;;
    esac
  done
done
