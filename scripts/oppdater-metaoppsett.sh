#!/usr/bin/env sh
# Henter repolistene fra GitHub og skriver .meta.yaml, .meta-<team>.yaml og .gitignore. Endrer ikke mappene;
# det gjør synk-repomapper.sh. Med --check skrives ingenting, og skriptet feiler hvis listene ikke stemmer med GitHub.
set -eu

cd "$(dirname "$0")/.."

sjekk=false
case ${1-} in
  "") ;;
  --check) sjekk=true ;;
  *)
    echo "Ukjent argument: $1. Bruk --check for å sjekke uten å skrive." >&2
    exit 2
    ;;
esac

if "$sjekk"; then
  ut=$(mktemp -d)
  trap 'rm -rf "$ut"' EXIT
else
  ut=.
fi

# Repoene til andre team havner i <mappe>/<repo>, med én meta-fil per team: .meta-<mappe>.yaml.
# Formatet er <mappe>:<team-slug på GitHub>.
andre_team="risk:risk flex:flex tsm:tsm"

team_repoer() {
  team_id=$(gh api "/orgs/navikt/teams/$1" | jq -r '.id')
  gh api "/teams/$team_id/repos" --paginate | jq -s 'add'
}

team_repoer team-sas \
  | jq --sort-keys -r '{projects: [.[] | select(.archived == false and .name != "sp-sas-meta" and .name != "helsearbeidsgiver-bro-sykepenger" and .name != "vault-iac" and .name != "omrade-helse-etterlevelse-topic") | {(.name | ltrimstr("helse-") | ltrimstr("sykepenger-")):.ssh_url}] | add}' \
  > "$ut/.meta.yaml"
echo "Fant $(jq '.projects | length' "$ut/.meta.yaml") repoer for team-sas"

for team in $andre_team; do
  mappe=${team%%:*}
  slug=${team#*:}
  team_repoer "$slug" \
    | jq --sort-keys -r --arg mappe "$mappe" '{projects: ([.[] | select(.archived == false and (.role_name == "admin" or .role_name == "maintain")) | {($mappe + "/" + .name):.ssh_url}] | add // {})}' \
    > "$ut/.meta-$mappe.yaml"
  echo "Fant $(jq '.projects | length' "$ut/.meta-$mappe.yaml") repoer for $slug"
done

{
  printf '%s\n' .idea '*.swp' .pull-state .ignored
  jq -r '.projects | keys[] | "/" + .' "$ut/.meta.yaml"
  for team in $andre_team; do
    printf '/%s/\n' "${team%%:*}"
  done
} > "$ut/.gitignore"

if "$sjekk"; then
  utdatert=""
  for fil in "$ut"/.meta.yaml "$ut"/.meta-*.yaml "$ut"/.gitignore; do
    navn=${fil#"$ut"/}
    cmp -s "$fil" "$navn" || utdatert="$utdatert $navn"
  done
  for fil in .meta-*.yaml; do
    [ -e "$fil" ] && [ ! -e "$ut/$fil" ] && utdatert="$utdatert $fil"
  done
  if [ -n "$utdatert" ]; then
    echo "Utdatert:$utdatert. Kjør just update-repo-list." >&2
    exit 1
  fi
  echo "Listene stemmer med GitHub."
  exit 0
fi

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

if [ -n "$(git status --porcelain -- '.meta*.yaml' .gitignore)" ]; then
  echo "Listene er endret. Commit endringene og kjør just sync-repo-folders."
else
  echo "Listene er uendret."
fi
