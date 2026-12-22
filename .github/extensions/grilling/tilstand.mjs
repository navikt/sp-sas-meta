export const MODUSER = ['anbefaling', 'alternativer', 'eget', 'usikker'];
export const STATUSER = ['jobber', 'venter', 'ferdig'];
const MAKS_AKTIVITET = 40;
const MAKS_AKTIVITETSTEKST = 160;

export function lagTilstand() {
    return {
        versjon: 0,
        kontekst: { skill: null, tittel: null, lenke: null, fase: null, deltakere: [] },
        status: 'jobber',
        melding: null,
        runde: null,
        historikk: [],
        dokumenter: [],
        aktivitet: [],
        subagenter: Object.create(null),
        sisteMelding: null,
        brukermelding: null,
        okt: { modell: null, kontekst: null, nanoAiu: null },
    };
}

export function endret(tilstand) {
    tilstand.versjon += 1;
}

function tekst(verdi) {
    return typeof verdi === 'string' ? verdi.trim() : '';
}

function kort(verdi, maks = MAKS_AKTIVITETSTEKST) {
    const t = tekst(verdi).replace(/\s+/g, ' ');
    return t.length > maks ? `${t.slice(0, maks - 1)}…` : t;
}

export function settKontekst(tilstand, input) {
    const k = tilstand.kontekst;
    if (tekst(input?.skill)) k.skill = tekst(input.skill);
    if (tekst(input?.tittel)) k.tittel = tekst(input.tittel);
    if (tekst(input?.lenke)) k.lenke = tekst(input.lenke);
    endret(tilstand);
}

function lagSporsmal(s, i) {
    const id = tekst(s?.id) || `Q${i + 1}`;
    const tittel = tekst(s?.tittel);
    if (!tittel) throw new Error(`${id} mangler tittel`);
    const alternativer = Array.isArray(s.alternativer)
        ? s.alternativer.map((a, j) => {
              const verdi = tekst(a?.verdi) || tekst(a?.tittel);
              if (!verdi) throw new Error(`${id}: alternativ ${j + 1} mangler verdi og tittel`);
              return {
                  verdi,
                  tittel: tekst(a.tittel) || verdi,
                  beskrivelse: tekst(a.beskrivelse) || null,
                  anbefalt: !s.utforskende && a.anbefalt === true,
              };
          })
        : [];
    if (new Set(alternativer.map((a) => a.verdi)).size !== alternativer.length)
        throw new Error(`${id}: to alternativer har samme verdi`);
    const utforskende = s.utforskende === true;
    const anbefaling = utforskende ? '' : tekst(s.anbefaling);
    if (!utforskende && !anbefaling && !alternativer.length) throw new Error(`${id} mangler anbefaling`);
    return {
        id,
        tittel,
        utforskende,
        tekst: tekst(s.tekst) || null,
        anbefaling: anbefaling || null,
        alternativer,
        flervalg: alternativer.length > 0 && s.flervalg === true,
    };
}

export function visRunde(tilstand, input) {
    if (!Array.isArray(input?.sporsmal) || !input.sporsmal.length) throw new Error('sporsmal må ha minst ett spørsmål');
    const sporsmal = input.sporsmal.map(lagSporsmal);
    if (new Set(sporsmal.map((s) => s.id)).size !== sporsmal.length) throw new Error('To spørsmål har samme id');
    const nummer = (tilstand.runde?.nummer ?? tilstand.historikk[0]?.nummer ?? 0) + 1;
    tilstand.runde = { nummer, overskrift: tekst(input.overskrift) || null, sporsmal };
    tilstand.status = 'venter';
    tilstand.melding = null;
    if (tilstand.brukermelding) tilstand.brukermelding.venter = false;
    endret(tilstand);
    return { runde: nummer };
}

export function visDokument(tilstand, input) {
    const tittel = tekst(input?.tittel);
    const markdown = tekst(input?.markdown);
    if (!tittel) throw new Error('tittel mangler');
    if (!markdown) throw new Error('markdown mangler');
    const dokument = { tittel, markdown, oppdatert: new Date().toISOString() };
    const i = tilstand.dokumenter.findIndex((d) => d.tittel === tittel);
    if (i < 0) tilstand.dokumenter.push(dokument);
    else if (tilstand.dokumenter[i].markdown !== markdown) {
        dokument.forrige = tilstand.dokumenter[i].markdown;
        tilstand.dokumenter[i] = dokument;
    }
    endret(tilstand);
    return { dokumenter: tilstand.dokumenter.map((d) => d.tittel) };
}

export function oppdater(tilstand, input) {
    const k = tilstand.kontekst;
    if (input?.fase !== undefined) k.fase = tekst(input.fase) || null;
    if (Array.isArray(input?.deltakere)) k.deltakere = input.deltakere.map(tekst).filter(Boolean);
    if (input?.status !== undefined) {
        if (!STATUSER.includes(input.status)) throw new Error(`status må være en av ${STATUSER.join(', ')}`);
        tilstand.status = input.status;
        if (input.status === 'ferdig') tilstand.runde = null;
        if (input.status !== 'jobber' && tilstand.brukermelding) tilstand.brukermelding.venter = false;
    }
    if (input?.melding !== undefined) tilstand.melding = tekst(input.melding) || null;
    endret(tilstand);
    return { ok: true };
}

function beskrivVerktoy(data) {
    const a = data.arguments && typeof data.arguments === 'object' ? data.arguments : {};
    const detalj =
        a.description ??
        a.intent ??
        a.skill ??
        a.pattern ??
        a.query ??
        a.url ??
        (typeof a.path === 'string' ? a.path.split('/').slice(-2).join('/') : null) ??
        a.command;
    return kort(detalj ? `${data.toolName}: ${detalj}` : data.toolName);
}

const STILLE_VERKTOY = new Set(['report_intent', 'invoke_canvas_action', 'open_canvas', 'list_canvas_capabilities']);

/** Gjør om en hendelse i økten til en linje i aktivitetslista, eller null når den ikke skal vises. */
export function aktivitetFra(hendelse) {
    const d = hendelse?.data ?? {};
    switch (hendelse?.type) {
        case 'assistant.intent':
            return d.intent ? { type: 'intensjon', tekst: kort(d.intent) } : null;
        case 'tool.execution_start':
            if (hendelse.agentId || d.parentToolCallId || STILLE_VERKTOY.has(d.toolName)) return null;
            return { type: 'verktoy', tekst: beskrivVerktoy(d) };
        case 'subagent.started':
            return { type: 'underagent', tekst: kort(`Startet ${d.agentDisplayName ?? d.agentName}: ${d.agentDescription ?? ''}`) };
        case 'session.compaction_complete':
            return { type: 'verktoy', tekst: 'Komprimerte samtalen for å frigjøre kontekst' };
        case 'subagent.completed':
            return { type: 'underagent', tekst: kort(`Ferdig: ${d.agentDisplayName ?? d.agentName ?? 'underagent'}`) };
        case 'subagent.failed':
            return { type: 'underagent', tekst: kort(`Feilet: ${d.agentDisplayName ?? d.agentName ?? 'underagent'}`) };
        default:
            return null;
    }
}

export function settMetrikker(tilstand, metrikker) {
    if (!metrikker) return;
    if (Number.isFinite(metrikker.totalNanoAiu)) tilstand.okt.nanoAiu = metrikker.totalNanoAiu;
    if (tekst(metrikker.currentModel)) tilstand.okt.modell = tekst(metrikker.currentModel);
    endret(tilstand);
}

export function registrerHendelse(tilstand, hendelse) {
    const d = hendelse?.data ?? {};
    if (hendelse?.type === 'subagent.started') {
        tilstand.subagenter[d.toolCallId] = tekst(d.agentDisplayName) || tekst(d.agentName) || 'Ukjent subagent';
    } else if (hendelse?.type === 'subagent.completed' || hendelse?.type === 'subagent.failed') {
        delete tilstand.subagenter[d.toolCallId];
    }
    if (hendelse?.type === 'session.usage_info') {
        if (!hendelse.agentId && Number.isFinite(d.currentTokens) && Number.isFinite(d.tokenLimit)) {
            tilstand.okt.kontekst = { brukt: d.currentTokens, grense: d.tokenLimit };
            endret(tilstand);
        }
        return;
    }
    if (hendelse?.type === 'assistant.usage') {
        const nano = d.copilotUsage?.totalNanoAiu;
        if (Number.isFinite(nano)) tilstand.okt.nanoAiu = (tilstand.okt.nanoAiu ?? 0) + nano;
        if (!hendelse.agentId && tekst(d.model)) tilstand.okt.modell = tekst(d.model);
        endret(tilstand);
        return;
    }
    if (hendelse?.type === 'session.idle') {
        if (tilstand.status === 'jobber') tilstand.status = 'venter';
        if (tilstand.brukermelding) tilstand.brukermelding.venter = false;
        endret(tilstand);
        return;
    }
    if (hendelse?.type === 'assistant.message' && !hendelse.agentId && !d.parentToolCallId) {
        if (tekst(d.content)) {
            tilstand.sisteMelding = { tekst: tekst(d.content), tid: hendelse.timestamp ?? new Date().toISOString() };
            endret(tilstand);
        }
        return;
    }
    const linje = aktivitetFra(hendelse);
    if (!linje) return;
    tilstand.aktivitet.unshift({ ...linje, tid: hendelse.timestamp ?? new Date().toISOString() });
    tilstand.aktivitet.length = Math.min(tilstand.aktivitet.length, MAKS_AKTIVITET);
    if (tilstand.status === 'venter' && !tilstand.runde) tilstand.status = 'jobber';
    endret(tilstand);
}
