#!/usr/bin/env sh
# Flytter lokale repomapper til nøkkelen i .meta.yaml når et repo har byttet navn,
# og setter origin til URL-en i .meta.yaml. Kjøres fra rota av metarepoet.
set -eu

nokkel_for_url() {
  jq -r --arg url "$1" '.projects | to_entries[] | select(.value == $url) | .key' .meta.yaml
}

reponavn() {
  printf '%s' "$1" | sed -E 's#^.*github\.com[:/]##; s#\.git$##'
}

for git_mappe in */.git; do
  [ -d "$git_mappe" ] || continue
  mappe=${git_mappe%/.git}
  gammel_url=$(git -C "$mappe" remote get-url origin 2>/dev/null) || continue
  if [ "$(nokkel_for_url "$gammel_url")" = "$mappe" ]; then
    continue
  fi
  gammelt_reponavn=$(reponavn "$gammel_url")
  if ! ny_url=$(gh api "repos/$gammelt_reponavn" --jq .ssh_url 2>/dev/null); then
    echo "Sjekker ikke $mappe: fant ikke $gammelt_reponavn på GitHub." >&2
    continue
  fi
  nokkel=$(nokkel_for_url "$ny_url")
  [ -n "$nokkel" ] || continue
  if [ "$mappe" = "$nokkel" ] && [ "$gammelt_reponavn" = "$(reponavn "$ny_url")" ]; then
    continue
  fi
  if [ "$mappe" != "$nokkel" ]; then
    if [ -n "$(git -C "$mappe" status --porcelain)" ]; then
      echo "Flytter ikke $mappe til $nokkel: $mappe har ucommittede endringer. Commit eller stash dem og kjør skriptet på nytt." >&2
      continue
    fi
    if [ -e "$nokkel" ]; then
      echo "Flytter ikke $mappe til $nokkel: $nokkel finnes fra før. Flytt eller slett en av dem for hånd." >&2
      continue
    fi
    mv "$mappe" "$nokkel"
    echo "Flyttet $mappe til $nokkel"
  fi
  git -C "$nokkel" remote set-url origin "$ny_url"
  echo "Satte origin i $nokkel til $ny_url"
done
