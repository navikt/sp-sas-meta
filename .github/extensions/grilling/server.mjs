import { randomBytes, timingSafeEqual } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';

const FORETRUKKET_PORT = 4793;
const MAKS_KROPP = 256 * 1024;

function likeTokens(a, b) {
    const x = Buffer.from(String(a ?? ''));
    const y = Buffer.from(String(b ?? ''));
    return x.length === y.length && timingSafeEqual(x, y);
}

function lesKropp(req) {
    return new Promise((resolve, reject) => {
        let lengde = 0;
        const biter = [];
        req.on('data', (bit) => {
            lengde += bit.length;
            if (lengde > MAKS_KROPP) {
                reject(new Error('For stor forespørsel'));
                req.destroy();
                return;
            }
            biter.push(bit);
        });
        req.on('end', () => resolve(Buffer.concat(biter).toString('utf8')));
        req.on('error', reject);
    });
}

function json(res, status, data) {
    res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
    res.end(JSON.stringify(data));
}

async function lytt(server, port) {
    return new Promise((resolve, reject) => {
        const feil = (e) => {
            server.off('listening', ok);
            reject(e);
        };
        const ok = () => {
            server.off('error', feil);
            resolve();
        };
        server.once('error', feil);
        server.once('listening', ok);
        server.listen(port, '127.0.0.1');
    });
}

/**
 * Lokal server for canvaset. Siden er åpen, men API-et krever tokenet fra lenken,
 * og Host-headeren må være loopback, så andre nettsider ikke kan sende svar til agenten.
 */
export async function startServer({ hentTilstand, taImotSvar }) {
    const token = randomBytes(18).toString('base64url');
    const side = new URL('./side.html', import.meta.url);
    let port = 0;

    const tillattHost = () => new Set([`127.0.0.1:${port}`, `localhost:${port}`]);

    const server = createServer(async (req, res) => {
        try {
            const url = new URL(req.url ?? '/', 'http://127.0.0.1');
            if (!tillattHost().has(req.headers.host ?? '')) {
                res.writeHead(403).end();
                return;
            }
            if (req.method === 'GET' && url.pathname === '/') {
                res.writeHead(200, {
                    'Content-Type': 'text/html; charset=utf-8',
                    'Cache-Control': 'no-store',
                    'Content-Security-Policy':
                        "default-src 'none'; script-src 'self' 'unsafe-inline'; style-src 'unsafe-inline' https://cdn.nav.no; font-src https://cdn.nav.no; connect-src 'self'; img-src 'self' data:",
                    'Referrer-Policy': 'no-referrer',
                });
                res.end(await readFile(side));
                return;
            }
            if (!url.pathname.startsWith('/api/')) {
                res.writeHead(404).end();
                return;
            }
            if (!likeTokens(req.headers['x-token'], token)) {
                json(res, 401, { feil: 'Mangler eller feil token' });
                return;
            }
            if (req.method === 'GET' && url.pathname === '/api/tilstand') {
                json(res, 200, hentTilstand());
                return;
            }
            if (req.method === 'POST' && url.pathname === '/api/svar') {
                if (!String(req.headers['content-type'] ?? '').startsWith('application/json')) {
                    json(res, 415, { feil: 'Bruk application/json' });
                    return;
                }
                const kropp = JSON.parse(await lesKropp(req));
                const resultat = await taImotSvar(kropp);
                json(res, 200, resultat ?? { ok: true });
                return;
            }
            res.writeHead(404).end();
        } catch (e) {
            json(res, 400, { feil: e instanceof Error ? e.message : String(e) });
        }
    });

    try {
        await lytt(server, FORETRUKKET_PORT);
    } catch {
        await lytt(server, 0);
    }
    port = server.address().port;

    return {
        url: `http://127.0.0.1:${port}/#t=${token}`,
        stopp: () => new Promise((resolve) => server.close(() => resolve())),
    };
}
