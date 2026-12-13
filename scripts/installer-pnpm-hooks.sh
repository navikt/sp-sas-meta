#!/usr/bin/env bash
#
# Installerer pre-commit-hookene i pnpm-prosjektene i repoene som er sjekket ut i sas-meta.
#
# Prosjektene har ikke et prepare-skript, så pnpm install installerer ikke hookene. Dette skriptet
# kjører i stedet install-precommit-hooks i hvert prosjekt som har det skriptet i package.json.
#
# Bruk (fra hvor som helst):
#   scripts/installer-pnpm-hooks.sh              # alle pnpm-prosjektene
#   scripts/installer-pnpm-hooks.sh sp-speil sp-sykepenger-web  # bare prosjektene i disse repoene

set -uo pipefail

cd "$(dirname "$0")/.." || exit

# Tab-fullføring gir sp-speil/, så fjern / på slutten
set -- "${@%/}"

feil=0
funnet=0
while IFS= read -r pakke; do
  dir=$(dirname "${pakke#./}")
  repo="${dir%%/*}"
  if [[ $# -gt 0 ]] && ! grep -qx "$repo" < <(printf '%s\n' "$@"); then
    continue
  fi
  if ! node -e "process.exit(require('./$dir/package.json').scripts?.['install-precommit-hooks'] ? 0 : 1)"; then
    continue
  fi
  funnet=1
  # Husky avslutter med 0 også når den ikke får satt core.hooksPath, så sjekk at den er satt
  # pm-on-fail=ignore: en annen pnpm-versjon lokalt enn i packageManager skal ikke stoppe en husky-kjøring
  if utskrift=$(cd "$dir" && pnpm run --silent --pm-on-fail=ignore install-precommit-hooks 2>&1) &&
    [[ -n "$(git -C "$dir" config --get core.hooksPath)" ]]; then
    echo "✓ $dir ($(git -C "$dir" config --get core.hooksPath))"
  else
    echo "✗ $dir"
    printf '    %s\n' "${utskrift//$'\n'/$'\n'    }"
    feil=1
  fi
done < <(find . -mindepth 2 -maxdepth 3 -name pnpm-lock.yaml -not -path '*/node_modules/*' | sed 's/pnpm-lock.yaml$/package.json/' | sort)

if [[ $funnet -eq 0 ]]; then
  echo "Fant ingen pnpm-prosjekter med skriptet install-precommit-hooks."
fi

exit $feil
