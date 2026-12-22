---
name: regelspesifisering
description: "Les regelspesifiseringen for folketrygdloven kapittel 8, Navs tolkning av hver paragraf eksportert fra Confluence til `.ignored/regelspesifisering/`. Bruk når noen nevner regelspesifiseringen, eller når en paragraf i kapittel 8 skal tolkes for design, for eksempel i grill-vors."
---

# Regelspesifiseringen for kapittel 8

Regelspesifiseringen ligger i `.ignored/regelspesifisering/` på roten av sas-meta, med én fil per paragraf. Mappa er ikke sjekket inn, så den finnes bare hos dem som har lagt den der selv.

## Når mappa mangler

Sjekk først at det ligger `.md`-filer i `.ignored/regelspesifisering/`. Er mappa tom eller borte, stopper du her. Si fra til brukeren, og skriv det samme i utkastet eller svaret du lager:

> Regelspesifiseringen er ikke lest, fordi den ikke ligger i `.ignored/regelspesifisering/`. Du kan be Håvard Andersen (@nav-havard) om en kopi, eller eksportere kapittel 8 fra Confluence og gjøre den om til Markdown selv. Vi jobber med å flytte regelspesifiseringen til et sted der alle kan lese den.

## Slik slår du opp en paragraf

1. Glob filen for paragrafen: `8-2-*.md` for § 8-2 og `8-7a-*.md` for § 8-7 a. Bindestreken til slutt holder § 8-20 til § 8-29 utenfor. Forslaget til ny § 8-20 ligger i `ny-8-20-*.md`. `README.md` lister alle filene.
2. Hver fil har seksjonene Lovtekst, Endringsforslag, Avklaringer og Tolkning og anvendelse, med én `###`-overskrift per ledd eller punktum under Tolkning og anvendelse. Les overskriftene først, og deretter leddene spørsmålet gjelder.

## Slik svarer du

- Vis til paragraf, ledd og overskriften i regelspesifiseringen du bygger på.
- Hold regelspesifiseringen fra loven og rundskrivet, som du slår opp med `folketrygdloven`. Skriv hvor regelspesifiseringen avviker fra loven eller rundskrivet.
- Feltene `Status` og `Lukket` øverst i filen viser hvor ferdig og hvor gammel tolkningen er. Nevn dem når tolkningen ikke er ferdig eller er gammel.
