---
name: grill-vors
description: A relentless interview to understand the problem behind a gjenstående ting in sp-gjenstaende, before anyone designs a solution. Ends in a problemnotat in sp-sas-issues.
disable-model-invocation: true
---

# Grill problem

This covers steps 1 and 2 in Puls, Nav's template for product discovery: Kontekst og bakgrunn and Problemforståelse. `/grill-with-docs` takes over where this ends, with scope and solution. Talk to the user in Norwegian bokmål.

Taking sykepenger out of Infotrygd is the given goal. Take it as settled, and spend the session on what this case needs to get there.

Stay in the **problem space** the whole session. When someone proposes a solution, write it down as a hypothesis or under `Idéer` in the notat, and steer back to the problem. Hunt for the **rotårsak** behind every symptom the user describes.

Open the grilling canvas first, as described in `.github/extensions/grilling/CANVAS.md`, and use it for every round and draft in the session.

Set `oppdater.fase` to «Steg N av 8: <Norwegian step name>» at each step. Show the first draft and every revision as `vis_dokument` with the stable title `Problemnotat`. Put the actual issue title inside the document.

## 1. Read the gjenstående ting

The user points to an issue in `navikt/sp-gjenstaende`. Read it with its comments, its parent tema and område, and the issues it is blocked by or blocks:

```sh
gh issue view <n> -R navikt/sp-gjenstaende --json number,title,body,labels,comments,parent,state
```

Note the kildelabeler (`kilde:<id>`, resolved through `sp-gjenstaende/KILDER.md`), the `team:` labels, `ut-av-infotrygd`, `usikkerhet:` and `størrelse:`, and the newest comment starting with `<!-- verifisert-mot-koden -->`. The concepts are defined in `sp-gjenstaende/AGENTS.md`.

Restate the gjenstående ting in two sentences and show it as a document in the canvas.

Done when the restatement is in the canvas.

## 2. Start the groundwork

Gather what is already known, so the user only answers what the sources can't. Dispatch these right away as background sub-agents, in parallel, and go on to step 3 while they run:

- **Tidligere arbeid**: search `navikt/sp-sas-issues`, open and closed, for specs, tickets, avklaringer and problemnotater on the topic. Search with the fagbegrep, the words a saksbehandler would use, and the paragraph. Read every hit that may be relevant, and the issues linked under «Relatert» in the gjenstående ting.
- **Brukerinnsikt**: search related issue comments, `sp-sas-whiteboard` and linked research reports for interviews, observations, support requests and saksbehandler experience. For each user group, return the task, observed obstacle and consequence with source, method and date. Distinguish direct observations from second-hand accounts. Use anonymised summaries only.
- **Omfang og effekt**: look for existing aggregate measurements in linked reports, dashboards, queries and previous issues. Trace relevant counters in the affected repos. Report cases and distinct users separately, manual steps and processing time, with period, population, unit and source. A counter definition is not a measurement. For missing or inaccessible data, name the gap and how to measure it.
- **Loven**: run `folketrygdloven` for every paragraph in the kildelabeler and the issue text, and for paragraphs the topic obviously touches. Run `regelspesifisering` for the same paragraphs.
- **Domenet**: search `GLOSSARY.md` and `docs/adr/` for the concepts in the issue.
- **Dagens løsning**: find how Spleis, Spesialist, speil-appen and Spedisjon handle the case today, and where the case ends up in Infotrygd. List every faktum, vilkår and beregning the case touches, with the saksbehandlingsnivåer it supports today (defined in `GLOSSARY.md`), or «finnes ikke». Every claim gets a repo and a class or function name.

Done when every sub-agent is dispatched.

## 3. Register participants and capture initial hypotheses

Call the Skill tool for "tverrfaglig-oppstart" and complete it while the groundwork runs. Ask the user to confirm the restatement from step 1 in the same round as the first question.

Before presenting any findings, even if agents finish early, ask an exploratory round (`utforskende: true`) about suspected causes, affected users, scale and uncertainty. Record the team's own «Vi tror at» and «Vi vil finne ut» in `Antakelser før forarbeidet`. Proceed only after the group has answered or explicitly has no assumptions. Preserve that starting point when evidence contradicts it.

## 4. Write the draft

After step 3 and all six reports, fill the `<problemnotat-template>`. Compare each original hypothesis with evidence. Mark each claim **Dokumentert** (cite source), **Bekreftet av teamet** (experience), **Hypotese** or **Må avklares**. Code alone establishes system behaviour, not user impact. Mark gaps even in partially documented sections.

Show the draft with its knowledge summary. Done when every section has findings or explicit gaps.

## 5. Grill the gaps

Call the Skill tool for "grilling" and "domain-modeling". Start with gaps from step 4 in the order below. Refresh the full note and knowledge summary after each round.

Each section has its own bar:

- **Oppdrag**: what must be true for these cases to be handled without Infotrygd, and a nullpunktsmåling: which numbers tell us how big the problem is today, for example how many cases end up in Infotrygd. When the user names a number nobody has, record where it could come from.
- **Problem**: test the causal links between the three perspectives in the template. Identify symptoms and check the root cause against evidence. Ask what would contradict it.
- **Brukere og brukerreise**: walk through one concrete case in order, including handoffs. Check each current obstacle against user insight and describe what the user should be able to do instead, independently of implementation.
- **Hypoteser**: every belief the group holds but has not verified, as «Vi tror at …» and «Vi vil finne ut …». Fill «Vi vet nå at …» when a fact from the groundwork or the session settles one.
- **Juridiske rammer**: for every paragraph, answer **«hva betyr dette for hva vi kan designe»**. A list of paragraphs alone does not meet the bar. Record what the law requires and forbids, where the regelspesifisering differs from the law or the rundskriv, known disagreements on interpretation, and whether we need a PVK or a ROS-analyse. Every regelspørsmål that must be settled before we can design becomes an avklaring with an owner.

Done when every gap is resolved or has an owner and a classification: `Problemforståelse`, `Løsningsdesign` or `Kan avklares underveis`. Reuse the canvas answers and ask only for missing information.

## 6. Decide the way forward

Ask one round with your recommendation. Offer «Videre» only when neither problem understanding nor design is blocked. Name blockers and owners otherwise.

- **Videre**: the problem is understood well enough to design. Propose a spec slug for `/grill-with-docs` and `/to-spec`.
- **Avklare først**: open avklaringer block the design. Name which.
- **Parkere**: the problem is real but not now. Say why.
- **Ikke nødvendig**: the session showed that the gjenstående ting isn't needed to take sykepenger out of Infotrygd. Step 8 closes it in `sp-gjenstaende` after the user confirms.

Then ask the user to confirm shared understanding.

## 7. Confirm

Run the text through `klarsprak`. Show the final version of everything you will write to GitHub as documents in the canvas: the problemnotat with its title, each avklaring with title, type label and owner, the comment on the gjenstående ting, and, for «Ikke nødvendig», the closing comment. Then ask one round: «Skal jeg opprette dette i GitHub?», with alternatives **Opprett** and **Endre først**.

Write nothing to GitHub before the user answers **Opprett**. For **Endre først**, make the changes, show the documents again and ask again.

Done when the user has answered **Opprett** to the version you are about to publish.

## 8. Publish

Publish exactly the confirmed version:

1. Create the label once if it doesn't exist: `gh label create problemnotat -R navikt/sp-sas-issues --color fbca04 --description "Problemnotat fra /grill-vors"`.
2. Publish the notat as one issue in `navikt/sp-sas-issues` with the label `problemnotat`. Use the title of the gjenstående ting, rewritten as a problem if needed. If a problemnotat for the same gjenstående ting exists, update its body instead.
3. Create each avklaring as described in `docs/agents/issue-tracker.md` under «Avklaringer», with `--parent <problemnotat>` and without an `epic:` label. `/to-spec` adds the epic label later.
4. Comment on the gjenstående ting in `navikt/sp-gjenstaende` with a link to the problemnotat and the decision from step 6. For «Ikke nødvendig», also close it as described in `sp-gjenstaende/AGENTS.md` under «Ikke nødvendig».

Tell the user the issue number and URL.

<problemnotat-template>

**Gjenstående ting:** navikt/sp-gjenstaende#<n>

**Deltakere:** and **Tverrfaglighet:** from `tverrfaglig-oppstart`.

**Veien videre:** the decision from step 6, with the proposed spec slug when it is «Videre».

## Kunnskapsstatus

Summarise counts by claim status and list remaining blockers by topic. Reconcile with the body before each revision.

## Oppdrag

What must be true for these cases to be handled without Infotrygd, and the nullpunktsmåling.

## Problem

- **Brukerproblem:** who tries to achieve what, where they get stuck and the consequences.
- **Forretningsproblem:** consequences for Nav and its mission.
- **Systemproblem:** the specific limitation in today's processing.
- **Symptomer og rotårsak:** distinguish observed symptoms from verified or suspected causes.

## Dagens løsning

How the case flows today in Speil and Infotrygd, with repo and class or function for every claim. Then a list of every faktum, vilkår and beregning the case touches, with its saksbehandlingsnivåer today.

## Brukere og brukerreise

Primary and secondary users, their needs, evidence and scale. Use two ordered tables with matching step references:

### Dagens brukerreise

Steg | Aktør | Handling og system | Fungerer / Fungerer ikke / Usikkert | Konsekvens | Kilde

### Ønsket brukerreise

Steg | Aktør | Hva skal brukeren kunne gjøre? | Ønsket effekt | Hvordan måler vi den?

End with «Hvordan kan vi …?» without prescribing a solution.

## Hypoteser

A table with the columns «Vi tror at», «Vi vil finne ut» and «Vi vet nå at». Leave the last column empty until we know.

## Juridiske rammer

Per paragraph: what the law says, how the rundskriv and the regelspesifisering interpret it, and what this means for what we can design. Then PVK and ROS: needed, existing or not relevant.

## Idéer

Solutions that came up during the session, without assessment. `/grill-with-docs` picks them up.

## Åpne spørsmål og avklaringer

Spørsmål | Eier | Hva blokkeres? | Neste undersøkelse | Lenke til eventuell avklaring

## Kilder

Links to earlier work in `navikt/sp-sas-issues`, ADRs, glossary entries and the paragraphs used. Use full URLs to sas-meta, as in `docs/agents/issue-tracker.md`.

</problemnotat-template>
