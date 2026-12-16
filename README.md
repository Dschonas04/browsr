# Browsr

English · [Deutsch](README.de.md)

[![Release](https://img.shields.io/github/v/release/Dschonas04/browsr?style=flat-square)](https://github.com/Dschonas04/browsr/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue?style=flat-square)](LICENSE)
[![Image](https://img.shields.io/badge/ghcr.io-dschonas04%2Fbrowsr-2496ED?style=flat-square&logo=docker&logoColor=white)](https://github.com/Dschonas04/browsr/pkgs/container/browsr)

A browser for your AI agent: Chromium in a container, driven through
[Playwright MCP](https://github.com/microsoft/playwright-mcp). An agent (Claude Code, OpenCode
or any other MCP client) opens pages, clicks, fills in forms and takes screenshots. The browser
runs visibly on a virtual screen, and you can watch it live in your own browser via noVNC.

| Port | Content |
|---|---|
| 8931 | MCP endpoint `/mcp` (Streamable HTTP, `/sse` for older clients), `/gesund` for health checks |
| 6080 | noVNC, page `/vnc.html` |

The profile lives in the volume `/daten/profil`, so logins and cookies survive restarts.
Screenshots and PDFs end up in `/daten/ausgabe`.

## Start

```sh
git clone https://github.com/Dschonas04/browsr.git
cd browsr
cp beispiel.env .env     # set token and VNC password
docker compose up -d
```

By default both ports listen on `127.0.0.1` only. For access from the network set
`MCP_BINDUNG` and `VNC_BINDUNG`, e.g. `0.0.0.0:8931`, and set `MCP_TOKEN` and `VNC_PASSWORT`
first.

The prebuilt image for amd64 and arm64 is `ghcr.io/dschonas04/browsr`.

## Settings

| Variable | Default | Effect |
|---|---|---|
| `MCP_TOKEN` | empty | If set, every MCP request needs `Authorization: Bearer <token>` |
| `VNC_PASSWORT` | random | VNC password for noVNC, only the first 8 characters count; if empty the container creates one and writes it to the log |
| `ERLAUBTE_HOSTS` | empty | Without `MCP_TOKEN` the MCP endpoint only accepts requests for `localhost`, `127.0.0.1` and `[::1]`; more host names here, comma separated |
| `TOR` | `nein` | `ja` starts Tor in the container, Chromium then goes out via SOCKS5 |
| `TOR_UMGEHEN` | local network | Targets reached directly with `TOR=ja`, comma separated |
| `TOR_DIREKT_NETZE` | `10.0.0.0/8 172.16.0.0/12 192.168.0.0/16` | Networks reachable directly past the lockdown with `TOR=ja`, space separated |
| `TOR_EXTRA` | empty | Extra torrc lines, e.g. `ExitNodes {de}` |
| `BREITE`, `HOEHE` | 1600, 1000 | Size of screen and browser window |
| `MCP_ARGS` | empty | Extra flags for `playwright-mcp`, e.g. `--ignore-https-errors` |
| `MCP_BINDUNG`, `VNC_BINDUNG` | `127.0.0.1:8931`, `127.0.0.1:6080` | Address and port on the host (Compose only) |

## Own certificates

Every `*.crt` or `*.pem` file in the folder `zertifikate/` is added to Chromium as a trusted
root CA on start. Pages with certificates from your own CA then open without a warning.

## Tor

With `TOR=ja` the container starts Tor and waits up to 180 seconds for the circuit.
Chromium then uses `socks5://127.0.0.1:9050`, and name resolution also goes through the Tor
exit. Only the targets in `TOR_UMGEHEN` go direct; by default these are names without a dot,
`localhost`, `*.fritz.box`, `*.local` and the private networks 10.0.0.0/8, 172.16.0.0/12 and
192.168.0.0/16. Tor state lives in its own volume `/var/lib/tor`, so the entry guards stay the
same across restarts.

With `TOR=ja` the container also sets up a network lockdown on start (iptables in its own
network namespace): only the Tor process (user `debian-tor`) may reach the internet, every
other process only reaches loopback and the networks in `TOR_DIREKT_NETZE`. Anything trying to
bypass the proxy, such as WebRTC over UDP, is rejected. This needs `cap_add: [NET_ADMIN]`
(already in `docker-compose.yml`); without that capability the container refuses to start with
`TOR=ja`. The same applies if the container has IPv6 and `ip6tables` does not work.
In addition, `ohne-webrtc.js` removes WebRTC from every page. Video calls and cameras do not
work then.

The container starts as root, sets up the lockdown and Tor, and starts everything else with
`setpriv` as user `node` without capabilities.

To check, open `https://check.torproject.org/api/ip` in the browser (`"IsTor":true`).
Many sites block Tor exits or show captchas there, and pages load more slowly.

## Client setup

Claude Code:

```sh
claude mcp add --transport http browsr http://127.0.0.1:8931/mcp \
  --header "Authorization: Bearer <token>"
```

Other clients get the same address as an MCP server of type `http`.

## How it works

With `TOR=ja`, `wurzel.sh` sets up the lockdown and starts Tor. Then `start.sh` starts Xvfb,
x11vnc, websockify with noVNC, Playwright MCP on `127.0.0.1:8930` and `pforte.mjs`. The gate
(`pforte.mjs`) takes port 8931, checks the token and passes the request on to Playwright MCP.
If any of these processes ends, the container exits and `restart: unless-stopped` starts it
again.

Chromium runs as user `node` with `--no-sandbox`, because the Chromium sandbox does not start
in a container without extra privileges. The container itself is the boundary. If you let the
agent open untrusted pages, do not leave accounts in its profile that it should not use.

## License

MIT, see [LICENSE](LICENSE).
