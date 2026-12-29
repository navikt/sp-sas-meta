#!/usr/bin/env sh
# Får mappene til å stemme med .meta.yaml, og med .meta-<team>.yaml for teamene du velger med --team eller --all-teams:
# flytter omdøpte repoer, kloner repoer som mangler, og spør før den rydder bort repoer som ikke står der lenger og
# ikke har noe upushet. Mappene til team du ikke velger, blir ikke rørt. --dry-run viser hva som ville skjedd.
set -eu

cd "$(dirname "$0")/.."
. ./scripts/velg-team.sh

dry_run=""
while [ $# -gt 0 ]; do
  les_teamflagg "$@"
  if [ "$forbrukt" -gt 0 ]; then
    shift "$forbrukt"
    continue
  fi
  case $1 in
    --dry-run) dry_run=--dry-run ;;
    *)
      echo "Ukjent argument: $1. Bruk --team <navn>, --all-teams eller --dry-run." >&2
      exit 2
      ;;
  esac
  shift
done

omrader=""
for team in $valgte_team; do
  if [ "$team" = sas ]; then omrader="$omrader ."; else omrader="$omrader $team"; fi
done
# shellcheck disable=SC2086
./scripts/flytt-omdopte-mapper.sh $dry_run $omrader

klonet_alt=true
for team in $valgte_team; do
  config=$(config_for_team "$team")
  if [ -n "$dry_run" ]; then
    meta --no-parent -c "$config" --dry-run git update
    continue
  fi
  oppsummering=$(meta --no-parent -c "$config" git update) || klonet_alt=false
  [ -z "$oppsummering" ] || printf '%s\n' "$oppsummering" \
    | sed "s|^Update completed (\([0-9]*\) cloned)\$|Klonet \1 nye repoer for $team|"
done

# meta leter bare etter repoer som ikke er med lenger, rett under mappen konfigurasjonen ligger i.
# Hvert team får derfor en midlertidig konfigurasjon i sin egen mappe, med stier relative til den.
prune_configs=.meta.yaml
midlertidige=""
trap 'rm -f $midlertidige' EXIT
for team in $valgte_team; do
  [ "$team" != sas ] && [ -d "$team" ] || continue
  config="$team/.meta-synk-$$.yaml"
  midlertidige="$midlertidige $config"
  meta --no-parent -c ".meta-$team.yaml" --json project list \
    | jq --arg mappe "$team/" '{projects: ([.results[] | select(.project != ".") | {(.data.path | ltrimstr($mappe)): .data.repo}] | add // {})}' \
    > "$config"
  prune_configs="$prune_configs $config"
done

kan_fjernes() {
  meta --no-parent -c "$1" --json --dry-run git update --prune-only \
    | jq -e '.results | any(.data.action == "removed")' > /dev/null
}

fjernbare=""
for config in $prune_configs; do
  if kan_fjernes "$config"; then
    meta --no-parent -c "$config" --dry-run git update --prune-only
    fjernbare="$fjernbare $config"
  fi
done

if [ -n "$fjernbare" ] && [ -z "$dry_run" ] && [ -t 0 ]; then
  printf 'Fjerne repoene som ikke står i listene lenger og ikke har noe upushet? (y/N) '
  read -r svar
  if [ "$svar" = "y" ]; then
    for config in $fjernbare; do
      meta --no-parent -c "$config" git update --prune-only
    done
  fi
fi

if ! "$klonet_alt"; then
  echo "Noen repoer ble ikke klonet. Se feilene over." >&2
  exit 1
fi
