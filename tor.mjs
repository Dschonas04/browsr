// Tor vor Playwright MCP: prüft das Token und reicht alles an 127.0.0.1:8930 weiter.
// Ohne MCP_TOKEN lässt es jede Anfrage durch.
import http from 'node:http';
import { timingSafeEqual } from 'node:crypto';

const ZIEL_PORT = 8930;
const PORT = Number(process.env.MCP_PORT || 8931);
const TOKEN = process.env.MCP_TOKEN || '';
const ERWARTET = Buffer.from(`Bearer ${TOKEN}`);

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
