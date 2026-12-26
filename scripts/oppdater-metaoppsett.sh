#!/usr/bin/env sh
set -eu

cd "$(dirname "$0")/.."

# Repoene til andre team havner i <mappe>/<repo>, med én meta-fil per team: .meta-<mappe>.yaml.
# Formatet er <mappe>:<team-slug på GitHub>.
andre_team="risk:risk flex:flex tsm:tsm"

team_repoer() {
  team_id=$(gh api "/orgs/navikt/teams/$1" | jq -r '.id')
  gh api "/teams/$team_id/repos" --paginate | jq -s 'add'
}

team_repoer team-sas \
  | jq --sort-keys -r '{projects: [.[] | select(.archived == false and .name != "sp-sas-meta" and .name != "helsearbeidsgiver-bro-sykepenger" and .name != "vault-iac" and .name != "omrade-helse-etterlevelse-topic") | {(.name | ltrimstr("helse-") | ltrimstr("sykepenger-")):.ssh_url}] | add}' \
  > .meta.yaml
echo "Fant $(jq '.projects | length' .meta.yaml) repoer for team-sas"

for team in $andre_team; do
  mappe=${team%%:*}
  slug=${team#*:}
  team_repoer "$slug" \
    | jq --sort-keys -r --arg mappe "$mappe" '{projects: ([.[] | select(.archived == false and (.role_name == "admin" or .role_name == "maintain")) | {($mappe + "/" + .name):.ssh_url}] | add // {})}' \
    > ".meta-$mappe.yaml"
  echo "Fant $(jq '.projects | length' ".meta-$mappe.yaml") repoer for $slug"
done

for fil in .meta-*.yaml; do
  [ -e "$fil" ] || continue
  mappe=${fil#.meta-}
  mappe=${mappe%.yaml}
  case " $andre_team " in
    *" $mappe:"*) ;;
    *)
      rm "$fil"
      echo "Fjernet $fil fordi $mappe ikke står i andre_team. Klonene i $mappe/ ligger igjen."
      ;;
  esac
done

{
  printf '%s\n' .idea '*.swp' .pull-state .ignored
  jq -r '.projects | keys[] | "/" + .' .meta.yaml
  for team in $andre_team; do
    printf '/%s/\n' "${team%%:*}"
  done
} > .gitignore

./scripts/flytt-omdopte-mapper.sh
