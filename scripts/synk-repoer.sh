#!/usr/bin/env sh
# Får mappene til å stemme med .meta.yaml og .meta-<team>.yaml: flytter omdøpte repoer, kloner repoer
# som mangler, og spør før den rydder bort repoer som ikke står der lenger og ikke har noe upushet.
set -eu

cd "$(dirname "$0")/.."

./scripts/flytt-omdopte-mapper.sh

# meta leter bare etter repoer som ikke er med lenger, rett under mappen konfigurasjonen ligger i.
# Hvert team får derfor en midlertidig konfigurasjon i sin egen mappe, med stier relative til den.
configs=.meta.yaml
team_configs=""
trap 'rm -f $team_configs' EXIT
for fil in .meta-*.yaml; do
  [ -e "$fil" ] || continue
  mappe=${fil#.meta-}
  mappe=${mappe%.yaml}
  mkdir -p "$mappe"
  config="$mappe/.meta-synk-$$.yaml"
  team_configs="$team_configs $config"
  meta --no-parent -c "$fil" --json project list \
    | jq --arg mappe "$mappe/" '{projects: ([.results[] | select(.project != ".") | {(.data.path | ltrimstr($mappe)): .data.repo}] | add // {})}' \
    > "$config"
done
configs="$configs$team_configs"

klonet_alt=true
for config in $configs; do
  case $config in
    .meta.yaml) navn=team-sas ;;
    *) navn="${config%%/*}" ;;
  esac
  oppsummering=$(meta --no-parent -c "$config" git update) || klonet_alt=false
  [ -z "$oppsummering" ] || printf '%s\n' "$oppsummering" \
    | sed "s|^Update completed (\([0-9]*\) cloned)\$|Klonet \1 nye repoer for $navn|"
done

kan_fjernes() {
  meta --no-parent -c "$1" --json --dry-run git update --prune-only \
    | jq -e '.results | any(.data.action == "removed")' > /dev/null
}

fjernbare=""
for config in $configs; do
  if kan_fjernes "$config"; then
    meta --no-parent -c "$config" --dry-run git update --prune-only
    fjernbare="$fjernbare $config"
  fi
done

if [ -n "$fjernbare" ] && [ -t 0 ]; then
  printf 'Fjerne repoene som ikke står i .meta.yaml eller .meta-<team>.yaml og ikke har noe upushet? (y/N) '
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
