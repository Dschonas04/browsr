#!/bin/bash
# Startet Bildschirm, VNC, noVNC, wahlweise Tor, Playwright MCP und die Pforte davor.
# Endet ein Teil, endet der Container, und Docker startet ihn neu.
set -euo pipefail

BREITE="${BREITE:-1600}"
HOEHE="${HOEHE:-1000}"
DATEN="${DATEN:-/daten}"
export DISPLAY=:99

mkdir -p "$DATEN/profil" "$DATEN/ausgabe"

# Eigene Stammzertifikate (*.crt in /zertifikate) in die NSS-Datenbank von Chromium
NSS="$HOME/.pki/nssdb"
mkdir -p "$NSS"
[ -f "$NSS/cert9.db" ] || certutil -d "sql:$NSS" -N --empty-password
shopt -s nullglob
for z in /zertifikate/*.crt /zertifikate/*.pem; do
  name="$(basename "${z%.*}")"
  certutil -d "sql:$NSS" -D -n "$name" >/dev/null 2>&1 || true
  certutil -d "sql:$NSS" -A -t "C,," -n "$name" -i "$z"
  echo "Zertifikat eingetragen: $name"
done
shopt -u nullglob

# Reste eines harten Abbruchs entfernen, sonst startet Xvfb nicht
rm -f /tmp/.X99-lock /tmp/.X11-unix/X99
rm -f "$DATEN/profil/SingletonLock" "$DATEN/profil/SingletonSocket" "$DATEN/profil/SingletonCookie"

Xvfb :99 -screen 0 "${BREITE}x${HOEHE}x24" -nolisten tcp &
for _ in $(seq 1 50); do [ -e /tmp/.X11-unix/X99 ] && break; sleep 0.1; done

# VNC immer mit Passwort: ohne VNC_PASSWORT ein zufälliges erzeugen und ins Log schreiben,
# sonst könnte jede geöffnete Webseite per WebSocket auf localhost:6080 zugreifen
if [ -z "${VNC_PASSWORT:-}" ]; then
  VNC_PASSWORT="$(head -c 24 /dev/urandom | base64 | tr -dc A-Za-z0-9 | cut -c1-8)"
  echo "VNC_PASSWORT nicht gesetzt, zufälliges Passwort für diesen Start: $VNC_PASSWORT"
fi
x11vnc -storepasswd "$VNC_PASSWORT" "$HOME/.vnc-passwort" >/dev/null
vnc_args=(-display :99 -localhost -forever -shared -rfbport 5900 -quiet -rfbauth "$HOME/.vnc-passwort")
x11vnc "${vnc_args[@]}" &

websockify --web /usr/share/novnc 6080 127.0.0.1:5900 >/dev/null 2>&1 &

# Tor als Proxy (TOR=ja): Chromium geht über SOCKS5 ins Netz, die Namensauflösung macht
# der Tor-Ausgang. Ziele aus TOR_UMGEHEN (lokales Netz, Namen ohne Punkt) gehen direkt.
proxy_args=()
if [ "${TOR:-nein}" = "ja" ]; then
  mkdir -p "$DATEN/tor"
  chmod 700 "$DATEN/tor"
  cat > "$HOME/torrc" <<TORRC
SocksPort 127.0.0.1:9050
DataDirectory $DATEN/tor
Log notice file $HOME/tor.log
AvoidDiskWrites 1
${TOR_EXTRA:-}
TORRC
  : > "$HOME/tor.log"
  tor -f "$HOME/torrc" --quiet &
  echo "Tor startet ..."
  for _ in $(seq 1 180); do
    grep -q "Bootstrapped 100%" "$HOME/tor.log" && break
    sleep 1
  done
  if grep -q "Bootstrapped 100%" "$HOME/tor.log"; then
    echo "Tor verbunden"
  else
    echo "Tor nach 180 s nicht verbunden, letzter Stand:" >&2
    tail -3 "$HOME/tor.log" >&2
    exit 1
  fi
  umgehen="${TOR_UMGEHEN:-<local>,localhost,127.0.0.1,10.0.0.0/8,172.16.0.0/12,192.168.0.0/16,*.fritz.box,*.local}"
  # WebRTC schickt UDP am Proxy vorbei, STUN verrät so die echte Adresse. Startschalter und
  # Richtlinie wirken in Chrome for Testing nicht, darum entfernt ein Init-Skript WebRTC aus jeder Seite.
  proxy_args=(--proxy-server socks5://127.0.0.1:9050 --proxy-bypass "$umgehen" --init-script /app/ohne-webrtc.js)
fi

/app/node_modules/.bin/playwright-mcp \
  --host 127.0.0.1 --port 8930 \
  --browser chromium --no-sandbox \
  --shared-browser-context \
  --user-data-dir "$DATEN/profil" \
  --output-dir "$DATEN/ausgabe" \
  --viewport-size "${BREITE},${HOEHE}" \
  "${proxy_args[@]}" \
  ${MCP_ARGS:-} &

node /app/pforte.mjs &

wait -n
echo "Ein Teil ist beendet, Container wird gestoppt" >&2
exit 1
