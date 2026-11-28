// Picks the credential store for this platform (see credentials_io.dart).
export 'credentials_stub.dart' if (dart.library.io) 'credentials_io.dart';
