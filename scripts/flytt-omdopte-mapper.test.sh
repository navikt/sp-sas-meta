#!/usr/bin/env sh
# Tester for flytt-omdopte-mapper.sh. Kjør: ./scripts/flytt-omdopte-mapper.test.sh
set -eu

skript="$(cd "$(dirname "$0")" && pwd)/flytt-omdopte-mapper.sh"
feil=0

nytt_oppsett() {
  rot=$(mktemp -d)
  mkdir "$rot/bin" "$rot/gh-svar"
  : > "$rot/gh-kall"
  cat > "$rot/bin/gh" <<'EOF'
#!/usr/bin/env sh
# Fake gh: `gh api repos/<owner>/<navn> --jq .ssh_url` svarer med innholdet i gh-svar/<navn>
printf '%s\n' "$*" >> "$GH_FAKE_ROT/gh-kall"
navn=${2##*/}
cat "$GH_FAKE_ROT/gh-svar/$navn"
EOF
  chmod +x "$rot/bin/gh"
}

meta() {
  printf '{"projects": {%s}}\n' "$1" > "$rot/.meta.yaml"
}

meta_team() {
  printf '{"projects": {%s}}\n' "$2" > "$rot/.meta-$1.yaml"
}

lag_repo() {
  git init -q "$rot/$1"
  git -C "$rot/$1" remote add origin "$2"
  git -C "$rot/$1" -c user.name=test -c user.email=test@example.com commit -q --allow-empty -m init
}

gh_svarer() {
  printf '%s\n' "$2" > "$rot/gh-svar/$1"
}

kjor() {
  (cd "$rot" && GH_FAKE_ROT="$rot" PATH="$rot/bin:$PATH" sh "$skript" "$@") > "$rot/utdata" 2>&1 \
    || { echo "FEIL i «$test»: skriptet feilet"; cat "$rot/utdata"; feil=1; }
}

forvent() {
  if [ "$2" != "$3" ]; then
    printf 'FEIL i «%s»: %s\n  forventet: %s\n  fikk:      %s\n' "$test" "$1" "$3" "$2"
    feil=1
  fi
}

origin() {
  git -C "$rot/$1" remote get-url origin 2>/dev/null || echo "(mangler)"
}

finnes() {
  if [ -d "$rot/$1" ]; then echo ja; else echo nei; fi
}

test="mappe med gammelt navn og gammel origin flyttes til ny nøkkel"
nytt_oppsett
meta '"sp-spleis": "git@github.com:navikt/sp-spleis.git"'
lag_repo spleis git@github.com:navikt/helse-spleis.git
gh_svarer helse-spleis git@github.com:navikt/sp-spleis.git
kjor
forvent "gammel mappe" "$(finnes spleis)" nei
forvent "origin i ny mappe" "$(origin sp-spleis)" git@github.com:navikt/sp-spleis.git
rm -rf "$rot"

test="mappe med riktig navn og gammel origin får bare ny origin"
nytt_oppsett
meta '"sp-github-workflows": "git@github.com:navikt/sp-github-workflows.git"'
lag_repo sp-github-workflows git@github.com:navikt/sykepenger-github-workflows.git
gh_svarer sykepenger-github-workflows git@github.com:navikt/sp-github-workflows.git
kjor
forvent "origin" "$(origin sp-github-workflows)" git@github.com:navikt/sp-github-workflows.git
rm -rf "$rot"

test="mappe med ucommittede endringer flyttes ikke, og skriptet sier fra"
nytt_oppsett
meta '"sp-spleis": "git@github.com:navikt/sp-spleis.git"'
lag_repo spleis git@github.com:navikt/helse-spleis.git
gh_svarer helse-spleis git@github.com:navikt/sp-spleis.git
echo endring > "$rot/spleis/fil.txt"
kjor
forvent "gammel mappe" "$(finnes spleis)" ja
forvent "ny mappe" "$(finnes sp-spleis)" nei
forvent "origin" "$(origin spleis)" git@github.com:navikt/helse-spleis.git
forvent "melding" "$(grep -c 'spleis.*ucommittede' "$rot/utdata")" 1
rm -rf "$rot"

test="mappe som finnes fra før, blir ikke overskrevet, og skriptet sier fra"
nytt_oppsett
meta '"sp-spleis": "git@github.com:navikt/sp-spleis.git"'
lag_repo spleis git@github.com:navikt/helse-spleis.git
gh_svarer helse-spleis git@github.com:navikt/sp-spleis.git
mkdir "$rot/sp-spleis"
echo innhold > "$rot/sp-spleis/fil.txt"
kjor
forvent "gammel mappe" "$(finnes spleis)" ja
forvent "innhold i eksisterende mappe" "$(cat "$rot/sp-spleis/fil.txt")" innhold
forvent "origin" "$(origin spleis)" git@github.com:navikt/helse-spleis.git
forvent "melding" "$(grep -c 'sp-spleis.*finnes fra før' "$rot/utdata")" 1
rm -rf "$rot"

test="repo som ikke er i .meta.yaml eller ikke finnes på GitHub, blir ikke rørt"
nytt_oppsett
meta '"sp-spleis": "git@github.com:navikt/sp-spleis.git"'
lag_repo gammelt git@github.com:navikt/arkivert-repo.git
gh_svarer arkivert-repo git@github.com:navikt/arkivert-repo.git
lag_repo slettet git@github.com:navikt/slettet-repo.git
kjor
forvent "mappe" "$(finnes gammelt)" ja
forvent "origin" "$(origin gammelt)" git@github.com:navikt/arkivert-repo.git
forvent "mappe for slettet repo" "$(finnes slettet)" ja
forvent "origin for slettet repo" "$(origin slettet)" git@github.com:navikt/slettet-repo.git
rm -rf "$rot"

test="mappe som allerede stemmer, gir ingen kall til gh"
nytt_oppsett
meta '"sp-spleis": "git@github.com:navikt/sp-spleis.git"'
lag_repo sp-spleis git@github.com:navikt/sp-spleis.git
kjor
forvent "origin" "$(origin sp-spleis)" git@github.com:navikt/sp-spleis.git
forvent "kall til gh" "$(cat "$rot/gh-kall")" ""
rm -rf "$rot"

test="mappe som er klonet over HTTPS og ikke har byttet navn, beholder origin"
nytt_oppsett
meta '"sp-spleis": "git@github.com:navikt/sp-spleis.git"'
lag_repo sp-spleis https://github.com/navikt/sp-spleis.git
gh_svarer sp-spleis git@github.com:navikt/sp-spleis.git
kjor
forvent "origin" "$(origin sp-spleis)" https://github.com/navikt/sp-spleis.git
rm -rf "$rot"

test="repo i en teammappe som har byttet navn, flyttes innenfor teammappen"
nytt_oppsett
meta '"sp-spleis": "git@github.com:navikt/sp-spleis.git"'
meta_team risk '"risk/helserisk-ny": "git@github.com:navikt/helserisk-ny.git"'
lag_repo risk/helserisk-gammel git@github.com:navikt/helserisk-gammel.git
gh_svarer helserisk-gammel git@github.com:navikt/helserisk-ny.git
kjor
forvent "gammel mappe" "$(finnes risk/helserisk-gammel)" nei
forvent "origin i ny mappe" "$(origin risk/helserisk-ny)" git@github.com:navikt/helserisk-ny.git
rm -rf "$rot"

test="repo som har byttet team, flyttes ikke til en annen teammappe"
nytt_oppsett
meta '"sp-spleis": "git@github.com:navikt/sp-spleis.git"'
meta_team risk '"risk/helserisk-ny": "git@github.com:navikt/helserisk-ny.git"'
meta_team flex '"flex/flex-repo": "git@github.com:navikt/flex-repo.git"'
lag_repo flex/helserisk-gammel git@github.com:navikt/helserisk-gammel.git
gh_svarer helserisk-gammel git@github.com:navikt/helserisk-ny.git
kjor
forvent "gammel mappe" "$(finnes flex/helserisk-gammel)" ja
forvent "mappe i annen teammappe" "$(finnes risk/helserisk-ny)" nei
forvent "origin" "$(origin flex/helserisk-gammel)" git@github.com:navikt/helserisk-gammel.git
rm -rf "$rot"

test="--dry-run sier hva som ville blitt flyttet, uten å flytte"
nytt_oppsett
meta '"sp-spleis": "git@github.com:navikt/sp-spleis.git"'
lag_repo spleis git@github.com:navikt/helse-spleis.git
gh_svarer helse-spleis git@github.com:navikt/sp-spleis.git
kjor --dry-run
forvent "gammel mappe" "$(finnes spleis)" ja
forvent "origin" "$(origin spleis)" git@github.com:navikt/helse-spleis.git
forvent "melding" "$(grep -c 'Ville flyttet spleis til sp-spleis' "$rot/utdata")" 1
rm -rf "$rot"

test="teammapper som ikke er valgt som område, blir ikke rørt"
nytt_oppsett
meta '"sp-spleis": "git@github.com:navikt/sp-spleis.git"'
meta_team risk '"risk/helserisk-ny": "git@github.com:navikt/helserisk-ny.git"'
lag_repo risk/helserisk-gammel git@github.com:navikt/helserisk-gammel.git
gh_svarer helserisk-gammel git@github.com:navikt/helserisk-ny.git
kjor .
forvent "gammel mappe" "$(finnes risk/helserisk-gammel)" ja
forvent "origin" "$(origin risk/helserisk-gammel)" git@github.com:navikt/helserisk-gammel.git
rm -rf "$rot"

if [ "$feil" -ne 0 ]; then exit 1; fi
echo "Alle testene passerte"
