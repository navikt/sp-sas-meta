# shellcheck shell=sh disable=SC2034
# Felles teamvalg for synk-repomapper.sh og pull.sh. Sources fra rota av metarepoet med `. ./scripts/velg-team.sh`.
# sas er alltid valgt. --team <navn> legger til et team, og --all-teams legger til alle som har en .meta-<team>.yaml.

valgte_team=sas

andre_team() {
  for fil in .meta-*.yaml; do
    [ -e "$fil" ] || continue
    team=${fil#.meta-}
    printf '%s\n' "${team%.yaml}"
  done
}

config_for_team() {
  if [ "$1" = sas ]; then echo .meta.yaml; else echo ".meta-$1.yaml"; fi
}

velg_team() {
  if [ "$1" != sas ] && [ ! -e ".meta-$1.yaml" ]; then
    echo "Kjenner ikke teamet $1. Velg blant: sas $(andre_team | tr '\n' ' ' | sed 's/ $//')" >&2
    exit 2
  fi
  case " $valgte_team " in
    *" $1 "*) ;;
    *) valgte_team="$valgte_team $1" ;;
  esac
}

# Leser et teamflagg fra starten av argumentene og setter forbrukt til hvor mange argumenter det brukte (0 hvis det ikke var et teamflagg).
les_teamflagg() {
  forbrukt=0
  case ${1-} in
    --team)
      if [ $# -lt 2 ]; then
        echo "--team trenger et navn, for eksempel --team risk" >&2
        exit 2
      fi
      velg_team "$2"
      forbrukt=2
      ;;
    --team=*)
      velg_team "${1#--team=}"
      forbrukt=1
      ;;
    --all-teams)
      for team in $(andre_team); do velg_team "$team"; done
      forbrukt=1
      ;;
  esac
}
