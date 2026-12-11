// Pforte vor Playwright MCP: prüft das Token und reicht alles an 127.0.0.1:8930 weiter.
// Ohne MCP_TOKEN nimmt es nur Anfragen an lokale Namen (oder ERLAUBTE_HOSTS) an.
import http from 'node:http';
import { timingSafeEqual } from 'node:crypto';

const ZIEL_PORT = 8930;
const PORT = Number(process.env.MCP_PORT || 8931);
const TOKEN = process.env.MCP_TOKEN || '';
const ERWARTET = Buffer.from(`Bearer ${TOKEN}`);
// Ohne Token nur Anfragen an lokale Namen annehmen (Schutz gegen DNS-Rebinding aus einer Webseite).
// Weitere Namen mit ERLAUBTE_HOSTS=name1,name2 (ohne Port).
const LOKAL = new Set(['127.0.0.1', 'localhost', '[::1]']);
for (const n of (process.env.ERLAUBTE_HOSTS || '').split(',')) if (n.trim()) LOKAL.add(n.trim().toLowerCase());

function hostErlaubt(req) {
  if (TOKEN) return true;
  const host = (req.headers.host || '').toLowerCase().replace(/:\d+$/, '');
  if (!LOKAL.has(host)) return false;
  const herkunft = req.headers.origin;
  if (!herkunft) return true;
  try {
    return LOKAL.has(new URL(herkunft).hostname.toLowerCase());
  } catch {
    return false;
  }
}

function erlaubt(req) {
  if (!TOKEN) return true;
  const kopf = Buffer.from(req.headers.authorization || '');
  return kopf.length === ERWARTET.length && timingSafeEqual(kopf, ERWARTET);
}

const server = http.createServer((req, res) => {
  if (req.url === '/gesund') {
    res.writeHead(200, { 'content-type': 'text/plain' });
    res.end('ok\n');
    return;
  }
  if (!hostErlaubt(req)) {
    res.writeHead(403, { 'content-type': 'text/plain' });
    res.end('Host nicht erlaubt (ohne MCP_TOKEN nur lokale Namen oder ERLAUBTE_HOSTS)\n');
    return;
  }
  if (!erlaubt(req)) {
    res.writeHead(401, { 'www-authenticate': 'Bearer', 'content-type': 'text/plain' });
    res.end('Token fehlt oder ist falsch\n');
    return;
  }
  const kopf = { ...req.headers, host: `127.0.0.1:${ZIEL_PORT}` };
  delete kopf.authorization;
  const weiter = http.request(
    { host: '127.0.0.1', port: ZIEL_PORT, method: req.method, path: req.url, headers: kopf },
    (antwort) => {
      res.writeHead(antwort.statusCode || 502, antwort.headers);
      antwort.pipe(res);
    },
  );
  weiter.on('error', () => {
    if (!res.headersSent) res.writeHead(502, { 'content-type': 'text/plain' });
    res.end('Playwright MCP antwortet nicht\n');
  });
  res.on('close', () => weiter.destroy());
  req.pipe(weiter);
});

server.requestTimeout = 0;
server.listen(PORT, '0.0.0.0', () => {
  console.log(`browsr: MCP unter :${PORT}/mcp, Token ${TOKEN ? 'an' : 'aus'}`);
});
