---
name: saksbehandlingsnivaer
description: Early checkpoint for a grilling session. Settles which saksbehandlingsnivå (5 to 1) each faktum, vilkår or beregning in the plan gets now, which level is the goal, and what happens when the automation falls short. Use in /grill-me and /grill-with-docs once the plan's scope is known, or when a plan builds functionality that fetches facts, assesses a vilkår or calculates.
---

# Saksbehandlingsnivåer

Run this as soon as the grilling has settled what the plan builds, and before the rounds about how. The chosen level shapes the rest of the design tree: data sources, contracts, saksbehandlerhandlinger, totrinnsvurdering and what speil-appen shows. Talk to the user in Norwegian bokmål and use the `grilling` round format.

## The levels

Defined in `GLOSSARY.md` under `Saksbehandlingsnivåer`. **Speil** means the whole system, not only speil-appen. Short form with examples:

- **Nivå 5 – automatisk innhenting**: Speil reacts to a signal about a change in AAReg, fetches the facts and assesses the vilkår.
- **Nivå 4 – ny innhenting**: the saksbehandler presses a button to fetch the facts from AAReg again. The assessment is automatic.
- **Nivå 3 – valg av avklart faktum**: the saksbehandler picks another inntektsmelding. The assessment is automatic.
- **Nivå 2 – endring av fakta**: the saksbehandler corrects the fetched facts, for example the fom-date of an arbeidsforhold. The assessment is automatic.
- **Nivå 1 – manuell vurdering**: the saksbehandler assesses the vilkår or beregning, whether or not Speil has assessed it.

A higher level gives better efficiency, likebehandling and data quality. A lower level gives more flexibility and freedom for the saksbehandler. There is no right answer: the choice is steered by **kost**, **nytte** and **prioritering for å nå ut av Infotrygd**. Ground every recommendation in those three.

## 1. List the subjects

From the design tree so far, list every faktum, vilkår and beregning the plan creates or changes. Look up in the code which levels each one supports today (Spleis, Spesialist, speil-appen and the domenetjenester checked out under sas-meta) instead of asking the user. When the session started from a problemnotat, its `Dagens løsning` already lists the subjects and levels: start from that list and check it against the code.

Done when every subject is listed with its levels today, or "nytt" when it does not exist yet.

## 2. Ask the level round

For each subject, ask in one round, each with your recommendation:

1. **Nå**: Which levels do we build in this plan? A subject can support several, for example nivå 5 with nivå 3 and nivå 1 for the cases nivå 5 gets wrong.
2. **Mål**: Which level is the goal, if higher than now? The gap goes into `Utenfor omfang` in the spec.
3. **Når automatikken ikke strekker til**: What does the saksbehandler do when the levels we build do not cover the case: a lower level, a varsel, or forkasting to Infotrygd?

For every chosen level from 4 to 1, add follow-ups as new branches: what the saksbehandlerhandling contains, whether it needs totrinnsvurdering, and whether the saksbehandler's choice survives a new fetch on nivå 5.

Done when every subject has a settled answer to all three questions, or an open question with a named owner.

## 3. Record the result

Write the summary in the conversation, so `to-spec` carries it into the spec:

```
**Saksbehandlingsnivåer:**
- <faktum, vilkår eller beregning>: nå nivå <n, m>, mål nivå <n>, ellers <lavere nivå, varsel eller forkasting>. <Begrunnelse i kost, nytte og prioritering.>
```

"Ingen fakta, vilkår eller beregninger" is a valid result: it records that the question was asked.
