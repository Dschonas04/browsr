# Browsr

Chromium im Container, gesteuert über [Playwright MCP](https://github.com/microsoft/playwright-mcp).
Ein KI-Agent (Claude Code, OpenCode oder ein anderer MCP-Client) öffnet damit Seiten, klickt,
füllt Formulare aus und macht Screenshots. Der Browser läuft sichtbar auf einem virtuellen
Bildschirm; über noVNC sieht man im eigenen Browser live zu.

| Port | Inhalt |
|---|---|
| 8931 | MCP-Endpunkt `/mcp` (Streamable HTTP, `/sse` für ältere Clients), `/gesund` für Prüfungen |
| 6080 | noVNC, Seite `/vnc.html` |

Das Profil liegt im Volume `/daten/profil`. Anmeldungen und Cookies bleiben deshalb über
Neustarts erhalten. Screenshots und PDFs landen in `/daten/ausgabe`.

## Start

```sh
git clone https://github.com/Dschonas04/browsr.git
cd browsr
cp beispiel.env .env     # Token und VNC-Passwort eintragen
docker compose up -d
```

Ohne weitere Einstellungen lauschen beide Ports nur auf `127.0.0.1`. Für Zugriff aus dem
Netz `MCP_BINDUNG` und `VNC_BINDUNG` setzen, zum Beispiel `0.0.0.0:8931`, und vorher
`MCP_TOKEN` und `VNC_PASSWORT` vergeben.

Das fertige Image für amd64 und arm64 liegt unter `ghcr.io/dschonas04/browsr`.

## Einstellungen

| Variable | Standard | Wirkung |
|---|---|---|
| `MCP_TOKEN` | leer | Wenn gesetzt, braucht jede MCP-Anfrage `Authorization: Bearer <Token>` |
| `VNC_PASSWORT` | zufällig | VNC-Passwort für noVNC, höchstens 8 Zeichen zählen; leer erzeugt der Container eins und schreibt es ins Log |
| `ERLAUBTE_HOSTS` | leer | ohne `MCP_TOKEN` nimmt der MCP-Endpunkt nur Anfragen an `localhost`, `127.0.0.1` und `[::1]` an; weitere Namen hier, durch Komma getrennt |
| `BREITE`, `HOEHE` | 1600, 1000 | Größe von Bildschirm und Browserfenster |
| `MCP_ARGS` | leer | weitere Schalter für `playwright-mcp`, etwa `--ignore-https-errors` |
| `MCP_BINDUNG`, `VNC_BINDUNG` | `127.0.0.1:8931`, `127.0.0.1:6080` | Adresse und Port auf dem Host (nur Compose) |

## Eigene Zertifikate

Jede `*.crt`- oder `*.pem`-Datei im Ordner `zertifikate/` trägt der Container beim Start als
vertrauenswürdige Stammzertifizierungsstelle in Chromium ein. So öffnen sich Seiten mit
Zertifikaten einer eigenen CA ohne Warnung.

## Client einrichten

Claude Code:

```sh
claude mcp add --transport http browsr http://127.0.0.1:8931/mcp \
  --header "Authorization: Bearer <Token>"
```

Andere Clients bekommen dieselbe Adresse als MCP-Server vom Typ `http`.

## Aufbau

`start.sh` startet Xvfb, x11vnc, websockify mit noVNC, Playwright MCP auf `127.0.0.1:8930`
und `tor.mjs`. Das Tor nimmt Port 8931 an, prüft das Token und reicht die Anfrage an
Playwright MCP weiter. Endet einer der Prozesse, beendet sich der Container, und
`restart: unless-stopped` startet ihn neu.

Chromium läuft als Benutzer `node` mit `--no-sandbox`, weil die Chromium-Sandbox im
Container ohne zusätzliche Rechte nicht startet. Der Container selbst ist die Grenze.
Wer dem Agenten fremde Seiten öffnen lässt, sollte ihm keine Konten im Profil geben, die er
nicht nutzen soll.

## Lizenz

MIT, siehe [LICENSE](LICENSE).
