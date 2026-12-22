import { spawn } from 'node:child_process';

import { joinSession, createCanvas } from '@github/copilot-sdk/extension';

import { startServer } from './server.mjs';
import { behandleSvar } from './svar.mjs';
import {
    lagTilstand,
    settKontekst,
    visRunde,
    visDokument,
    oppdater,
    registrerHendelse,
    settMetrikker,
    STATUSER,
} from './tilstand.mjs';

const tilstand = lagTilstand();
let server = null;
let session = null;

// Hendelsene før utvidelsen startet er borte, så summen for hele økten hentes fra CLI-en.
async function hentMetrikker() {
    try {
        settMetrikker(tilstand, await session.rpc.usage.getMetrics());
    } catch {
        // Eksperimentelt API. Uten det viser canvaset bare forbruket den har sett selv.
    }
}

async function taImotSvar(svar) {
    await session.send({ prompt: behandleSvar(tilstand, svar) });
    return { ok: true };
}

function prøvÅÅpne(url) {
    const kommando = process.platform === 'darwin' ? 'open' : process.platform === 'win32' ? 'explorer' : 'xdg-open';
    try {
        const barn = spawn(kommando, [url], { stdio: 'ignore', detached: true });
        barn.on('error', () => {});
        barn.unref();
    } catch {
        // cplt og andre sandkasser kan blokkere dette. Lenken står uansett i loggen.
    }
}

function handling(name, description, inputSchema, utfør) {
    return {
        name,
        description,
        inputSchema,
        handler: async (ctx) => ({ ok: true, url: server?.url, ...utfør(ctx.input ?? {}) }),
    };
}

const markdown = { type: 'string', description: 'GitHub-flavored markdown' };

session = await joinSession({
    canvases: [
        createCanvas({
            id: 'grilling',
            displayName: 'Grilling',
            description:
                'Viser rundene i en grilling (/grill-vors, /grill-with-docs) som kort med anbefaling og store knapper, utkast som dokumenter, og hva agenten gjør, så brukeren slipper å svare i terminalen.',
            inputSchema: {
                type: 'object',
                properties: {
                    skill: { type: 'string', description: 'Skillen som kjører, for eksempel grill-vors' },
                    tittel: { type: 'string', description: 'Hva økten handler om' },
                    lenke: { type: 'string', description: 'Lenke til issuet økten starter fra' },
                },
            },
            actions: [
                handling(
                    'vis_runde',
                    'Viser en runde med spørsmål i grilling-formatet og venter på brukeren. Erstatter en runde som ikke er besvart. Svarene kommer tilbake som én melding som starter med [canvas grilling].',
                    {
                        type: 'object',
                        properties: {
                            overskrift: { type: 'string', description: 'Kort tema for runden, for eksempel «Juridiske rammer»' },
                            sporsmal: {
                                type: 'array',
                                minItems: 1,
                                items: {
                                    type: 'object',
                                    properties: {
                                        id: { type: 'string', description: 'Q1, Q2 …' },
                                        tittel: { type: 'string' },
                                        tekst: { ...markdown, description: 'Spørsmålet med bakgrunn og valg' },
                                        utforskende: { type: 'boolean', description: 'Åpent spørsmål uten anbefaling eller forhåndsvalg' },
                                        anbefaling: { ...markdown, description: 'Anbefalt svar for beslutninger uten alternativer.' },
                                        alternativer: {
                                            type: 'array',
                                            description: 'Faste valg brukeren velger mellom, for eksempel deltakere',
                                            items: {
                                                type: 'object',
                                                properties: {
                                                    verdi: { type: 'string' },
                                                    tittel: { type: 'string' },
                                                    beskrivelse: { type: 'string' },
                                                    anbefalt: { type: 'boolean', description: 'Forhåndsvalgt' },
                                                },
                                                required: ['verdi'],
                                            },
                                        },
                                        flervalg: { type: 'boolean', description: 'Brukeren kan velge flere alternativer' },
                                    },
                                    required: ['id', 'tittel'],
                                },
                            },
                        },
                        required: ['sporsmal'],
                    },
                    (input) => visRunde(tilstand, input),
                ),
                handling(
                    'vis_dokument',
                    'Viser et dokument i sidepanelet, for eksempel utkastet til problemnotatet eller et sammendrag. Samme tittel erstatter dokumentet.',
                    {
                        type: 'object',
                        properties: { tittel: { type: 'string' }, markdown },
                        required: ['tittel', 'markdown'],
                    },
                    (input) => visDokument(tilstand, input),
                ),
                handling(
                    'oppdater',
                    'Oppdaterer fasen i økten, deltakerne eller statusen. Bruk status ferdig med en melding når økten er over.',
                    {
                        type: 'object',
                        properties: {
                            fase: { type: 'string', description: 'Steget i skillen, for eksempel «Forarbeid»' },
                            deltakere: { type: 'array', items: { type: 'string' }, description: 'Navn (@github)' },
                            status: { type: 'string', enum: STATUSER },
                            melding: { ...markdown, description: 'Vises øverst i canvaset' },
                        },
                    },
                    (input) => oppdater(tilstand, input),
                ),
            ],
            open: async (ctx) => {
                settKontekst(tilstand, ctx.input);
                void hentMetrikker();
                if (!server) server = await startServer({ hentTilstand: () => tilstand, taImotSvar });
                if (!ctx.host?.capabilities?.canvases) {
                    prøvÅÅpne(server.url);
                    await session.log(`Grilling: ${server.url}`);
                }
                return { title: 'Grilling', url: server.url };
            },
        }),
    ],
});

session.on((hendelse) => {
    registrerHendelse(tilstand, hendelse);
    if (hendelse.type === 'session.idle') void hentMetrikker();
});
