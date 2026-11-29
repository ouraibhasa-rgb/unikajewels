import 'dart:typed_data';

import 'track.dart';

/// Web: there is no file system to walk.
Future<List<Track>> scanRoots(List<String> roots) async => const [];

Future<Track> describeFile(String path) async => throw UnsupportedError('No file system on the web');

Future<List<String>> defaultScanRoots() async => const [];


Future<bool> fileExists(String uri) async => true;

Future<String?> fileProblem(String uri) async => null;

Future<bool> dirExists(String path) async => true;

Future<String?> persistPickedFile(String sourcePath, String name) async => sourcePath;

Future<Uint8List?> readArtwork(String uri) async => null;

Future<(String, String)?> readLyricsRaw(String uri) async => null;

Future<String> appSupportDir() async => '';
