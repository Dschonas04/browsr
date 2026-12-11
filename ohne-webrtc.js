// Mit TOR=ja geladen: WebRTC würde per UDP (STUN) an Tor vorbei die echte Adresse verraten.
for (const name of ['RTCPeerConnection', 'webkitRTCPeerConnection', 'RTCDataChannel', 'RTCIceCandidate', 'RTCSessionDescription']) {
  try {
    Object.defineProperty(globalThis, name, { value: undefined, writable: false, configurable: false });
  } catch {}
}
try {
  if (navigator.mediaDevices) {
    Object.defineProperty(navigator, 'mediaDevices', { value: undefined, configurable: false });
  }
} catch {}
