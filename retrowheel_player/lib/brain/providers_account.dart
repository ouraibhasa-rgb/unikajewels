import 'provider.dart';
import 'tools.dart';

/// Account-based connections whose official flows need registration or a
/// backend this build does not have. They report an honest unavailable
/// state with the exact setup required, and never pretend to connect.
abstract class _UnavailableProvider implements BrainProvider {
  @override
  Future<ProviderTurn> turn(List<BrainMessage> history, List<ToolSpec> tools, String system, {CancelToken? cancel}) async =>
      throw ProviderError('$name is not configured in this build', kind: 'auth');
}

/// "Sign in with ChatGPT". Requires an OpenAI-issued OAuth client (OAuth 2.0
/// authorization code + PKCE S256 + OpenID Connect). Plan-backed inference
/// is a separate grant from identity and is eligibility-gated.
class ChatGptSignInProvider extends _UnavailableProvider {
  ChatGptSignInProvider({this.clientId});

  /// OpenAI-issued client id (typically `oaiapp_…`). Injected at build time
  /// with --dart-define=SIWC_CLIENT_ID=… once registered. Not a secret.
  final String? clientId;

  @override
  String get id => 'chatgpt';
  @override
  String get name => 'Connect ChatGPT';

  @override
  Future<ProviderStatus> status() async => const ProviderStatus(ProviderAvailability.unavailable, 'Not available in this build', detail: [
        'Sign in with ChatGPT needs an OAuth client issued to this app by OpenAI. None is configured.',
        'Signing in proves who you are; using your ChatGPT plan for AI requests is a separate permission that only eligible apps can request. Public reports say open-source/local apps may use self-serve registration while hosted apps go through a partner waitlist — the official documentation (developers.openai.com/siwc) could not be checked from the build environment, so this option stays off until it is verified.',
        'RetroWheel will never ask for your ChatGPT password. When enabled, sign-in opens your system browser.',
        'Working now: OpenAI with your own API key, Claude with your own API key, a local model (Ollama), or the built-in offline assistant.',
      ]);
}

/// Claude Platform OAuth with linked billing (beta). Per the official docs,
/// the token exchange is authenticated with a client assertion signed by the
/// operator's identity provider (Workload Identity Federation) — a backend
/// is required — and only organizations that pay Anthropic directly for API
/// usage can link. Consumer Claude subscriptions cannot be used.
class ClaudePlatformProvider extends _UnavailableProvider {
  ClaudePlatformProvider({this.backendUrl});
  final String? backendUrl;

  @override
  String get id => 'claude_platform';
  @override
  String get name => 'Connect Claude Platform';

  @override
  Future<ProviderStatus> status() async => const ProviderStatus(ProviderAvailability.unavailable, 'Needs the app backend', detail: [
        'Claude Platform account linking (beta) bills a Claude Platform organization that pays Anthropic directly for API usage. A Claude Pro or Max subscription cannot be linked — it is a different product.',
        'The official flow runs on a server: the app\'s backend signs each OAuth request with a key from its identity provider, uses PAR + PKCE (S256), and stores the tokens. A phone app alone cannot do this safely, and no backend is configured for this build.',
        'Only an Admin or Billing member of the Claude organization can approve the link, from auth.claude.com — never inside this app.',
        'Working now: Claude with your own Claude Platform API key (Settings › Music Brain › Claude API key).',
      ]);
}

/// App-operated AI with quotas and billing. Disabled until a backend with
/// credentials, rate limits and billing is deployed (docs/BACKEND.md).
class AppManagedProvider extends _UnavailableProvider {
  AppManagedProvider({this.endpoint});
  final String? endpoint;

  @override
  String get id => 'app_managed';
  @override
  String get name => 'RetroWheel AI (app-managed)';

  @override
  Future<ProviderStatus> status() async => const ProviderStatus(ProviderAvailability.unavailable, 'Off — no backend configured', detail: [
        'This option would use an AI account run by the app publisher, with per-user quotas, cost limits and rate limiting on a server.',
        'It stays disabled until that backend, its provider credentials and billing exist. See docs/BACKEND.md for the design.',
      ]);
}
