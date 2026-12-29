#!/usr/bin/env sh
# Flytter lokale repomapper til nøkkelen i .meta.yaml eller .meta-<team>.yaml når et repo har byttet navn,
# og setter origin til URL-en derfra. Kjøres fra rota av metarepoet. Repoer flyttes aldri mellom teammappene.
# Bruk: flytt-omdopte-mapper.sh [--dry-run] [område ...], der et område er . for våre repoer eller navnet på en teammappe.
# Uten områder ser skriptet i alle. --dry-run viser hva som ville blitt flyttet, uten å endre noe.
set -eu

dry_run=false
if [ "${1-}" = --dry-run ]; then
  dry_run=true
  shift
fi

nokkel_for_url() {
  printf '%s\n' "$prosjekter" | jq -r --arg url "$1" '.[] | select(.repo == $url) | .path'
}

if [ $# -gt 0 ]; then
  omrader="$*"
else
  omrader=.
  for fil in .meta-*.yaml; do
    [ -e "$fil" ] || continue
    omrade=${fil#.meta-}
    omrader="$omrader ${omrade%.yaml}"
  done
fi

prosjekter=$(for config in .meta.yaml .meta-*.yaml; do
  [ -e "$config" ] && meta -c "$config" --json project list
done | jq -s '[.[].results[] | select(.project != ".") | .data]')

reponavn() {
  printf '%s' "$1" | sed -E 's#^.*github\.com[:/]##; s#\.git$##'
}

for git_mappe in $(for omrade in $omrader; do printf '%s\n' "$omrade"/*/.git; done); do
  [ -d "$git_mappe" ] || continue
  mappe=${git_mappe%/.git}
  mappe=${mappe#./}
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
  [ "$(dirname "$mappe")" = "$(dirname "$nokkel")" ] || continue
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
    if "$dry_run"; then
      echo "Ville flyttet $mappe til $nokkel og satt origin til $ny_url"
      continue
    fi
    mv "$mappe" "$nokkel"
    echo "Flyttet $mappe til $nokkel"
  fi
  if "$dry_run"; then
    echo "Ville satt origin i $nokkel til $ny_url"
    continue
  fi
  git -C "$nokkel" remote set-url origin "$ny_url"
  echo "Satte origin i $nokkel til $ny_url"
done
