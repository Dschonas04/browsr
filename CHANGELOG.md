# Änderungen

## 1.2.2

- Abhängigkeiten aktualisiert

## 1.2.1

- IPv6 ohne funktionierendes `ip6tables` bricht den Start mit `TOR=ja` ab, statt ungesperrt zu laufen
- Tor-Zustand im eigenen Volume `/var/lib/tor` statt in `/daten/tor`, das der Benutzer `node` beschreiben kann

## 1.2.0

- Netzwerksperre mit `TOR=ja`: ins Internet darf nur Tor, alles andere erreicht nur Loopback und `TOR_DIREKT_NETZE`; braucht `cap_add: [NET_ADMIN]`
- Tor läuft als eigener Benutzer `debian-tor`, der Rest als `node` ohne Fähigkeiten

## 1.1.1

- mit `TOR=ja` ist WebRTC abgeschaltet; vorher verriet ein STUN-Aufruf per UDP die echte Adresse am Tor-Proxy vorbei

## 1.1.0

- Tor als Proxy: `TOR=ja` startet Tor im Container, Chromium geht über SOCKS5 ins Netz; lokale Ziele aus `TOR_UMGEHEN` gehen direkt
- `tor.mjs` heißt jetzt `pforte.mjs`, damit es nicht mit Tor verwechselt wird

## 1.0.1

- ohne `MCP_TOKEN` nimmt der MCP-Endpunkt nur Anfragen mit lokalem Host und Origin an (Schutz gegen DNS-Rebinding)
- VNC hat immer ein Passwort; ohne `VNC_PASSWORT` erzeugt der Container ein zufälliges

## 1.0.0

- Chromium mit Playwright MCP 0.0.87 (Playwright 1.66) auf Xvfb, noVNC zum Zuschauen
- Token-Prüfung vor dem MCP-Endpunkt (`MCP_TOKEN`), VNC-Passwort (`VNC_PASSWORT`)
- festes Profil im Volume `/daten`, eigene Stammzertifikate aus `zertifikate/`
- Images für amd64 und arm64 unter `ghcr.io/dschonas04/browsr`
