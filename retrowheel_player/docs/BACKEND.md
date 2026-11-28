# Server-side pieces that are designed but not deployed

Local playback, the built-in Music Brain, bring-your-own-key AI, local
models, pairing, the Personal Music Hub, downloads and handoff all work
without anything here. **The options below are not included in the app**
(they were removed from Settings because they cannot work yet). This file
records what it would take to add them later.

## 1. Connect ChatGPT (Sign in with ChatGPT)

Status in app: *unavailable*. What is needed:

1. Confirm current eligibility in the official docs (developers.openai.com/siwc).
   The build environment could not reach them; third-party reports say
   open-source/local apps may self-register while hosted apps join a
   partner waitlist. Treat the official page as the source of truth.
2. Obtain an OpenAI OAuth client id and register exact redirect URIs.
3. Implement OAuth 2.0 authorization code + PKCE (S256) + OpenID Connect in
   the **system browser** (loopback redirect on desktop, app-claimed HTTPS
   link or the platform's auth session on mobile). Validate `state`,
   `nonce`, issuer, audience, expiry and the ID-token signature.
4. Identity and plan usage are separate grants. Only request plan-backed
   inference when the client is approved for it; otherwise sign-in proves
   identity only and cannot pay for AI requests.
5. Store tokens in secure storage, refresh before expiry, offer
   disconnect (revocation) and never ask for a ChatGPT password.

Build-time configuration: `--dart-define=SIWC_CLIENT_ID=...` (not a secret).

## 2. Connect Claude Platform (linked billing, beta)

Status in app: *needs the app backend*. Per the official Claude Platform
OAuth docs:

- Only organizations that pay Anthropic directly for API usage can link;
  Claude Pro/Max subscriptions cannot. Approval needs an Admin or Billing
  member of that organization, on auth.claude.com.
- There is no client secret. Every request to `auth.claude.com` carries a
  client assertion signed by the operator's identity provider (Workload
  Identity Federation), so the exchange **must run on a server**.
- Flow: backend POSTs to `/v1/oauth/par` (PKCE S256, `state`,
  `connection_type=organization_shared`, `connection_auth_target=platform`,
  scopes `billing:attribution offline_access`), sends the browser to
  `/oauth/authorize`, exchanges the code at `/v1/oauth/token`, refreshes
  with single-use refresh tokens, revokes at `/v1/oauth/revoke`.
- API calls from the backend use the connection's access token, the
  `anthropic-user-profile-id` header and `billing_policy` with
  `bill_to: "user_profile"` plus the beta header listed in the docs.

Proposed backend: a small service holding the IdP key, storing per-user
connection tokens encrypted at rest, exposing `POST /ai/turn` to the app
with per-user quotas. The app never sees the Claude tokens.

## 3. App-managed AI

Status in app: *off*. Needs: a backend with provider credentials, per-user
daily request and monthly token quotas, global spend caps, rate limiting,
abuse handling, and billing. The client already enforces local limits and
treats any outage as "AI unavailable" without touching playback.

## 4. Remote access relay

Not built. "Use an existing private network" (Tailscale/WireGuard) is the
supported path. An app-run relay would need: TURN-style relaying with
end-to-end encryption between paired device keys, NAT traversal, hosting
and bandwidth costs, uptime monitoring. No custom VPN is planned.

## 5. Cloud library

Not built. User-controlled storage (WebDAV/S3-compatible) or an app-managed
bucket would need upload consent per file, storage/bandwidth cost
disclosure, and, if end-to-end encryption is claimed, client-side keys
with recovery, which also rules out server-side transcoding.
