#!/usr/bin/env bash
#
# Pusher det som er approved med review-unpushed, i repoene som er sjekket ut i sas-meta.
#
# For hvert repo pushes commiten i refs/approved/<branch> til upstream-branchen, ikke HEAD.
# Commits som er laget etter approve, blir derfor liggende upushet. Repoer der approve ikke
# lenger ligger mellom upstream og HEAD, for eksempel etter amend eller rebase, hoppes over.
# Er approve allerede pushet på annen måte, for eksempel med just push, slettes refen.
# Etter en vellykket push slettes approve-refen.
#
# Bruk (fra hvor som helst):
#   scripts/push-approved.sh                     # alle repoene, også metarepoet
#   scripts/push-approved.sh sp-speil sp-spleis  # bare disse repoene (. er metarepoet)
#   scripts/push-approved.sh --dry-run           # viser bare hva som ville blitt pushet
#   scripts/push-approved.sh --yes               # pusher uten å spørre
#
# Før den spør, leser den opp hvilke repoer som skal pushes. STILLE og STEMME virker som i
# folg-actions.sh.

set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

dry_run=false
assume_yes=false
kandidater=()
for arg in "$@"; do
  case "$arg" in
    --dry-run) dry_run=true ;;
    --yes | -y) assume_yes=true ;;
    -*) echo "Ukjent argument: $arg" >&2; exit 1 ;;
    *) kandidater+=("${arg%/}") ;;
  esac
done

if [[ ${#kandidater[@]} -eq 0 ]]; then
  kandidater=(.)
  while IFS= read -r repo; do kandidater+=("$repo"); done < <(meta --json project list | jq -r '.results[] | select(.project != ".") | .data.path')
fi

navn() {
  [[ "$1" == . ]] && basename "$PWD" || echo "$1"
}

si() {
  [[ -z "${STILLE:-}" ]] && command -v say >/dev/null || return 0
  say ${STEMME:+-v "$STEMME"} "$1"
}

repoer=()
shaer=()
for repo in "${kandidater[@]}"; do
  [[ -e "$repo/.git" ]] || continue
  branch=$(git -C "$repo" symbolic-ref --short -q HEAD) || continue
  approved=$(git -C "$repo" rev-parse -q --verify "refs/approved/$branch") || continue
  upstream=$(git -C "$repo" rev-parse -q --verify '@{u}') || continue
  # Allerede pushet, for eksempel med just push, så refen trengs ikke lenger
  if git -C "$repo" merge-base --is-ancestor "$approved" "$upstream"; then
    $dry_run || git -C "$repo" update-ref -d "refs/approved/$branch" "$approved"
    continue
  fi
  if ! git -C "$repo" merge-base --is-ancestor "$upstream" "$approved" ||
    ! git -C "$repo" merge-base --is-ancestor "$approved" HEAD; then
    echo "Hopper over $(navn "$repo"): commitene er endret etter approve. Kjør review-unpushed på nytt."
    continue
  fi
  repoer+=("$repo")
  shaer+=("$approved")
done

if [[ ${#repoer[@]} -eq 0 ]]; then
  echo "Ingenting approved å pushe."
  exit 0
fi

for i in "${!repoer[@]}"; do
  repo=${repoer[$i]}
  echo
  echo "━━ $(navn "$repo") → $(git -C "$repo" rev-parse --abbrev-ref '@{u}')"
  git -C "$repo" --no-pager log --oneline "@{u}..${shaer[$i]}"
  igjen=$(git -C "$repo" rev-list --count "${shaer[$i]}..HEAD")
  [[ "$igjen" -eq 0 ]] || echo "($igjen $([[ "$igjen" -eq 1 ]] && echo commit || echo commits) etter approve blir liggende)"
done
echo

$dry_run && exit 0

if ! $assume_yes; then
  # «a», «a and b», «a, b and c»
  opplest=$(navn "${repoer[${#repoer[@]}-1]}")
  if [[ ${#repoer[@]} -gt 1 ]]; then
    forste=()
    for repo in "${repoer[@]:0:${#repoer[@]}-1}"; do forste+=("$(navn "$repo")"); done
    printf -v opplest '%s, ' "${forste[@]}"
    opplest="${opplest%, } and $(navn "${repoer[${#repoer[@]}-1]}")"
  fi
  # I bakgrunnen, så du kan svare mens den leser
  si "Push $opplest?" &
  read -r -p "Push ${#repoer[@]} repoer? [y/N] " svar
  [[ "$svar" =~ ^[yYjJ]$ ]] || { echo "Avbrutt."; exit 1; }
fi

feilet=()
for i in "${!repoer[@]}"; do
  repo=${repoer[$i]}
  sha=${shaer[$i]}
  branch=$(git -C "$repo" symbolic-ref --short HEAD)
  remote=$(git -C "$repo" config "branch.$branch.remote")
  maal=$(git -C "$repo" config "branch.$branch.merge")
  if git -C "$repo" push -q "$remote" "$sha:$maal"; then
    git -C "$repo" update-ref -d "refs/approved/$branch" "$sha"
    echo "✓ $(navn "$repo")"
  else
    echo "✗ $(navn "$repo")"
    feilet+=("$(navn "$repo")")
  fi
done

if [[ ${#feilet[@]} -gt 0 ]]; then
  echo
  echo "Push feilet i: ${feilet[*]}"
  exit 1
fi
