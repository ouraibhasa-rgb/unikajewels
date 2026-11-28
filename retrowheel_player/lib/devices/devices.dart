// Native platforms get the full device stack; the web build gets an honest
// "available in the apps" stub (no sockets, no file system).
export 'device_service_stub.dart' if (dart.library.io) 'device_service_io.dart';
