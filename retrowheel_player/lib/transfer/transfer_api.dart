import 'package:flutter/foundation.dart';

class IncomingView {
  const IncomingView(this.name, this.size, this.received, this.state, this.message);
  final String name;
  final int size, received;
  final String state, message;
}

class OutgoingView {
  const OutgoingView(this.name, this.sent, this.size, this.state, this.message);
  final String name;
  final int sent, size;
  final String state, message;
}

/// Wi-Fi transfer, free of dart:io types so the web build compiles.
abstract class TransferApi extends ChangeNotifier {
  bool get supported;
  String get unsupportedReason;

  // Receiving
  bool get receiving;
  List<String> get urls;
  String get approvalCode;
  bool get senderApproved;
  bool get locked;
  String? get endReason;
  List<IncomingView> get incoming;
  String get savedToLabel;
  Future<String> startReceiving();
  Future<void> stopReceiving();

  // Sending to another RetroWheel
  List<OutgoingView> get outgoing;
  bool get sending;
  Future<String> connect(String url, String code);
  Future<String> sendFiles(List<String> paths);
  void cancelSend();

  // Share / Files import
  Future<String> importPaths(List<String> paths, {bool deleteSource = false});
}

class UnsupportedTransfer extends TransferApi {
  @override
  bool get supported => false;
  @override
  String get unsupportedReason => 'Wi-Fi transfer needs the installed app (not available in the browser).';
  @override
  bool get receiving => false;
  @override
  List<String> get urls => const [];
  @override
  String get approvalCode => '';
  @override
  bool get senderApproved => false;
  @override
  bool get locked => false;
  @override
  String? get endReason => null;
  @override
  List<IncomingView> get incoming => const [];
  @override
  String get savedToLabel => '';
  @override
  Future<String> startReceiving() async => unsupportedReason;
  @override
  Future<void> stopReceiving() async {}
  @override
  List<OutgoingView> get outgoing => const [];
  @override
  bool get sending => false;
  @override
  Future<String> connect(String url, String code) async => unsupportedReason;
  @override
  Future<String> sendFiles(List<String> paths) async => unsupportedReason;
  @override
  void cancelSend() {}
  @override
  Future<String> importPaths(List<String> paths, {bool deleteSource = false}) async => unsupportedReason;
}
