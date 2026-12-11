FROM node:24-bookworm-slim

ARG VERSION=dev
ENV DEBIAN_FRONTEND=noninteractive \
    PLAYWRIGHT_BROWSERS_PATH=/ms-playwright \
    BROWSR_VERSION=${VERSION}

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      xvfb x11vnc novnc websockify tini tor iptables libnss3-tools ca-certificates \
      fonts-noto-core fonts-noto-color-emoji fonts-dejavu-core \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev \
 && npx playwright install --with-deps chromium \
 && chmod -R a+rX /ms-playwright \
 && rm -rf /var/lib/apt/lists/* /root/.npm /root/.cache

COPY start.sh wurzel.sh pforte.mjs ohne-webrtc.js ./
RUN chmod 755 start.sh wurzel.sh \
 && mkdir -p /daten /zertifikate \
 && chown node:node /daten \
 && ln -sf /usr/share/novnc/vnc.html /usr/share/novnc/index.html

# Startet als root nur für Tor und die Netzwerksperre, wurzel.sh gibt danach alle Rechte ab
VOLUME ["/daten"]
EXPOSE 8931 6080

HEALTHCHECK --interval=30s --timeout=5s --start-period=20s \
  CMD node -e "fetch('http://127.0.0.1:8931/gesund').then(r=>process.exit(r.ok?0:1)).catch(()=>process.exit(1))"

ENTRYPOINT ["/usr/bin/tini", "--"]
CMD ["/app/wurzel.sh"]
