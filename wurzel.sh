#!/bin/bash
# Läuft als root: startet bei TOR=ja Tor als Benutzer debian-tor und setzt die Netzwerksperre.
# Danach gibt es alle Rechte ab und startet start.sh als Benutzer node.
set -euo pipefail

DATEN="${DATEN:-/daten}"
mkdir -p /run/browsr
mkdir -p -m 1777 /tmp/.X11-unix
chown node:node "$DATEN"

if [ "${TOR:-nein}" = "ja" ]; then
  # Netzwerksperre: ins Internet darf nur Tor selbst. Chromium erreicht direkt nur
  # Loopback und die Netze aus TOR_DIREKT_NETZE; WebRTC oder anderes UDP kommt sonst
  # nirgends hin. Ohne NET_ADMIN startet der Container nicht.
  # Docker-DNS (127.0.0.11) bleibt erreichbar: Chromium löst über den SOCKS5-Proxy nur die
  # Namen aus TOR_UMGEHEN selbst auf (lokale Namen), alles andere löst der Tor-Ausgang auf.
  netze="${TOR_DIREKT_NETZE:-10.0.0.0/8 172.16.0.0/12 192.168.0.0/16}"
  if ! iptables -w -L OUTPUT >/dev/null 2>&1; then
    echo "TOR=ja braucht die Fähigkeit NET_ADMIN (cap_add: [NET_ADMIN]) für die Netzwerksperre" >&2
    exit 1
  fi
  # IPv6: Regeln setzen, wenn ip6tables geht. Geht es nicht, darf der Container außer
  # Loopback keine IPv6-Adresse haben, sonst Abbruch (lieber kein Start als ein Leck).
  if ip6tables -w -L OUTPUT >/dev/null 2>&1; then
    ip6() { ip6tables -w "$@"; }
  elif awk '$6 != "lo" { f = 1 } END { exit !f }' /proc/net/if_inet6 2>/dev/null; then
    echo "Container hat IPv6, aber ip6tables geht nicht: Start abgebrochen" >&2
    exit 1
  else
    ip6() { :; }
  fi
  for ipt in iptables ip6; do
    $ipt -w -F OUTPUT
    $ipt -w -A OUTPUT -o lo -j ACCEPT
    $ipt -w -A OUTPUT -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    $ipt -w -A OUTPUT -m owner --uid-owner debian-tor -j ACCEPT
  done
  for netz in $netze; do
    case "$netz" in
      *:*) ip6 -A OUTPUT -d "$netz" -j ACCEPT ;;
      *)   iptables -w -A OUTPUT -d "$netz" -j ACCEPT ;;
    esac
  done
  iptables -w -A OUTPUT -j REJECT
  ip6 -A OUTPUT -j REJECT
  echo "Netzwerksperre aktiv: Internet nur über Tor, direkt nur $netze"

  # Tor-Zustand außerhalb von /daten (dort schreibt node): eigenes Volume auf /var/lib/tor,
  # das nur root und debian-tor gehört; Symlinks dort werden nicht verfolgt
  TOR_DIR=/var/lib/tor
  if [ -L "$TOR_DIR" ]; then echo "$TOR_DIR ist ein Symlink: Start abgebrochen" >&2; exit 1; fi
  mkdir -p "$TOR_DIR"
  chown -h debian-tor:debian-tor "$TOR_DIR"
  chmod 700 "$TOR_DIR"
  cat > /run/browsr/torrc <<TORRC
User debian-tor
SocksPort 127.0.0.1:9050
DataDirectory $TOR_DIR
Log notice file /run/browsr/tor.log
AvoidDiskWrites 1
${TOR_EXTRA:-}
TORRC
  : > /run/browsr/tor.log
  chown debian-tor:debian-tor /run/browsr/tor.log
  chmod 644 /run/browsr/tor.log
  tor -f /run/browsr/torrc --quiet &
  export TOR_PID=$!
fi

exec setpriv --reuid=node --regid=node --init-groups --inh-caps=-all --bounding-set=-all \
  env HOME=/home/node /app/start.sh
