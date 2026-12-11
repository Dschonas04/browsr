# Änderungen

## 1.0.0

- Chromium mit Playwright MCP 0.0.87 (Playwright 1.66) auf Xvfb, noVNC zum Zuschauen
- Token-Prüfung vor dem MCP-Endpunkt (`MCP_TOKEN`), VNC-Passwort (`VNC_PASSWORT`)
- festes Profil im Volume `/daten`, eigene Stammzertifikate aus `zertifikate/`
- Images für amd64 und arm64 unter `ghcr.io/dschonas04/browsr`
