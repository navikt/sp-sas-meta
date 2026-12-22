---
name: grill-with-docs
description: A relentless interview to sharpen a plan or design, which also creates docs (ADR's and glossary) as we go.
disable-model-invocation: true
---

Open the grilling canvas first, as described in `.github/extensions/grilling/CANVAS.md`, and use it for every round and draft in the session.

0. When starting from a problemnotat, read the current issue and its avklaringer before design or documentation changes. Check `Veien videre`:
   - **Avklare først**: list outstanding blockers and owners. If resolved, request a new decision in `/grill-vors`. Stop either way.
   - **Parkere** or **Ikke nødvendig**: report the reason and stop.
   - Missing, inaccessible or ambiguous decision: request clarification and stop.
   - **Videre**: stop and report any unresolved blockers for problem understanding or design. Carry non-blocking questions forward. Start at scope using `Ønsket brukerreise`, `Idéer` and `Juridiske rammer`: the smallest change that removes the case from Infotrygd, what to park, team ownership and dependencies. Carry participants over to step 1.
1. Call the Skill tool for "tverrfaglig-oppstart" and complete it before the first grilling round.
2. Call the Skill tool for "grilling" and "domain-modeling", and grill until the frontier is empty. Once the plan's scope is settled, call the Skill tool for "saksbehandlingsnivaer" and complete it before the rounds about how.
3. Call the Skill tool for "after-grilling" and complete it. Then ask the user to confirm shared understanding.
