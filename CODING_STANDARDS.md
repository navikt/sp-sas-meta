# Kodestandarder

Code-review-skillen leser denne filen når den gjennomgår endringer i app-repoene i sas-meta. Reglene er skjønnsvurderinger. Det som kan sjekkes automatisk, hører hjemme i et verktøy.

## Hvordan standarden gjelder

Standarden beskriver koden slik vi vil ha den. Ny kode følger den, med mindre det finnes en konkret grunn til å la være. Gammel kode som ikke følger standarden, kan vi være pragmatiske med. Å rydde i den er en egen oppgave, utenfor oppgaven du ellers jobber med, med mindre fiksen er liten nok til å gjøres underveis (boy scout rule). Alle absolutte formuleringer under, som «alltid» og «aldri», leses med dette forbeholdet.

Code review påpeker avvik i ny og endret kode, ikke i gammel kode som endringen ikke rører.

## Prinsipper

- **YAGNI.** Vi skriver ikke kode for noe vi kanskje trenger senere. Abstraksjoner, konfigurasjon, kolonner og indekser kommer når det finnes en konkret bruk for dem.
- **Ingen preoptimalisering.** Vi optimaliserer når vi har målt et problem, ikke på forhånd.
- **Ingen standardverdier på parametere i produksjonskode.** Kallet oppgir hvert argument eksplisitt. Da ser du alle verdiene der funksjonen kalles, og en ny parameter tvinger deg til å ta stilling til den hos hver som kaller. Unntaket er når et tredjepartsbibliotek kaller koden med refleksjon og en standardverdi er eneste praktiske løsning, for eksempel en deserialiseringstype for Jackson der et manglende felt skal få en verdi. Testkode kan bruke standardverdier, se `lag*`-funksjonene under [Tester](#tester).

## Arkitektur

- **Tjenestene er små.** Vi lager heller flere små tjenester enn én stor.
- **Koden deles i pakker etter del av domenet, ikke etter teknisk lag.** En vanlig app har ingen lagdeling. Det er greit at mye av logikken ligger i riveren eller API-behandleren som tar imot meldingen eller requesten, når det gjør koden enklere å lese. Om noe bør flyttes ut, avgjøres av hvor mye kode det blir og hvilke avhengigheter klassen får.
- **Pakkenavn starter med `no.nav.sykepenger.<grunnavn>`.** Grunnavnet er reponavnet uten `sp-`, slik at pakken starter likt med groupId etter ADR 33. Modulen med samme navn som grunnavnet bruker pakken direkte. Andre moduler legger til modulnavnet uten bindestrek, for eksempel `no.nav.sykepenger.forsikring.oppryddingdev` for modulen `opprydding-dev` i sp-forsikring.
- **Store apper bruker onion-arkitektur med moduler.** I de store appene, hovedsakelig Spesialist, er lagene egne Gradle-moduler, og avhengighetene peker innover mot domenet. Infrastrukturen er delt i moduler per type integrasjon. Andre apper har ikke dette.
- **En modul trenger mer enn én avhengig.** Lag ikke en modul som bare én annen modul avhenger av. Den gir ingen ekstra verdi, så mange apper trenger bare én modul.
- **Hver app i et repo er en egen modul.** Har repoet mer enn én app, for eksempel hovedappen og opprydding-dev i sp-forsikring, er repoet et multimodulprosjekt med én modul per app.

## Databaseskjema

- **Følg Postgres-wikien.** Unngå det [Don't Do This](https://wiki.postgresql.org/wiki/Don't_Do_This) fraråder, med mindre du har en konkret grunn.
- **En indeks har en konkret bruk.** Legg til en indeks bare når en spørring i samme endring bruker den, eller når den gjør en eksisterende spørring raskere og vi trenger det. Ingen indeks legges til fordi den kanskje kan bli nyttig. Primærnøkler og unique-constraints gjelder ikke regelen. En fremmednøkkel får indeks først når oppslag eller sletting gjennom den trenger det.
- **Primærnøkkelen er en UUID.** Koden som lager objektet, genererer UUID-en som UUIDv7 med `Uuid.generateV7()` før raden settes inn. UUIDv7 stiger med tiden, så nye rader havner bakerst i indeksen. Unntakene er sammensatte primærnøkler med naturlig identitet eller deler av en, og nøkler som er en ekstern identitet, for eksempel ID-en til en inntektsmelding.
- **Primærnøkkelen brukes ikke til sortering.** Skal radene sorteres, har tabellen en egen kolonne for det vi sorterer på, for eksempel `opprettet`.
- **Skill mellom når noe skjedde og når det ble lagret.** Et fagtidspunkt (for eksempel `vurderingstidspunkt`) settes av applikasjonen og kan komme fra et annet system. Lagringstidspunktet heter `opprettet`, settes med `DEFAULT now()` og leses eller skrives ikke av applikasjonen.
- **Hver kolonne har en grunn i specen.** Når skjemaet bygger på en tabell i en annen app, skal hver kolonne ha et behov i specen eller ticketen. Kolonner som bare finnes fordi forbildet har dem, fjernes.
- **Tidspunkter lagres som `timestamptz`.** `timestamptz` lagrer et absolutt tidspunkt (i UTC) og ingen tidssone, akkurat som en `Instant`. Tidssonen brukes bare når verdien vises. Bruk ikke `timestamp` uten tidssone, heller ikke for UTC-tider: pgjdbc sender tidspunktet i JVM-ens tidssone, og `timestamp` forkaster offseten. Samme `Instant` blir da lagret ulikt fra pod (UTC) og fra test (`Europe/Oslo`), og i timen som gjentas når vi går over til vintertid, blir to ulike tidspunkter like. Se [Don't use timestamp (without time zone) to store UTC times](https://wiki.postgresql.org/wiki/Don't_Do_This#Don.27t_use_timestamp_.28without_time_zone.29_to_store_UTC_times). Datoer uten klokkeslett er `date`.
- **Desimaltall lagres som `numeric` uten presisjon og skala.** `numeric(p, s)` runder av i stillhet til skalaen, så vi mister presisjon uten å merke det. Vanlig `numeric` lagrer verdien slik Kotlin sender den. Bruk aldri `double precision`, `real` eller `money`.
- **Beløp har en sjekk på skalaen.** Vi regner ikke med brøkdeler av øre, så et beløp har alltid to desimaler: `belop numeric NOT NULL CHECK (scale(belop) = 2)`. Koden avrunder med `setScale(2, RoundingMode...)` før lagring, slik `UtbetalingPerForsikringstypeDao` i sp-forsikring gjør, og databasen kaster hvis det er glemt.
- **En databasebruker får tilganger først i neste deploy.** Når en app får en ny databasebruker under `sqlInstances.databases.users` i Nais-manifestet, for eksempel til opprydding-dev, deployes brukeren alene først. Migreringen som gir den tilganger, kommer i en senere commit og deploy. Brukeren finnes bare i dev, så migreringen sjekker med `IF EXISTS` om rollen finnes. Kjører den før Nais har opprettet brukeren, gir den derfor ingen tilganger, uten å feile, og Flyway kjører den ikke på nytt. Det har skjedd i sp-andre-ytelser, sp-forsikring og sp-sykepengegrunnlag.

## Penger og desimaltall

- **Desimaltall er `BigDecimal`.** Bruk `BigDecimal` for penger, satser, prosenter og alle andre desimaltall, i domenet og i typene vi serialiserer og deserialiserer, uansett hvor dataene kommer fra. Vi bruker aldri `Double` eller `Float`, fordi de gir avrundingsfeil (IEEE 754 rounding error). Det gjelder også literaler som `0.1` og `1e3`. Lag en `BigDecimal` fra en streng, med `BigDecimal("0.1")` eller `"0.1".toBigDecimal()`, aldri med `BigDecimal(0.1)`, som gir `0.1000000000000000055511151231257827…`. Heltall er `Int`, med mindre verdien kan bli større enn en milliard. Da er den `Long`.
- **Krever en tredjeparts-API `Double` eller `Float`, konverterer vi i kallet.** Noen API-er har `double` eller `float` i signaturen, for eksempel `DistributionSummary.record(double)` i Micrometer. Der gjør vi om fra `BigDecimal` med `toDouble()` eller `toFloat()` i selve kallet, aldri før.
- **Sammenlign med `compareTo`.** I Kotlin kaller `==` `equals`, som også sammenligner skalaen, så `1.0` og `1.00` er ulike. Bruk `compareTo`, `<`, `>=` eller `signum()`.
- **Avrund én gang, med valgt skala og avrundingsregel.** `divide` og `setScale` får alltid skala og `RoundingMode`. Regn med full presisjon underveis og avrund først når resultatet lagres eller sendes ut, slik `VedtakFattetRiver` i sp-forsikring gjør.

## Tid

- **Et tidspunkt er en `Instant`.** Bruk `Instant` for alt som har skjedd på et bestemt øyeblikk, i domenet, i databaselaget og i grensesnitt vi eier.
- **`LocalDateTime` er legacy, også i grensesnittene.** Noen eksterne grensesnitt bruker `LocalDateTime`, for eksempel `@opprettet` på rapiden og `vedtakFattetTidspunkt` fra Spleis. Det er arv vi vil bort fra, ikke et mønster å følge. Nye grensesnitt bruker `Instant`.
- **Konverter i kanten, med Oslo-tid.** Når en `LocalDateTime` kommer inn eller må ut, konverter med `ZoneId.of("Europe/Oslo")` der meldingen eller responsen tolkes eller bygges. Ikke bruk `ZoneId.systemDefault()` eller la JVM-ens tidssone avgjøre.
- **Dager avgrenses i Kotlin, ikke i SQL.** Skal en spørring finne tidspunkter i en periode fra og med `fom` til og med `tom`, regn ut grensene med `fom.atStartOfDay(Europe/Oslo).toInstant()` og `tom.plusDays(1).atStartOfDay(Europe/Oslo).toInstant()`, og spør med `>= fra AND < til`. Øvre grense er starten av dagen etter `tom` og er ikke med. Da påvirker ikke databasens tidssone resultatet. Se `UtbetalingPerForsikringstypeDao` i sp-forsikring.
- **Beslutninger som avhenger av nåtid, får `nå` som parameter.** Kode som sammenligner med nåtid, for eksempel om en frist er passert eller om et nytt forsøk skal kjøres, tar `nå: Instant` eller `nå: () -> Instant` som parameter, slik `PurringJob` og `KommandoJobb` i sporhund gjør. Da kan testen bestemme tiden. Å stemple et nytt objekt med `Instant.now()` i `ny(...)` er greit.

## Domenemodell

Vi bruker ofte taktisk domenedrevet design (taktisk DDD). Det er ikke et krav, men vi vil ha det der behandlingen er kompleks og har regler vi vil teste uavhengig av integrasjonene. Reglene under gjelder når vi gjør det.

- **ID-er har egne typer.** En ID er en `@JvmInline value class` (for eksempel `Forsikringsvurdering.Id`, `PåVentId`), ikke en løs `UUID` som kan byttes om med en annen ID.
- **Aggregater opprettes gjennom fabrikkfunksjoner.** Konstruktøren er `private`. `ny(...)`, eller et navn fra domenet som `utførVurdering(...)`, lager et nytt objekt og setter selv ID-en som UUIDv7 og tidspunktet med `Instant.now()`. `fraLagring(...)` gjenoppretter et lagret objekt, og repositoriet bruker bare den. `fraLagring` tar imot de lagrede verdiene og regner ingenting på nytt, slik at et objekt som er brukt, ikke endrer seg når reglene endres.
- **Tilstand endres gjennom domenemetoder.** Ingen entiteter eller value objects har `var` med public setter, og value objects har ingen `var` i det hele tatt. En muterbar samling bruker explicit backing field (`val hendelser: List<Hendelse> field = mutableListOf()`). En verdi som byttes ut, er `var` med `private set`, fordi explicit backing fields bare virker på `val`. Tilstanden endres med en metode som sier hva som skjer (`nyFrist(...)`), ikke ved å sette feltet utenfra.
- **Strenger fra andre systemer valideres i kanten.** Gjør dem om til domenetyper med `fraString(...)` (for eksempel `Identitetsnummer.fraString`) når meldingen eller requesten tolkes, slik at domenet aldri får en ugyldig verdi.
- **Aggregater peker på hverandre med ID.** Et aggregat holder ID-en til et annet aggregat (`Behandling.vedtaksperiodeId`), ikke selve objektet. Trenger koden begge, henter den dem fra hvert sitt repository.
- **Aggregater samler domenehendelser.** Et aggregat som har endret seg på en måte omverdenen skal vite om, legger en hendelse i en liste (`Oppgave.hendelser`). Koden rundt lagrer aggregatet og gjør hendelsene om til utgående meldinger. Domenet kjenner verken Kafka eller observere.
- **Regler kopiert fra Spleis forklarer regnestykket og peker på kilden.** Tall i regnestykket har navn (`MÅNEDER_I_BEREGNINGSPERIODEN`, ikke `4`). Har regelen en nedre eller øvre grense, en avrunding eller et unntak som ikke står i koden, forklarer en kommentar hvorfor, med lovhjemmel og navnet på funksjonen i Spleis (`Skatteopplysning.omregnetÅrsinntekt`). Uten kommentaren må leseren åpne Spleis for å forstå koden.

## Serialisering

- **All serialisering og deserialisering har egne typer.** Typene beskriver i praksis et skjema, så de skilles fra domenet og mappes eksplisitt til og fra det, slik `DomainToApiMapping` i sporhund gjør. Det gjelder API, meldinger, klienter mot andre systemer og JSON i databasen. Domeneklasser serialiseres ikke direkte.
- **Typene for deserialisering har bare feltene vi bruker.** Kommer det flere felter enn vi trenger, tar vi dem ikke med. Jackson 3 ignorerer ukjente felter som standard (`FAIL_ON_UNKNOWN_PROPERTIES` er `false`).

## Persistering og meldinger

- **Den som kaller, eier transaksjonen.** Et repository får sesjonen eller transaksjonen i konstruktøren og åpner aldri en egen. Riveren eller API-behandleren åpner én transaksjon per melding eller kall og sender den videre. Har appen en `SessionContext`, henter koden repositoriene derfra i stedet for å få dem i konstruktøren.
- **Ett repository per aggregat.** For et aggregat `A` med ID-typen `I` er interfacet `ARepository`, med funksjonene `finn(I): A?`, `finnAlle[MedX]([X]): List<A>`, `lagre(A)` og `slett(A)` etter behov. `finn` returnerer `null` når aggregatet ikke finnes. `lagre` både oppretter og oppdaterer. Postgres-implementasjonen heter `PgARepository` og får transaksjonen i konstruktøren. Repositoriet lagrer og henter hele aggregatet.
- **Vi lagrer relasjonelt, ikke som JSON.** Tabellene er relasjonelle og normaliserte, også for aggregater som aldri endres. Se `råkopi` i sp-forsikring. JSON brukes bare der lagringen er polymorf i samme tabell, for eksempel en tabell for event sourcing med ulike typer hendelser, eller der det vi lagrer, allerede var JSON-tekst.
- **Kildene får egne tabeller.** Opplysningene fra et dokument som har en egen ID og ikke endres, for eksempel en inntektsmelding eller en søknad, lagres én gang med dokumentets ID som nøkkel og `ON CONFLICT DO NOTHING`. Svaret fra et register, for eksempel a-ordningen eller Sigrun, lagres i sin helhet med en egen ID, tidspunktet for oppslaget og det vi spurte om (ADR 0021). Kom svaret som JSON, lagres det som `jsonb`. Aggregatet peker på kilden med ID-en, og opplysningene det bruker fra kilden, lagres strukturert i aggregatets egne tabeller. Se `a_ordningsoppslag` i sp-sykepengegrunnlag og `råkopi` i sp-forsikring.
- **SQL er rå SQL med navngitte parametere.** Verdier sendes med `:navn`-parametere, aldri med strengsammenslåing. Unntaket er faste SQL-fragmenter som er definert i koden, for eksempel ulike deler av spørringen i en `if`/`else`. Enum-verdier lagres med `name`.
- **SQL og JSON i strenger merkes, så IntelliJ markerer syntaksen.** Bruk `@Language("PostgreSQL")` og `@Language("JSON")` på deklarasjonen: property, konstant, funksjon, parameter eller lokal variabel. På en parameter gir annotasjonen markering der funksjonen eller konstruktøren kalles, og på en `var` gjelder den også nye tilordninger. Annotasjonen virker ikke på uttrykk. Der, for eksempel på et argument eller i en `return`, skriver du `// language=PostgreSQL` på linja før strengen.
- **Meldinger går gjennom en outbox.** En Kafka-melding som følger av en endring i databasen, lagres i `outbox` fra sp-libs i samme transaksjon som endringen, slik sp-rettighetskategori gjør. Spesialist har outbox på alt (`Outbox` i `spesialist-application`). Outbox kan bare utelates når alle tre vilkårene gjelder: operasjonen blir prøvd igjen av brukeren eller systemet hvis den feiler, et avbrudd underveis gir ingen skadelige sideeffekter, og operasjonen er idempotent. Da holder det å samle meldingene i minnet og sende dem etter commit. Ikke kall `publish` midt i en transaksjon.
- **En prosess som må vente på et asynkront svar, bruker en process manager.** Må en prosess sende en melding og vente på svaret før den fortsetter, for eksempel et behov på rapiden, lagrer den hvor den stoppet, og fortsetter når svaret kommer. Tilstanden ligger i databasen, så prosessen overlever restart og ny fordeling av partisjoner, og den blokkerer ikke mens den venter. Meldingen bærer en ID som svaret tar med tilbake, slik at prosessen finnes igjen ([Correlation Identifier](https://www.enterpriseintegrationpatterns.com/patterns/messaging/CorrelationIdentifier.html)). Mønsteret er [Process Manager](https://www.enterpriseintegrationpatterns.com/patterns/messaging/ProcessManager.html) fra Enterprise Integration Patterns. I Spesialist kaller vi implementasjonen «kommando» eller «kommandokjede», se `Command`, `MacroCommand` og `CommandContext`, der behovet bærer `contextId`. Navnet «kommando» eller «command» er misvisende, fordi mønsteret ikke handler om kommandoer.

## Felleskode

- **Bruk sp-libs før du skriver eget.** Finnes det en modul i `sp-libs/` (for eksempel `outbox`, `leader-election`, `postgres`, `logging` eller `testing`), bruk den i stedet for en egen variant i appen.

## Verktøy

- **Node-repoer bruker pnpm.** Installer og kjør pakker med `pnpm` og `pnpm dlx`, aldri med `npm` eller `npx`. pnpm gir bedre vern mot angrep i forsyningskjeden, som har rammet npm-økosystemet mye den siste tida.

## API

- **Feil returneres som Problem Details.** Feilsvar følger RFC 9457 med `type`, `title`, `status` og `detail`, slik `ApiHttpProblemDetails` i spesialist og `ProblemResponse` i sp-forsikring gjør.

## Integrasjoner

- **Scope og URL regnes ut, men kan overstyres.** Vi kaller tjenester i samme namespace og cluster som appen selv, så scope og URL følger av navnet på tjenesten: scopet er `api://<NAIS_CLUSTER_NAME>.<NAIS_NAMESPACE>.<app>/.default` og URL-en `http://<app>`. Appens oppsett regner dem ut fra miljøvariablene Nais setter, og klienten får dem i konstruktøren, så testene kan sende inn egne verdier.

## Tester

- **Vi tester enten hele løpet eller domenelogikken.** De fleste testene er enten E2E-aktige tester gjennom alle integrasjonene, eller tester av domenelogikk. Hypotesen er at E2E-testene gir mest verdi selv om de tar lengst tid, så de dekker mesteparten. Særtilfeller dekkes av domenetester, slik `SammenligningTest` i sp-sykepengegrunnlag gjør. Logglinjer verifiseres ikke.
- **E2E-tester kjører mot så ekte instanser som mulig.** Postgres og Kafka er ekte, gjennom `TestDatabase` fra test fixtures i `postgres` og `TestKafka` fra `kafka-test` i sp-libs. Andre tjenester over HTTP fakes med WireMock, og OAuth2 med mock-oauth2-server. Tester med `TestRapid` regnes ikke som E2E, selv om mange av testene vi kaller E2E-tester, bruker den.
- **E2E-tester isolerer seg gjennom ulike objekter.** Testene deler database og Kafka, så hver test gjelder sine egne objekter, vanligvis en person med et generert fødselsnummer. De tømmer ikke tabeller eller topics og antar ingenting om alle radene i en tabell. Ingen E2E-test avhenger av at en annen har kjørt først.
- **En test som trenger ressursene for seg selv, kjører som `@Isolated`.** Da kjører ingen andre tester samtidig, og testen kan for eksempel tømme databasen først. Det er å foretrekke framfor å teste på et lavere nivå, men bruk det bare der det trengs, og ikke så mye at testene blir mye tregere.
- **Mellomnivået brukes når E2E blir for tungt.** Har appen mange og store integrasjoner, eller må testen kontrollere delte ressurser, kan det lønne seg å teste mellom E2E og domenet, med fakes og `InMemory*Repository` for resten. I onion-arkitektur har hver infrastrukturmodul tester mot en ekte instans av sin egen integrasjon, for eksempel ekte Kafka bak Kafka-modulen, mens de andre integrasjonene er fakes. Spesialist gjør dette.
- **Postgres og Kafka i tester kommer fra sp-libs.** `TestDatabase` og `TestKafka` bruker serverne i `TEST_POSTGRES_JDBC_URL` og `TEST_KAFKA_BOOTSTRAP_SERVERS` når variablene er satt, og starter bare testcontainere når de mangler. Da kan testene kjøre i sandkassen til en kodeagent, der Docker ikke er tilgjengelig. Mange repoer bruker fortsatt `postgres-testdatabaser` (`DatabaseContainers`) fra tbd-libs eller egne testcontainere. Bytt dem ut når du likevel endrer repoet, som i spock. Det trengs ingen egen ticket.
- **Ikke bruk mockk eller Mockito.** Test mot ekte instanser eller fakes. Mock-biblioteker brukes bare der koden avhenger av legacy-kode som det er utenfor scope å endre.
- **Testdata lages med `lag*`-funksjoner.** En fixture som `lagForsikringsvurdering(...)` har standardverdier for alt, og testen overstyrer bare det den handler om. Kaller testen produksjonskode der standardverdier ville gjort testen kortere, lager testen en egen funksjon med standardverdier som delegerer til produksjonskoden.
- **Alle ID-er genereres.** Hardkod ikke identitetsnumre, organisasjonsnumre, Nav-identer, UUID-er eller andre ID-er. Bruk hjelpefunksjonene i `sp-libs/testing`, som `lagIdentitetsnummer()`, `lagOrganisasjonsnummer()` og `lagNavIdent()`. Andre verdier som skal genereres, lages med Datafaker.

## Rapiden

- **Behov heter det de spør om, i PascalCase.** En domenetjeneste som vurderer et vilkår, svarer på to behov: `<Vilkår>vurdering` gjør vurderingen og svarer med ID-en til den, og `<Vilkår>vurderingResultat` tar ID-en og svarer med utfallet. Eksempler er `Opptjeningsvurdering` og `OpptjeningsvurderingResultat`, og `Forsikringsvurdering` og `ForsikringsvurderingResultat`. Endrer et behov kontrakten på en måte som ikke er bakoverkompatibel, får det nytt navn med `V2`-suffiks (`ArbeidsforholdV2`).
- **Input ligger under behovsnavnet, felles felter på toppnivå.** Input til behovet ligger i et objekt med samme navn som behovet (`Rettighetskategori.skjæringstidspunkt`). `fødselsnummer`, `vedtaksperiodeId`, `behandlingId`, `organisasjonsnummer` og `yrkesaktivitetstype` ligger på toppnivå, slik Spleis sender dem, og slik MDC-oppsettet leser dem.
- **Løsningen ligger under `@løsning.<Behov>`.** Løsningen er et objekt, også når den bare har ett felt. ID-en til vurderingen heter `id` (`@løsning.Opptjeningsvurdering.id`).
- **Personen heter `fødselsnummer` på rapiden.** Feltet heter `fødselsnummer` også når verdien er et D-nummer, og meldingen publiseres med fødselsnummeret som key.
- **Hendelser heter `endret_<vurdering>` i snake_case.** Når en vurdering endrer seg utenom et behov, for eksempel etter en manuell vurdering, publiserer tjenesten `endret_<vilkår>vurdering` med `fødselsnummer`, `skjæringstidspunkt`, `<vilkår>vurderingId` og eventuelt `manuellVurdering`. Spleis tar imot alle disse i `EndretVurderingPåSkjæringstidspunktRiver`, så en ny vurdering må bare legges til der.
- **Et behov som ikke kan løses, får ikke svar.** Klarer ikke tjenesten å løse behovet, logger den feilen med `loggError` og publiserer ingen løsning. Den svarer aldri med en halv eller gjettet løsning.
