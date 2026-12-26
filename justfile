# installer just med `brew install just`

meta_project := file_name(justfile_directory())

[private]
default:
    @just --list --unsorted

# puller alle repoene, også metarepoet, og viser commitene som kom inn fra origin. Fortsetter når et repo feiler, og feiler selv til slutt
[group('Git')]
pull:
    @{{ justfile_directory() }}/scripts/pull-og-vis-commits.sh

# puller alle repoene, også metarepoet, og viser bare feilene
[group('Git')]
pull-quiet:
    @meta --parallel git pull --quiet --all --rebase --autostash

# puller repoene til de andre teamene (risk, flex og tsm) i risk/, flex/ og tsm/, og viser bare feilene. Kjør sync-repos først for å klone dem
[group('Git')]
pull-other-teams:
    #!/usr/bin/env bash
    set -uo pipefail
    ok=true
    for fil in .meta-*.yaml; do
        [ -e "$fil" ] || continue
        mappe=${fil#.meta-}
        mappe=${mappe%.yaml}
        antall=$(meta -c "$fil" --json project list | jq '[.results[] | select(.project != ".")] | length')
        echo "Oppdaterer $antall repoer for $mappe"
        meta -c "$fil" --parallel --exclude . git pull --quiet --all --rebase --autostash || ok=false
    done
    "$ok"

# puller alle repoene, også metarepoet og repoene til de andre teamene, og viser commitene som kom inn i våre repoer. Fortsetter når et repo feiler, og feiler selv til slutt
[group('Git')]
pull-all:
    #!/usr/bin/env bash
    ok=true
    just --justfile {{ quote(justfile()) }} pull || ok=false
    just --justfile {{ quote(justfile()) }} pull-other-teams || ok=false
    "$ok"

# viser både upushede commits og ucommitede filer i alle repoene, også metarepoet
[group('Git')]
list-changes:
    @meta --parallel exec -- sh -c ' \
        commits=$(git --no-pager log --oneline "@{u}..HEAD" 2>/dev/null); \
        status=$(git status --short); \
        [ -z "$commits" ] || printf "Upushede commits:\n%s\n" "$commits"; \
        [ -z "$status" ] || printf "Endringer:\n%s\n" "$status"; \
        true \
        '

# viser upushede commits i alle repoene, også metarepoet
[group('Git')]
list-unpushed-commits:
    @meta --parallel exec -- sh -c 'git --no-pager log --oneline "@{u}..HEAD" 2>/dev/null || true'

# viser ucommitede filer (staged, unstaged og untracked) i alle repoene, også metarepoet
[group('Git')]
list-uncommitted-changes:
    @meta --parallel exec git status --short

# viser koden i upushede commits i alle repoene, også metarepoet, eller bare i repoene du nevner (. er metarepoet)
[group('Git')]
show-unpushed-commits *repoer:
    @meta {{ if repoer == "" { "" } else { "--include " + replace(replace_regex(repoer, '/\S*', ''), " ", ",") } }} --sequential exec -- sh -c 'git --no-pager log --patch --stat "@{u}..HEAD" 2>/dev/null || true'

# viser upushede commits repo for repo og spør om hvert repo skal pushes
[group('Git')]
prepush-review:
    @meta --sequential --exclude . exec -- sh -c ' \
        [ -n "$(git log --oneline "@{u}..HEAD" 2>/dev/null)" ] || exit 0; \
        git --no-pager show --oneline "@{u}..HEAD"; \
        printf "Pushe? (y/N) "; read -r a; \
        if [ "$a" = "y" ]; then git push || echo "Push feilet"; fi \
        '

# pusher alle repoene, også metarepoet, uten å spørre (se prepush-review)
[group('Git')]
push:
    @meta exec git push

# forkaster unstaged endringer i trackede filer i alle repoene (git checkout .)
[group('Git')]
regret:
    @meta --exclude . exec git checkout .

# sletter untracked filer i alle repoene (git clean -f)
[group('Git')]
clean:
    @meta --exclude . exec git clean -f

# viser åpne PR-er i alle repoene
[group('Pull requests')]
list-prs:
    @meta --parallel --exclude . exec gh pr list \
        --json number,title,createdAt \
        --jq '.[] | "#\(.number) \(.title) (\(.createdAt[0:10]))"'

# viser PR-er opprettet det siste døgnet i alle repoene
[group('Pull requests')]
list-prs-opprettet-i-dag:
    @meta --parallel --exclude . exec gh pr list \
        --search "created:>$(date -v-1d +%F)" \
        --json number,title \
        --jq '.[] | "#\(.number) \(.title)"'

# henter repolistene til team-sas, risk, flex og tsm fra GitHub til .meta.yaml og .meta-<team>.yaml, oppdaterer .gitignore og kjører sync-repos etterpå
[group('Verktøy')]
update-repo-list:
    @{{ justfile_directory() }}/scripts/oppdater-metaoppsett.sh
    @just --justfile "{{ justfile() }}" sync-repos

# får mappene til å stemme med .meta.yaml og .meta-<team>.yaml: flytter omdøpte repoer, kloner nye og spør før repoer som ikke er med lenger, ryddes bort
[group('Verktøy')]
sync-repos:
    @{{ justfile_directory() }}/scripts/synk-repoer.sh

# viser GitHub-beskrivelsen til alle repoene
[group('Verktøy')]
describe:
    @meta --parallel --exclude . exec gh repo view --json description -q .description

# sjekker GitHub Actions-workflowene med actionlint i alle repoene, eller bare i repoene du nevner (. er metarepoet)
[group('Verktøy')]
actionlint *repoer:
    @{{ justfile_directory() }}/scripts/actionlint.sh {{ repoer }}

# bygger alle Gradle-prosjektene, ett om gangen
[group('Verktøy')]
build:
    @meta --exclude . exec -- sh -c 'if test -f ./gradlew; then ./gradlew -q build; fi'

# installerer pre-commit-hookene (install-precommit-hooks) i alle pnpm-prosjektene, eller bare dem i repoene du nevner
[group('pnpm')]
install-pnpm-hooks *repoer:
    @{{ justfile_directory() }}/scripts/installer-pnpm-hooks.sh {{ repoer }}

# installerer og kjører tsc, lint, format:check og test i alle pnpm-prosjektene, eller bare dem i repoene du nevner
[group('pnpm')]
check-pnpm *repoer:
    @{{ justfile_directory() }}/scripts/sjekk-pnpm-prosjekter.sh {{ repoer }}

# kjører pre-commit-hooken i alle pnpm-prosjektene uten å committe, eller bare dem i repoene du nevner
[group('pnpm')]
pre-commit-pnpm *repoer:
    @{{ justfile_directory() }}/scripts/kjor-pnpm-pre-commit.sh {{ repoer }}

# lager oversikten over hvem som bruker hvilke biblioteker fra sp-libs og tbd-libs på nytt, i docs/biblioteksbruk-*.md
[group('Verktøy')]
biblioteksbruk:
    @{{ justfile_directory() }}/scripts/generer-biblioteksbruk.sh

# finner linjer i git-historikken som ligner fødselsnumre (11 sifre), også i metarepoet
[group('Verktøy')]
finnfnr:
    @meta --parallel exec -- sh -c "git log -p | grep -E '\b[0-9]{11}\b' || true"

# starter Copilot i cplt med alle tillatelser (--allow-all) og tilgang til sp-sas-issues og sp-gjenstaende, skillene fra sp-gjenstaende og sp-sas-whiteboard og Kafka og Postgres for tester (f.eks. `just agent claude-sonnet-5.5` eller `just agent --resume`)
[group('Copilot')]
agent modell='claude-opus-5.5' *copilot-flagg:
    #!/usr/bin/env bash
    set -euo pipefail
    cplt_flagg=(--yes)
    modell={{ quote(modell) }}
    copilot_flagg=()
    if [[ "$modell" == -* ]]; then
        copilot_flagg+=("$modell")
        modell=claude-opus-5.5
    fi
    copilot_flagg=(--model "$modell" --allow-all "${copilot_flagg[@]}")
    for repo in sp-sas-issues sp-gjenstaende; do
        [ -d "$repo/.git" ] && cplt_flagg+=(--repo-dir "$repo")
    done
    [ -d sp-gjenstaende/.github/skills ] && copilot_flagg+=(--add-dir sp-gjenstaende)
    [ -d sp-sas-whiteboard/.github/skills ] && copilot_flagg+=(--add-dir sp-sas-whiteboard)
    if command -v docker >/dev/null && docker info >/dev/null 2>&1; then
        docker inspect test-kafka >/dev/null 2>&1 || docker run -d --rm --name test-kafka -p 9092:9092 apache/kafka-native:3.9.1 >/dev/null
        docker inspect test-postgres >/dev/null 2>&1 || docker run -d --rm --name test-postgres -e POSTGRES_PASSWORD=test -p 5432:5432 postgres:18-alpine >/dev/null
        export TEST_KAFKA_BOOTSTRAP_SERVERS=localhost:9092
        export TEST_POSTGRES_JDBC_URL="jdbc:postgresql://localhost:5432/postgres?user=postgres&password=test"
        cplt_flagg+=(--pass-env TEST_KAFKA_BOOTSTRAP_SERVERS --pass-env TEST_POSTGRES_JDBC_URL --allow-localhost 9092 --allow-localhost 5432)
    else
        echo "Fant ikke Docker. Starter uten Kafka og Postgres for tester."
    fi
    # pnpm 12 tar store-låsen i $XDG_RUNTIME_DIR, som er skrivebeskyttet i cplt (navikt/cplt#1347)
    xdg_runtime="$HOME/.cache/cplt-xdg-runtime"
    mkdir -p -m 700 "$xdg_runtime"
    export XDG_RUNTIME_DIR="$xdg_runtime"
    exec cplt "${cplt_flagg[@]}" -- "${copilot_flagg[@]}" {{ copilot-flagg }}

# registrerer metarepoet og alle klonede repoer som Git-røtter i IntelliJ, så commit og push virker i alle (uten Gradle-import)
[group('Verktøy')]
idea-git:
    #!/usr/bin/env bash
    set -euo pipefail
    cd {{ quote(justfile_directory()) }}
    mkdir -p .idea
    {
        echo '<?xml version="1.0" encoding="UTF-8"?>'
        echo '<project version="4">'
        echo '  <component name="VcsDirectoryMappings">'
        echo '    <mapping directory="" vcs="Git" />'
        for repo in $(meta --json project list | jq -r '.results[] | select(.project != ".") | .data.path'); do
            if [ -d "$repo/.git" ]; then echo "    <mapping directory=\"\$PROJECT_DIR\$/$repo\" vcs=\"Git\" />"; fi
        done
        echo '  </component>'
        echo '</project>'
    } > .idea/vcs.xml
    echo "Registrerte $(grep -c 'PROJECT_DIR' .idea/vcs.xml) repoer i .idea/vcs.xml. Åpne prosjektet på nytt i IntelliJ hvis endringen ikke vises."

# setter opp alt for IntelliJ i alle repoene: SQL-kodehjelp og datakilder, navnekonvensjoner og norsk ordbok
[group('Verktøy')]
idea *repoer: (idea-sql repoer) (idea-navnekonvensjoner repoer) (idea-ordbok repoer)

# setter opp SQL-kodehjelp i IntelliJ fra Flyway-migreringene og datakilder mot dev og prod i alle repoene
[group('Verktøy')]
idea-sql *repoer:
    @node {{ justfile_directory() }}/scripts/idea-oppsett/index.mjs sql {{ repoer }}

# setter navnekonvensjoner for Kotlin i IntelliJ som tillater æøå, i alle Gradle-repoene
[group('beta: Eirik eksperimenterer')]
idea-navnekonvensjoner *repoer:
    @node {{ justfile_directory() }}/scripts/idea-oppsett/index.mjs navnekonvensjoner {{ repoer }}

# legger til en norsk ordbok i stavekontrollen i IntelliJ, i alle repoene
[group('beta: Eirik eksperimenterer')]
idea-ordbok *repoer:
    @node {{ justfile_directory() }}/scripts/idea-oppsett/index.mjs ordbok {{ repoer }}

# starter nais cloudsql proxy mot databasen til <app> i <miljø> (dev eller prod, standard er dev) på porten IntelliJ-datakilden bruker
[group('beta: Eirik eksperimenterer')]
[positional-arguments]
db app miljo='dev' *flagg:
    @node {{ justfile_directory() }}/scripts/idea-oppsett/index.mjs proxy "$@"

# går gjennom upushede commits ett repo om gangen i gitui og lar deg approve dem, i alle repoene, også metarepoet, eller bare i repoene du nevner (. er metarepoet). Kjører push-approved for de samme repoene etterpå, som spør før den pusher
[group('beta: Eirik eksperimenterer')]
review-unpushed *repoer:
    @{{ justfile_directory() }}/scripts/gjennomga-upushet.sh {{ repoer }}
    @{{ justfile_directory() }}/scripts/push-approved.sh {{ repoer }}

# pusher det som er approved med review-unpushed, i alle repoene, også metarepoet, eller bare i repoene du nevner (. er metarepoet). Tar --dry-run og --yes
[group('beta: Eirik eksperimenterer')]
push-approved *args:
    @{{ justfile_directory() }}/scripts/push-approved.sh {{ args }}

# følger GitHub Actions for pushene dine til du stopper med Ctrl+C, i alle repoene eller bare de du nevner (. er metarepoet), og sier fra når de er ferdige og hvor mange den venter på
[group('beta: Eirik eksperimenterer')]
watch-actions *repoer:
    @{{ justfile_directory() }}/scripts/folg-actions.sh {{ repoer }}

# samler review-unpushed, push-approved og watch-actions i én prosess du har stående i et eget vindu: følger Actions og starter gjennomgangen av seg selv når det kommer nye upushede commits, i alle repoene eller bare de du nevner (. er metarepoet)
[group('alfa: Eirik eksperimenterer enda mer')]
review-push-watch *repoer:
    @{{ justfile_directory() }}/scripts/gjennomga-og-folg.sh {{ repoer }}

# en pitmaster står ved grillen hele dagen og slipper ingenting ut før det er sjekket
alias pitmaster := review-push-watch
