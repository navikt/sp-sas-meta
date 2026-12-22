import { endret, MODUSER } from './tilstand.mjs';

const PREFIKS = '[canvas grilling]';
const BLOKKERING = ['Problemforståelse', 'Løsningsdesign', 'Kan avklares underveis'];

function tekst(verdi) {
    return typeof verdi === 'string' ? verdi.trim() : '';
}

function sitat(verdi) {
    return verdi
        .split('\n')
        .map((linje) => `> ${linje}`)
        .join('\n');
}

function feilISvar(sporsmal, svar) {
    if (!svar) return `${sporsmal.id} mangler svar`;
    if (!MODUSER.includes(svar.modus)) return `${sporsmal.id} har ukjent modus`;
    if (svar.modus === 'anbefaling' && !sporsmal.anbefaling) return `${sporsmal.id} har ingen anbefaling`;
    if (svar.modus === 'alternativer') {
        const gyldige = new Set(sporsmal.alternativer.map((a) => a.verdi));
        const valgte = Array.isArray(svar.valgte) ? svar.valgte : [];
        if (!valgte.length) return `${sporsmal.id}: velg minst ett alternativ`;
        if (!valgte.every((v) => gyldige.has(v))) return `${sporsmal.id} har et ukjent alternativ`;
        if (!sporsmal.flervalg && valgte.length > 1) return `${sporsmal.id}: velg bare ett alternativ`;
    }
    if (svar.modus === 'eget' && !tekst(svar.kommentar)) return `${sporsmal.id}: skriv svaret ditt`;
    if (svar.modus === 'usikker' && svar.blokkering && !BLOKKERING.includes(svar.blokkering))
        return `${sporsmal.id}: ukjent blokkering`;
    return null;
}

function finnFeil(tilstand, svar) {
    if (!svar || typeof svar !== 'object') return 'Svaret mangler';
    if (svar.type === 'melding') return tekst(svar.tekst) ? null : 'Meldingen er tom';
    if (svar.type !== 'runde') return 'Ukjent type';
    const runde = tilstand.runde;
    if (!runde || svar.runde !== runde.nummer) return 'Runden er ikke lenger aktiv';
    const perId = new Map((Array.isArray(svar.svar) ? svar.svar : []).map((s) => [s?.id, s]));
    for (const s of runde.sporsmal) {
        const feil = feilISvar(s, perId.get(s.id));
        if (feil) return feil;
    }
    return null;
}

function beskrivSvar(sporsmal, svar) {
    const kommentar = tekst(svar.kommentar);
    switch (svar.modus) {
        case 'anbefaling':
            return { kort: 'Godtatt anbefalingen', linjer: ['Godtar anbefalingen.'], kommentar };
        case 'alternativer': {
            const valgte = sporsmal.alternativer.filter((a) => svar.valgte.includes(a.verdi));
            const liste = valgte.map((a) => `«${a.tittel}» (\`${a.verdi}\`)`).join(', ');
            return { kort: valgte.map((a) => a.tittel).join(', '), linjer: [`Valgte: ${liste}.`], kommentar };
        }
        case 'eget':
            return { kort: kommentar, linjer: ['Eget svar:', sitat(kommentar)], kommentar: '' };
        case 'usikker': {
            const eier = tekst(svar.eier);
            const blokkering = svar.blokkering;
            const kort = `Vet ikke ennå. Eier: ${eier || 'ikke avklart'}. Blokkering: ${blokkering || 'ikke avklart'}.`;
            return {
                kort,
                linjer: [sitat(kort), 'Registrer et åpent spørsmål. Spør bare om det som mangler.'],
                kommentar,
            };
        }
    }
}

export function erGyldigSvar(tilstand, svar) {
    const feil = finnFeil(tilstand, svar);
    if (feil) throw new Error(feil);
    return true;
}

/** Oppdaterer tilstanden med svaret og returnerer meldingen til agenten. */
export function behandleSvar(tilstand, svar) {
    erGyldigSvar(tilstand, svar);
    tilstand.status = 'jobber';
    tilstand.melding = null;

    if (svar.type === 'melding') {
        tilstand.brukermelding = { tekst: tekst(svar.tekst), tid: new Date().toISOString(), venter: true };
        endret(tilstand);
        return [PREFIKS, '', 'Melding fra brukeren:', '', sitat(tekst(svar.tekst))].join('\n');
    }

    const runde = tilstand.runde;
    const perId = new Map(svar.svar.map((s) => [s.id, s]));
    const besvart = runde.sporsmal.map((s) => ({ sporsmal: s, ...beskrivSvar(s, perId.get(s.id)) }));

    tilstand.historikk.unshift({
        nummer: runde.nummer,
        overskrift: runde.overskrift,
        svar: besvart.map((b) => ({
            id: b.sporsmal.id,
            tittel: b.sporsmal.tittel,
            sporsmal: b.sporsmal.tekst,
            modus: perId.get(b.sporsmal.id).modus,
            anbefaling: perId.get(b.sporsmal.id).modus === 'anbefaling' ? b.sporsmal.anbefaling : null,
            svar: b.kort,
            kommentar: b.kommentar || null,
        })),
    });
    tilstand.runde = null;
    endret(tilstand);

    return [
        PREFIKS,
        '',
        `Svar på runde ${runde.nummer}:`,
        '',
        ...besvart.flatMap((b) => [
            `**${b.sporsmal.id} – ${b.sporsmal.tittel}**`,
            ...b.linjer,
            ...(b.kommentar ? ['Kommentar:', sitat(b.kommentar)] : []),
            '',
        ]),
        'Fortsett etter skillen, og still nye spørsmål med vis_runde.',
    ].join('\n');
}
