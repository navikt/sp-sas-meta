import assert from 'node:assert/strict';
import { test } from 'node:test';

import { behandleSvar } from './svar.mjs';
import { lagTilstand, oppdater, registrerHendelse, settMetrikker, visDokument, visRunde } from './tilstand.mjs';

function medRunde() {
    const tilstand = lagTilstand();
    visRunde(tilstand, {
        overskrift: 'Oppdrag',
        sporsmal: [
            { id: 'Q1', tittel: 'Hvorfor nå', anbefaling: 'Fordi Infotrygd skal av' },
            {
                id: 'Q2',
                tittel: 'Deltakere',
                flervalg: true,
                alternativer: [
                    { verdi: 'kari', tittel: 'Kari (@kari)', anbefalt: true },
                    { verdi: 'ola', tittel: 'Ola (@ola)' },
                ],
            },
        ],
    });
    return tilstand;
}

test('vis_runde nummererer rundene fortløpende, også etter svar', () => {
    const tilstand = medRunde();
    assert.equal(tilstand.runde.nummer, 1);
    assert.equal(tilstand.status, 'venter');
    behandleSvar(tilstand, {
        type: 'runde',
        runde: 1,
        svar: [
            { id: 'Q1', modus: 'anbefaling' },
            { id: 'Q2', modus: 'alternativer', valgte: ['kari'] },
        ],
    });
    assert.equal(tilstand.runde, null);
    assert.equal(visRunde(tilstand, { sporsmal: [{ id: 'Q1', tittel: 'Neste', anbefaling: 'Ja' }] }).runde, 2);
});

test('utforskende spørsmål utelater anbefalinger både med og uten alternativer', () => {
    const t = lagTilstand();
    visRunde(t, { sporsmal: [
        { tittel: 'Hva tror vi?', utforskende: true },
        { tittel: 'Hvem?', utforskende: true, anbefaling: 'Kari', alternativer: [{ verdi: 'Kari', anbefalt: true }] },
    ] });
    assert.equal(t.runde.sporsmal[0].anbefaling, null);
    assert.equal(t.runde.sporsmal[1].anbefaling, null);
    assert.equal(t.runde.sporsmal[1].alternativer[0].anbefalt, false);
});

test('eier og blokkering følger det åpne spørsmålet til agenten og historikken', () => {
    const t = lagTilstand();
    visRunde(t, { sporsmal: [{ tittel: 'Hvor mange?', utforskende: true }] });
    const svar = { id: 'Q1', modus: 'usikker', eier: 'Kari', blokkering: 'ukjent' };
    const send = () => behandleSvar(t, { type: 'runde', runde: 1, svar: [svar] });
    assert.throws(send, /ukjent blokkering/);
    svar.blokkering = 'Løsningsdesign';
    assert.match(send(), /Kari.*Løsningsdesign/);
    assert.match(t.historikk[0].svar[0].svar, /Kari.*Løsningsdesign/);
});

test('vis_runde krever anbefaling for beslutninger uten alternativer', () => {
    assert.throws(() => visRunde(lagTilstand(), { sporsmal: [{ id: 'Q1', tittel: 'Uten' }] }), /anbefaling/);
});

test('svaret blir en melding til agenten og havner i historikken', () => {
    const tilstand = medRunde();
    const melding = behandleSvar(tilstand, {
        type: 'runde',
        runde: 1,
        svar: [
            { id: 'Q1', modus: 'eget', kommentar: 'Fordi saksbehandlerne ber om det' },
            { id: 'Q2', modus: 'alternativer', valgte: ['kari', 'ola'], kommentar: 'Ola kommer senere' },
        ],
    });
    assert.match(melding, /^\[canvas grilling\]/);
    assert.match(melding, /\*\*Q1 – Hvorfor nå\*\*\nEget svar:\n> Fordi saksbehandlerne ber om det/);
    assert.match(melding, /Valgte: «Kari \(@kari\)» \(`kari`\), «Ola \(@ola\)» \(`ola`\)\./);
    assert.match(melding, /Kommentar:\n> Ola kommer senere/);
    assert.equal(tilstand.status, 'jobber');
    assert.deepEqual(tilstand.historikk[0].svar[1], {
        id: 'Q2',
        tittel: 'Deltakere',
        sporsmal: null,
        modus: 'alternativer',
        anbefaling: null,
        svar: 'Kari (@kari), Ola (@ola)',
        kommentar: 'Ola kommer senere',
    });
});

test('svar som mangler, er ufullstendige eller gjelder en gammel runde, blir avvist', () => {
    const tilstand = medRunde();
    const q2 = { id: 'Q2', modus: 'alternativer', valgte: ['kari'] };
    assert.throws(() => behandleSvar(tilstand, { type: 'runde', runde: 1, svar: [q2] }), /Q1 mangler svar/);
    assert.throws(
        () => behandleSvar(tilstand, { type: 'runde', runde: 1, svar: [{ id: 'Q1', modus: 'eget', kommentar: ' ' }, q2] }),
        /skriv svaret/,
    );
    assert.throws(
        () =>
            behandleSvar(tilstand, {
                type: 'runde',
                runde: 1,
                svar: [{ id: 'Q1', modus: 'usikker' }, { id: 'Q2', modus: 'alternativer', valgte: ['per'] }],
            }),
        /ukjent alternativ/,
    );
    assert.throws(
        () => behandleSvar(tilstand, { type: 'runde', runde: 7, svar: [{ id: 'Q1', modus: 'usikker' }, q2] }),
        /ikke lenger aktiv/,
    );
    assert.equal(tilstand.runde.nummer, 1);
});

test('enkeltvalg tillater bare ett alternativ', () => {
    const tilstand = lagTilstand();
    visRunde(tilstand, {
        sporsmal: [{ id: 'Q1', tittel: 'Veien videre', alternativer: [{ verdi: 'videre' }, { verdi: 'parkere' }] }],
    });
    assert.throws(
        () =>
            behandleSvar(tilstand, {
                type: 'runde',
                runde: 1,
                svar: [{ id: 'Q1', modus: 'alternativer', valgte: ['videre', 'parkere'] }],
            }),
        /bare ett/,
    );
});

test('en fri melding går til agenten uten å røre runden', () => {
    const tilstand = medRunde();
    const melding = behandleSvar(tilstand, { type: 'melding', tekst: 'Gå tilbake til Q2' });
    assert.equal(melding, '[canvas grilling]\n\nMelding fra brukeren:\n\n> Gå tilbake til Q2');
    assert.equal(tilstand.runde.nummer, 1);
    assert.throws(() => behandleSvar(tilstand, { type: 'melding', tekst: '' }), /tom/);
});

test('dokumenter med samme tittel blir erstattet', () => {
    const tilstand = lagTilstand();
    visDokument(tilstand, { tittel: 'Problemnotat', markdown: 'v1' });
    visDokument(tilstand, { tittel: 'Deltakere', markdown: 'Kari' });
    visDokument(tilstand, { tittel: 'Problemnotat', markdown: 'v2' });
    visDokument(tilstand, { tittel: 'Problemnotat', markdown: 'v2' });
    assert.equal(tilstand.dokumenter[0].forrige, 'v1');
    assert.equal(tilstand.dokumenter[1].forrige, undefined);
    assert.deepEqual(
        tilstand.dokumenter.map((d) => [d.tittel, d.markdown]),
        [
            ['Problemnotat', 'v2'],
            ['Deltakere', 'Kari'],
        ],
    );
});

test('aktive subagenter telles per oppdrag også mens hovedagenten venter', () => {
    const t = lagTilstand();
    const send = (type, toolCallId, agentDisplayName) =>
        registrerHendelse(t, { type, data: { toolCallId, agentDisplayName, agentName: 'Analyse' } });
    send('subagent.started', '1', 'Loven');
    send('subagent.started', '1', 'Loven');
    send('subagent.started', '2', 'Loven');
    send('subagent.started', '3');
    send('session.idle');
    assert.deepEqual(Object.values(t.subagenter), ['Loven', 'Loven', 'Analyse']);
    send('subagent.completed', '2');
    send('subagent.failed', '3');
    assert.deepEqual(Object.keys(t.subagenter), ['1']);
    send('subagent.completed', '1');
    assert.deepEqual(Object.values(t.subagenter), []);
});

test('hendelser i økten blir aktivitet, siste melding og status', () => {
    const tilstand = lagTilstand();
    registrerHendelse(tilstand, { type: 'assistant.intent', data: { intent: 'Leser issuet' } });
    registrerHendelse(tilstand, {
        type: 'tool.execution_start',
        data: { toolName: 'bash', toolCallId: '1', arguments: { description: 'Hent issuet', command: 'gh issue view 12' } },
    });
    registrerHendelse(tilstand, { type: 'tool.execution_start', data: { toolName: 'invoke_canvas_action', toolCallId: '2' } });
    registrerHendelse(tilstand, { type: 'tool.execution_start', agentId: 'a1', data: { toolName: 'grep', toolCallId: '3' } });
    registrerHendelse(tilstand, { type: 'assistant.message', agentId: 'a1', data: { content: 'fra underagent' } });
    registrerHendelse(tilstand, { type: 'assistant.message', data: { content: 'Her er utkastet.' } });
    assert.deepEqual(
        tilstand.aktivitet.map((a) => a.tekst),
        ['bash: Hent issuet', 'Leser issuet'],
    );
    assert.equal(tilstand.sisteMelding.tekst, 'Her er utkastet.');
    assert.equal(tilstand.status, 'jobber');
    registrerHendelse(tilstand, { type: 'session.idle', data: {} });
    assert.equal(tilstand.status, 'venter');
});

test('oppdater setter fase, deltakere og ferdig', () => {
    const tilstand = medRunde();
    oppdater(tilstand, { fase: 'Forarbeid', deltakere: ['Kari (@kari)', ' '], status: 'ferdig', melding: 'Publisert' });
    assert.equal(tilstand.kontekst.fase, 'Forarbeid');
    assert.deepEqual(tilstand.kontekst.deltakere, ['Kari (@kari)']);
    assert.equal(tilstand.runde, null);
    assert.equal(tilstand.melding, 'Publisert');
    assert.throws(() => oppdater(tilstand, { status: 'pause' }), /status/);
});

test('økten viser kontekstvinduet til hovedagenten og summerer AI-kreditter', () => {
    const tilstand = lagTilstand();
    settMetrikker(tilstand, { totalNanoAiu: 2e9, currentModel: 'claude-opus-5.5' });
    registrerHendelse(tilstand, { type: 'session.usage_info', data: { currentTokens: 50000, tokenLimit: 200000 } });
    registrerHendelse(tilstand, { type: 'session.usage_info', agentId: 'a1', data: { currentTokens: 9, tokenLimit: 10 } });
    registrerHendelse(tilstand, { type: 'assistant.usage', data: { model: 'claude-opus-5.5', copilotUsage: { totalNanoAiu: 5e8 } } });
    registrerHendelse(tilstand, { type: 'assistant.usage', agentId: 'a1', data: { model: 'haiku', copilotUsage: { totalNanoAiu: 1e8 } } });
    assert.deepEqual(tilstand.okt, { modell: 'claude-opus-5.5', kontekst: { brukt: 50000, grense: 200000 }, nanoAiu: 2.6e9 });
    settMetrikker(tilstand, { totalNanoAiu: 3e9 });
    assert.equal(tilstand.okt.nanoAiu, 3e9);
});

test('en melding fra brukeren venter på svar til agenten blir ledig', () => {
    const tilstand = lagTilstand();
    behandleSvar(tilstand, { type: 'melding', tekst: 'Vi tar pause her' });
    assert.equal(tilstand.brukermelding.tekst, 'Vi tar pause her');
    assert.equal(tilstand.brukermelding.venter, true);
    registrerHendelse(tilstand, { type: 'session.idle', data: {} });
    assert.equal(tilstand.brukermelding.venter, false);
});

test('en ny runde avslutter ventingen på svar', () => {
    const tilstand = lagTilstand();
    behandleSvar(tilstand, { type: 'melding', tekst: 'Gå tilbake til Q2' });
    visRunde(tilstand, { sporsmal: [{ id: 'Q2', tittel: 'På nytt', anbefaling: 'Ja' }] });
    assert.equal(tilstand.brukermelding.venter, false);
});

test('historikken viser anbefalingen brukeren godtok', () => {
    const tilstand = medRunde();
    behandleSvar(tilstand, {
        type: 'runde',
        runde: 1,
        svar: [
            { id: 'Q1', modus: 'anbefaling' },
            { id: 'Q2', modus: 'alternativer', valgte: ['kari'] },
        ],
    });
    assert.equal(tilstand.historikk[0].svar[0].modus, 'anbefaling');
    assert.equal(tilstand.historikk[0].svar[0].anbefaling, 'Fordi Infotrygd skal av');
});
