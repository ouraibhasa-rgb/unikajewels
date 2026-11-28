# Security and compatibility evidence checklist

Status: ✅ implemented and tested here · ⚠️ implemented, limited evidence · ❌ not done.

| Area | Status | Evidence |
|---|---|---|
| Data collected/transmitted | ✅ | PRIVACY.md; no analytics/ad SDKs in pubspec; network only for opt-in features |
| Local vs synced history | ✅ | sync off by default (`devices.syncHistory`); tests in devices_test |
| Pairing authentication | ✅ | single-use 5-minute codes, 5 attempts, key proof, optional approval (hub_test) |
| Request signing and replay protection | ✅ | Ed25519 per device, nonce + time window (hub_test) |
| Revocation | ✅ | immediate for API and streams (devices_test) |
| Rate limiting | ✅ | per device, per command, per pairing address (link_play_test) |
| Transport encryption | ⚠️ | LAN hub traffic is not encrypted; recommend private network; documented |
| Credential storage | ⚠️ | flutter_secure_storage (Keychain/Keystore/libsecret/DPAPI); not reviewed on devices |
| Permissions | ✅ | AndroidManifest: media read, foreground playback, internet, multicast; iOS background audio only |
| Imported-skin validation | ✅ | look_test: traversal, executables, zip bombs, bitmap checks |
| Imported-preset validation | ✅ | presets_test: format/version/range/size |
| Dependency risks/licences | ⚠️ | docs/DEPENDENCIES.md; Windows FFmpeg licence unverified |
| Update practice | ❌ | define: monthly `flutter pub outdated` review + security advisories; not yet scheduled |
| Vulnerability reporting | ⚠️ | SECURITY.md drafted; owner must add a contact address |
| External audit | ❌ | none; do not claim one |
| End-to-end encryption | ❌ | not designed; do not claim |
| Compatibility matrix | ✅ | facts.json / compatibility.html, music vs video distinguished |
| Physical-device verification | ❌ | none yet (docs/TEST_MATRIX.md) |
