#!/usr/bin/env bash
# Henter endringene i våre repoer og metarepoet, og i repoene til teamene du velger med --team eller --all-teams, og viser
# commitene som kom inn. --quiet viser bare feilene. Sier fra om repoer i listene som ikke er klonet, men kloner
# dem ikke. Fortsetter når et repo feiler, og avslutter med feilkode til slutt hvis noe feilet.
set -uo pipefail

cd "$(dirname "$0")/.." || exit
. ./scripts/velg-team.sh

quiet=false
while [ $# -gt 0 ]; do
  les_teamflagg "$@"
  if [ "$forbrukt" -gt 0 ]; then
    shift "$forbrukt"
    continue
  fi
  case $1 in
    --quiet) quiet=true ;;
    *)
      echo "Ukjent argument: $1. Bruk --team <navn>, --all-teams eller --quiet." >&2
      exit 2
      ;;
  esac
  shift
done

for_pull=$(mktemp)
trap 'rm -f "$for_pull"' EXIT
pull_ok=true
mangler=""

for team in $valgte_team; do
  config=$(config_for_team "$team")
  unntak=()
  [ "$team" = sas ] || unntak+=(--exclude .)
  antall=0
  while IFS=$'\t' read -r prosjekt sti; do
    if [ ! -e "$sti/.git" ]; then
      unntak+=(--exclude "$prosjekt")
      mangler="$mangler $team:$sti"
      continue
    fi
    [ "$prosjekt" = . ] || antall=$((antall + 1))
    printf '%s\t%s\n' "$sti" "$(git -C "$sti" rev-parse HEAD)" >> "$for_pull"
  done < <(meta --no-parent -c "$config" --json project list \
    | jq -r --arg team "$team" '.results[] | select($team == "sas" or .project != ".") | [.project, .data.path] | @tsv')

  printf 'Oppdaterer %s repoer for %s\n' "$antall" "$team"
  meta --no-parent -c "$config" --parallel ${unntak[@]+"${unntak[@]}"} git pull --quiet --all --rebase --autostash || pull_ok=false
done

if ! "$quiet"; then
  while IFS=$'\t' read -r sti forrige; do
    commits=$(git -C "$sti" --no-pager log --oneline "$forrige..@{u}" 2>/dev/null)
    [ -z "$commits" ] || printf '\n%s\n%s\n' "$sti" "$commits"
  done < "$for_pull"
fi

if [ -n "$mangler" ]; then
  printf '\nDisse repoene er ikke klonet:\n' >&2
  team_som_mangler=""
  for oppforing in $mangler; do
    printf '  %s\n' "${oppforing#*:}" >&2
    team=${oppforing%%:*}
    case " $team_som_mangler " in
      *" $team "*) ;;
      *) team_som_mangler="$team_som_mangler $team" ;;
    esac
  done
  flagg=""
  for team in $team_som_mangler; do
    [ "$team" = sas ] || flagg="$flagg --team $team"
  done
  printf 'Kjør just sync-repo-folders%s for å klone dem.\n' "$flagg" >&2
fi

if ! "$pull_ok"; then
  printf '\nNoen repoer ble ikke oppdatert. Se feilene over.\n' >&2
  exit 1
fi
