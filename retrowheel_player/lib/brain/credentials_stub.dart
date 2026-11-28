import 'credentials.dart';

/// Web: no secret storage (device features are unavailable there).
Future<CredentialStore> platformCredentialStore() async => SecureCredentialStore();
