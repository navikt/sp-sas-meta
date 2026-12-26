#!/usr/bin/env bash
#
# Kjører actionlint på GitHub Actions-workflowene i repoene som er sjekket ut i sas-meta.
# Repoer uten .github/workflows hoppes over. Advarsler fra shellcheck kommer med når shellcheck er installert.
#
# Bruk (fra hvor som helst):
#   scripts/actionlint.sh                       # alle repoene i .meta.yaml, også metarepoet
#   scripts/actionlint.sh sp-speil sp-spanner   # bare disse repoene (. er metarepoet)
#
# Krever actionlint (brew install actionlint).

set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

if ! command -v actionlint >/dev/null; then
  echo "Fant ikke actionlint. Installer med: brew install actionlint" >&2
  exit 1
fi

if [[ $# -gt 0 ]]; then
  repoer=("${@%/}")
else
  repoer=(.)
  while IFS= read -r repo; do repoer+=("$repo"); done < <(meta --json project list | jq -r '.results[] | select(.project != ".") | .data.path')
fi

feilet=()
for repo in "${repoer[@]}"; do
  [[ -d "$repo/.github/workflows" ]] || continue
  if utskrift=$(cd "$repo" && actionlint 2>&1); then
    echo "✓ $repo"
  else
    echo "✗ $repo"
    while IFS= read -r linje; do echo "    │ $linje"; done <<< "$utskrift"
    feilet+=("$repo")
  fi
done

if [[ ${#feilet[@]} -gt 0 ]]; then
  echo
  echo "actionlint fant feil i: ${feilet[*]}"
  exit 1
fi
