#!/usr/bin/env bash
# Puller alle repoene, også metarepoet, og viser commitene som kom inn. Fortsetter når et repo feiler,
# og avslutter med feilkode til slutt hvis noe feilet.
set -uo pipefail

cd "$(dirname "$0")/.."

for_pull=$(mktemp)
trap 'rm -f "$for_pull"' EXIT
meta --json project list | jq -r '.results[].data.path' | while read -r sti; do
  [ -e "$sti/.git" ] && printf '%s\t%s\n' "$sti" "$(git -C "$sti" rev-parse HEAD)"
done > "$for_pull"

pull_ok=true
printf 'Oppdaterer %s repoer for team-sas\n' "$(meta --json project list | jq '[.results[] | select(.project != ".")] | length')"
just --justfile "$PWD/justfile" pull-quiet || pull_ok=false

while IFS=$'\t' read -r sti forrige; do
  commits=$(git -C "$sti" --no-pager log --oneline "$forrige..@{u}" 2>/dev/null)
  [ -z "$commits" ] || printf '\n%s\n%s\n' "$sti" "$commits"
done < "$for_pull"

if ! "$pull_ok"; then
  printf '\nNoen repoer ble ikke oppdatert. Se feilene over.\n' >&2
  exit 1
fi
