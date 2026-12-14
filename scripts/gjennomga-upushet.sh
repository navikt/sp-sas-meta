#!/usr/bin/env bash
#
# Går gjennom upushede commits ett repo om gangen i gitui, i repoene som er sjekket ut i sas-meta.
# For hvert repo med upushede commits vises commitene, og så åpnes repoet i gitui. Når du lukker
# gitui (q), går skriptet videre til neste repo. Repoer uten upushede commits hoppes over.
#
# Bruk (fra hvor som helst):
#   scripts/gjennomga-upushet.sh                     # alle repoene, også metarepoet
#   scripts/gjennomga-upushet.sh sp-speil sp-spleis  # bare disse repoene (. er metarepoet)
#
# Krever gitui (brew install gitui) og jq.

set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

command -v gitui >/dev/null || { echo "Fant ikke gitui. Installer med: brew install gitui" >&2; exit 1; }

if [[ $# -gt 0 ]]; then
  kandidater=("${@%/}")
else
  kandidater=(.)
  while IFS= read -r repo; do kandidater+=("$repo"); done < <(jq -r '.projects | keys[]' .meta.yaml)
fi

repoer=()
for repo in "${kandidater[@]}"; do
  [[ -e "$repo/.git" ]] || continue
  [[ -n "$(git -C "$repo" log --oneline '@{u}..HEAD' 2>/dev/null)" ]] && repoer+=("$repo")
done

if [[ ${#repoer[@]} -eq 0 ]]; then
  echo "Ingen upushede commits."
  exit 0
fi

for i in "${!repoer[@]}"; do
  repo=${repoer[$i]}
  navn=$([[ "$repo" == . ]] && basename "$PWD" || echo "$repo")
  echo
  echo "━━ $navn ($((i + 1))/${#repoer[@]})"
  git -C "$repo" --no-pager log --oneline --stat '@{u}..HEAD'
  printf "Enter åpner gitui, s hopper over, q avslutter: "
  read -r svar < /dev/tty || { echo; echo "Trenger en terminal for å spørre." >&2; exit 1; }
  case "$svar" in
    q) exit 0 ;;
    s) continue ;;
    *) (cd "$repo" && gitui) ;;
  esac
done
