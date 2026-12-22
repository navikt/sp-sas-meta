# Grilling-canvaset

The canvas `grilling` lets the user answer grilling rounds with buttons in a browser instead of in the terminal. It also shows drafts as documents, a log of what you are doing, and the session's context window, AI-kreditter and model. The log and the session state update by themselves. The extension is in this folder.

## Open it

Open it at the start of the session with `open_canvas`, `canvasId` `grilling`, and the input `skill` (for example `grill-vors`), `tittel` (what the session is about) and `lenke` (the issue it starts from, if any). Write the link from the result to the user, since the browser doesn't always open by itself.

If `grilling` is missing from the canvases, call `extensions_reload` and try once more with a new `instanceId`. If it is still missing, run the session in the terminal as usual.

## While it is open

The «Aktivitet og øktinformasjon» summary shows the number and names of running subagents even when collapsed. Give each background task a distinct, descriptive name.

- **Rounds**: put every question to the user in a round with `vis_runde`, also the forms from `tverrfaglig-oppstart` and the other checkpoints, instead of `ask_user` or questions in plain text. Each question in the `grilling` format maps to one item in `sporsmal`: the number as `id`, the title as `tittel`, the body as `tekst` and the recommended answer as `anbefaling`. A question with fixed choices, such as the participants or the way forward, gets `alternativer` with `anbefalt: true` on the recommended ones, and `flervalg: true` when the user can pick several. Then end your turn.
- **Exploration**: set `utforskende: true` for hypotheses, observations and needs. Omit `anbefaling` and `anbefalt`. Use free text unless there are known choices. Keep publication choices unmarked so they require an explicit selection.
- **Answers** come as one message starting with `[canvas grilling]`. «Vet ikke ennå» is an open question. Copy its owner and blocking level into the note and follow up only on missing details.
- **Problemnotat**: use the title `Problemnotat` throughout. It opens by default and the canvas compares consecutive distinct revisions. Include `## Kunnskapsstatus` near the top and set `fase` to the numbered step.
- **Documents**: show every draft and summary you would otherwise print, with `vis_dokument`: the draft problemnotat, the `Deltakere` summary and the result of each checkpoint. Send the whole document again under the same `tittel` when it changes.
- **Progress**: call `oppdater` with `fase` when you move to a new step in the skill, and with `deltakere` when `tverrfaglig-oppstart` is done. When the session is over, call it with `status: ferdig` and a `melding` with the links to what you published.
- **Terminal**: keep replies in the terminal to one short line. The canvas shows your latest message.
