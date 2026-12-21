---
name: ukas-endringer
description: "Lag en ukentlig changelog for Slack fra commits og issues i alle repoene i sas-meta for forrige hele uke."
disable-model-invocation: true
---

# Ukas endringer

Lager en Slack-melding om hva teamet fikk til forrige hele uke, mandag 00:00 til mandag 00:00. Leserne er hele teamet, også de som ikke koder: fortell om **framdrift** og hva som er nytt for saksbehandlere og brukere, ikke om kode.

## 1. Hent grunnlaget

```sh
node .github/skills/ukas-endringer/hent-endringer.mjs > /tmp/changelog-grunnlag.md
```

Skriptet leser commits på hovedgrenen fra origin i alle repoene i `.meta.yaml`. Det henter ikke selv, så hvert repo må være hentet fra origin etter at uka var slutt, for eksempel med `just pull`. Skriptet sjekker det mot når `FETCH_HEAD` sist ble skrevet i hvert repo. Den filen skriver både `git fetch` og `git pull`. Avslutter skriptet med kode 2, stopper du og ber brukeren kjøre `just pull` fra sp-sas-meta. Kjør skriptet på nytt når brukeren sier det er gjort. Bruk `--uten-pull-sjekk` bare når brukeren ber om det.

Brukeren kan be om en annen uke: `--fra 2026-11-23 --til 2026-11-30` (`--til` er dagen etter siste dag).

Fra `navikt/sp-sas-issues` henter skriptet alle åpne issues, issuene som ble endret i uka, issuene commitene viser til, parent-issuene deres og hele sub-issue-treet under hver parent. Commitene grupperes etter øverste parent. Alle `#nummer` i grunnlaget er issues i `navikt/sp-sas-issues`. Står det en advarsel om at `gh` feilet, mangler epic-grupperingen: grupper etter repo og emne i stedet.

Les hele filen. Seksjonene er:

- **Epics med aktivitet denne uka**: framdrift i hele treet, hvem som jobbet med epicen, tickets som ble ferdige i uka og tickets som ble jobbet med, med commitene under hver, og tickets som gjenstår, med status.
- **Åpne epics uten aktivitet denne uka**: kontekst, sjelden med i meldingen.
- **Issues uten epic med aktivitet**: ferdige, nye og påbegynte issues uten parent.
- **Samme endring i mange repoer**: ett commit-emne som går igjen i minst tre repoer.
- **Commits uten issue, per repo**: commits som er tester, dokumentasjon, refaktorering og opprydding, er bare talt opp.
- **Automatiske avhengighetsoppdateringer**: antall bot-commits og major-oppgraderinger.

Commits som innfører eller retter noe (✨, 🐛, 🚀, 🔒️ og lignende), har med første setning av brødteksten. Den forklarer ofte hvorfor endringen betyr noe for brukerne.

Ferdig når du har lest alle seksjonene og vet hva som ble ferdig i uka.

## 2. Velg hva som skal med

Vekt etter hva leseren bryr seg om, ikke etter antall commits. Epics er ikke en egen kategori i meldingen: om noe ble laget som en epic eller ikke, er tilfeldig. Arbeid i en epic er likestilt med andre endringer og vurderes på samme måte.

- **Ferdig arbeid i en epic**: ta det med bare når noe faktisk ble ferdig og betyr noe for leseren, for eksempel at en del er i produksjon, at saksbehandlerne kan bruke noe nytt, eller at hele epicen er lukket. Påbegynt arbeid og framdrift som «2 av 7 oppgaver ferdig» skal ikke med. Les specen med `gh issue view <n> -R navikt/sp-sas-issues` når tittelen alene ikke forteller hva arbeidet gir brukerne.
- **Andre funksjonelle endringer**: issues uten epic og commits uten issue som endrer hva saksbehandlere, sykmeldte eller arbeidsgivere ser eller får, for eksempel ✨- og 🐛-commits i speil, spleis og spesialist. Slå sammen commits om det samme.
- **Tekniske endringer som betyr noe**: nye biblioteker og moduler, plattformbytter, sikkerhetsrettinger, endringer i drift og skalering, major-oppgraderinger og felles endringer i mange repoer. Forklar nytten med vanlige ord.

Utelat minor- og patch-oppgraderinger, refaktoreringer uten synlig effekt, tester, README-rettinger, påbegynt arbeid og interne endringer i sas-meta, med mindre de er en del av noe større som ble ferdig. Ferdig når hver epic med aktivitet i grunnlaget enten er med eller valgt bort med en grunn.

## 3. Skriv meldingen

Skriv på norsk bokmål og etter klarspråk-prinsippene. Bruk Slack-formatet `mrkdwn`: `*fet*` og `_kursiv_`. Markdown-overskrifter (`#`) og `**fet**` virker ikke i Slack. Meldingen har ingen lenker og ingen issuenumre.

Meldingen skal være luftig: tom linje mellom hver endring, og to tomme linjer over hver seksjonsoverskrift. Seksjonsoverskriftene «Nytt for brukerne» og «Under panseret» er fete. Ingen punktlister.

Sorter endringene i hver seksjon etter hvor viktige de er for leseren. Er en større leveranse ferdig, for eksempel at noe er satt i produksjon, kan du sette den først og gjøre den første setningen fet.

Mal:

```
📰 *Ukas endringer i SAS – uke <ukenummer> (<fra>–<til>)*


✨ *Nytt for brukerne*

🚀 *<Større leveranse på vanlig norsk>*. <Hva det betyr for brukerne>.

🐛 <endring>

💄 <endring>


🛠️ *Under panseret*

♻️ <teknisk endring og hvorfor den er nyttig>


🤖 <antall> automatiske avhengighetsoppdateringer<, og major-oppgraderinger av X og Y>.
```

Hver endring starter med gitmojien som beskriver hva vi gjorde, slik commitene bruker den: ✨ ny funksjon, 🐛 feilretting, 💄 utseende, ⚡️ ytelse, 🔒️ sikkerhet, 🚀 slått på eller deployet, 🔥 fjernet, ♻️ omskrevet, 🔧 konfigurasjon og drift, 👷 bygg og CI, 🗃️ database, ⬆️ oppgradering. Én emoji per endring.

Beskriv arbeid fra en epic slik en saksbehandler forstår det: «Sykepengegrunnlaget fastsettes i en egen app», ikke tittelen på specen ordrett. Unngå appnavn der de ikke hjelper leseren; når du trenger dem, si hva appen gjør. Hold hver endring til én eller to setninger, og hele meldingen til omtrent en skjermlengde.

Vis meldingen i en kodeblokk så brukeren kan kopiere den, og lagre den i `/tmp/changelog-<fra>.txt`. Avslutt svaret med kommandoen som kopierer filen til clipboardet fra en terminal utenfor sandkassen, med det faktiske filnavnet:

```sh
pbcopy < /tmp/changelog-<fra>.txt
```
