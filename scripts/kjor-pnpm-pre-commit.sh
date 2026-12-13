#!/usr/bin/env bash
#
# Kjører pre-commit-hooken (.husky/pre-commit) i pnpm-prosjektene i repoene som er sjekket ut i sas-meta,
# uten å committe. Nyttig for å sjekke at hookene virker, for eksempel etter en oppgradering.
#
# Hooken kjøres fra rota av repoet med sh -e, som husky gjør. lint-staged sjekker bare filene som er staget.
# Er ingenting staget, gjør den ingenting, og bare tsc kjører. Er noe staget, retter og formaterer den filene
# og stager rettelsene, akkurat som ved en commit.
#
# Bruk (fra hvor som helst):
#   scripts/kjor-pnpm-pre-commit.sh                      # alle pnpm-prosjektene med hook
#   scripts/kjor-pnpm-pre-commit.sh sp-speil sp-spanner  # bare prosjektene i disse repoene
#
# Hele utskriften lagres i $TMPDIR/pre-commit-pnpm.log.

set -uo pipefail

cd "$(dirname "$0")/.." || exit

# Tab-fullføring gir sp-speil/, så fjern / på slutten
set -- "${@%/}"

tmp="${TMPDIR:-/tmp}"
logg="${tmp%/}/pre-commit-pnpm.log"
: > "$logg"
steglogg=$(mktemp)
trap 'rm -f "$steglogg"' EXIT

resultat=()
feilet=0
while IFS= read -r hook; do
  dir=$(dirname "$(dirname "${hook#./}")")
  repo="${dir%%/*}"
  if [[ $# -gt 0 ]] && ! grep -qx "$repo" < <(printf '%s\n' "$@"); then
    continue
  fi

  printf '%-34s ' "$dir"
  { echo; echo "----- $dir -----"; } >> "$logg"
  if (cd "$repo" && sh -e "${hook#./"$repo"/}") > "$steglogg" 2>&1; then
    cat "$steglogg" >> "$logg"
    echo "✓"
    resultat+=("✅ $dir")
  else
    cat "$steglogg" >> "$logg"
    echo "✗"
    tail -n 30 "$steglogg" | sed -E $'s/\x1b\\[[0-9;]*m//g; s/^/    │ /'
    resultat+=("❌ $dir")
    feilet=1
  fi
done < <(find . -mindepth 3 -maxdepth 4 -path '*/.husky/pre-commit' -not -path '*/node_modules/*' | sort)

if [[ ${#resultat[@]} -eq 0 ]]; then
  echo "Fant ingen pnpm-prosjekter med .husky/pre-commit." >&2
  exit 1
fi

echo
echo "Oppsummering"
printf '  %s\n' "${resultat[@]}"
echo
echo "Hele loggen: $logg"
exit $feilet
