# Instruksjoner for sas-meta

Alle repoer som nevnes i specer, tickets og ADR-er, er sjekket ut i `./<repo>` under sas-meta. Les dem der.

Repoene til risk, flex og tsm (team sykmelding) kan være klonet til `risk/<repo>`, `flex/<repo>` og `tsm/<repo>`. De står i `.meta-<team>.yaml`, ikke i `.meta.yaml`, og bruker ikke `navikt/sp-sas-issues`. Mangler de, kloner du dem med `just sync-repo-folders --all-teams` eller `--team <team>`. Vi har bare lesetilgang til disse repoene, så bruk dem bare som referanse.

## Issuenumre

Repoene i `.meta.yaml`, både sas-meta og app-repoene, bruker `navikt/sp-sas-issues` som issue-tracker. Skriv issuenumrene våre alltid som `navikt/sp-sas-issues#481`: i svar til brukeren, i commit-meldinger og i PR-er. Når du gjengir, siterer eller oppsummerer issuer, gjør du om hver `#481` fra issueteksten til `navikt/sp-sas-issues#481`.

Issuer i andre repoer lenker du som vanlig, for eksempel `navikt/nais#123`.

## Folketrygdloven kapittel 8

Lovteksten og rundskrivet til kapittel 8 ligger i `docs/`. Når noen viser til en paragraf som § 8-2 eller 8-2, eller spør hva sykepengereglene sier, skal du slå opp i kildene etter [skillen for folketrygdloven](.github/skills/folketrygdloven/SKILL.md) før du svarer.

## Logging

Når du skriver, endrer eller gjennomgår kode som bruker `sp-libs/logging`, les og følg [skillen for sykepenger-logging](.github/skills/sykepenger-logging/SKILL.md).

## Språk i domenedokumentasjon

Skriv `GLOSSARY.md`, ADR-er i `docs/adr/` og specer og tickets i `navikt/sp-sas-issues` på norsk bokmål. Følg klarspråk-prinsippene.

## Commits

Følg [gitmoji-commit](.github/skills/gitmoji-commit/SKILL.md) når du skriver commit-meldinger, committer eller squasher commits.

Push aldri. Brukeren pusher selv, og du skal heller ikke foreslå å pushe.

## Miljø og verktøy

- Søk og les innenfor sas-meta og din egen hjemmemappe. Søk fra rota av filsystemet bare når det er strengt nødvendig, og les aldri i `/root`.
- I cplt-sandkassen har du ikke tilgang til Git-hookene. Kjør Gradle med `-x addKtlintFormatGitPreCommitHook` når bygget har denne tasken.
- Valider Nais-manifester som skal deployes, med `nais validate -vv`. Det rendrer og validerer dem, se [Nais-dokumentasjonen om templating](https://doc.nais.io/build/how-to/templating/).

## Lærdom

Skriv lærdom som skal gjelde senere økter, inn i repoet: konvensjoner i `AGENTS.md` eller en skill, domenekunnskap i `GLOSSARY.md` eller en ADR. Copilot-minne er skrudd av for sas-meta, så bruk aldri `store_memory` eller `vote_memory`.

Når en oppgave innfører et nytt fagbegrep, vurder å legge det inn i `GLOSSARY.md`.

## Team

`docs/agents/team.json` har navn, GitHub-brukernavn og e-post for folk i teamet. Bruk den når du skal navngi deltakere, forfattere av ADR-er eller medforfattere av commits. Se `docs/agents/team.md`.

## Skills fra mattpocock/skills

Disse skillene er hentet fra [mattpocock/skills](https://github.com/mattpocock/skills) og er i bruk i sas-meta. De startes eksplisitt av brukeren:

- [grill-vors](.github/skills/grill-vors/SKILL.md): vår egen. Grundig utspørring om problemet bak en gjenstående ting i `sp-gjenstaende`, før noen designer en løsning. Følger steg 1 og 2 i Puls og ender i et problemnotat i [`navikt/sp-sas-issues`](https://github.com/navikt/sp-sas-issues/issues) med labelen `problemnotat`. Kjøres før grill-with-docs.
- [grill-with-docs](.github/skills/grill-with-docs/SKILL.md): grundig utspørring av en plan eller et design som samtidig oppdaterer `GLOSSARY.md` og ADR-er. Starter med [tverrfaglig-oppstart](.github/skills/tverrfaglig-oppstart/SKILL.md), bruker [grilling](.github/skills/grilling/SKILL.md), [domain-modeling](.github/skills/domain-modeling/SKILL.md) og [saksbehandlingsnivaer](.github/skills/saksbehandlingsnivaer/SKILL.md), og avslutter med [after-grilling](.github/skills/after-grilling/SKILL.md). De tre sjekkpunktene er våre egne.
- [grill-me](.github/skills/grill-me/SKILL.md): grundig utspørring av en plan med [grilling](.github/skills/grilling/SKILL.md) og vårt eget sjekkpunkt [saksbehandlingsnivaer](.github/skills/saksbehandlingsnivaer/SKILL.md), uten å oppdatere dokumentasjonen.
- [to-spec](.github/skills/to-spec/SKILL.md): gjør samtalen om til en spec. Specen blir et issue i [`navikt/sp-sas-issues`](https://github.com/navikt/sp-sas-issues/issues) med labelene `spec-issue` og `epic:<spec>`.
- [to-tickets](.github/skills/to-tickets/SKILL.md): deler en plan, en spec eller samtalen opp i vertikale tickets med avhengigheter. Hver ticket blir et eget issue i [`navikt/sp-sas-issues`](https://github.com/navikt/sp-sas-issues/issues) med labelene `spec-ticket` og `epic:<spec>`, og et sub-issue av specen.
- [implement](.github/skills/implement/SKILL.md): implementerer en spec eller en ticket fra `navikt/sp-sas-issues` i app-repoet ticketen gjelder. Bruker [tdd](.github/skills/tdd/SKILL.md) og avslutter med [code-review](.github/skills/code-review/SKILL.md).
- [code-review](.github/skills/code-review/SKILL.md): gjennomgår endringene i et app-repo siden et fast punkt, både mot kodestandardene og mot specen eller ticketen. Kan også startes av agenten når du ber om en gjennomgang.
- [retro](.github/skills/retro/SKILL.md): retrospektiv etter en økt. Foreslår forbedringer i agentens miljø, for eksempel navigasjon, automatiske sjekker og kodestandarder. Bruker [writing-for-agents](.github/skills/writing-for-agents/SKILL.md).

[tdd](.github/skills/tdd/SKILL.md), [codebase-design](.github/skills/codebase-design/SKILL.md) og [writing-for-agents](.github/skills/writing-for-agents/SKILL.md) er også hentet derfra. De brukes av skillene over, og agenten kan starte dem selv.

`grill-vors` og `grill-with-docs` åpner canvaset `grilling` fra [`.github/extensions/grilling/`](.github/extensions/grilling/CANVAS.md). Der svarer brukeren på rundene med knapper i nettleseren i stedet for i terminalen. Testene kjøres med `node --test .github/extensions/grilling/`.

## Agent skills

### Issue tracker

Specer og tickets er GitHub-issues i `navikt/sp-sas-issues`, som er eneste kilde til innhold, status og avhengigheter. En spec har labelene `spec-issue` og `epic:<spec-slug>`, og ticketene fra den har `spec-ticket` og `epic:<spec-slug>` og er sub-issues av specen. Se `docs/agents/issue-tracker.md`, og [Issuenumre](#issuenumre) for hvordan du skriver issuenumre.

### Faser

Når du snakker om fasene i en epic, bruk både nummer og navn, for eksempel «fase 2 (Verifisering)». Hvis specen ikke gir fasene navn, bruker du bare nummeret. Navnene står i seksjonen `## Faser` i specen.

### Domain docs

Single-context: én `GLOSSARY.md` og `docs/adr/` på rota av sas-meta. Se `docs/agents/domain.md`.
