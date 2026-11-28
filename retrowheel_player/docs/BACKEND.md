# Server-side pieces that are designed but not deployed

Local playback, the built-in (offline) Music Brain, pairing, the Personal
Music Hub, downloads and handoff all work without anything here. **The
options below are not included in the app.** This file records what it
would take to add them later and what they would cost to run. RetroWheel
does not use any external AI service and has no plans to.

## 1. Remote access relay

Not built. "Use an existing private network" (Tailscale/WireGuard) is the
supported path. An app-run relay would need: TURN-style relaying with
end-to-end encryption between paired device keys, NAT traversal, hosting
and bandwidth costs, uptime monitoring. No custom VPN is planned.

## 2. Cloud library

Not built. User-controlled storage (WebDAV/S3-compatible) or an app-managed
bucket would need upload consent per file, storage/bandwidth cost
disclosure, and, if end-to-end encryption is claimed, client-side keys
with recovery, which also rules out server-side transcoding.

## Operating costs (honest summary)

The released app needs no server: there is nothing to pay for per user.
Costs only appear if a hosted service is added later: a relay (bandwidth is
the dominant cost and grows with every streamed hour) or cloud storage (per
GB stored plus egress). Neither can be promised as "free and unlimited".
Fixed costs today: Google Play one-time developer fee, Apple Developer
Program annual fee, and a domain/web page for the privacy policy and support.
