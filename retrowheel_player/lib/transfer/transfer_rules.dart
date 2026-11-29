import 'dart:typed_data';

import '../core/media_formats.dart';

/// Rules shared by the transfer server, the device-to-device sender and
/// tests. Pure Dart.
class TransferRules {
  static const maxFileBytes = 4 * 1024 * 1024 * 1024; // 4 GiB per file
  static const maxChunkBytes = 8 * 1024 * 1024;
  static const reserveBytes = 300 * 1024 * 1024; // always leave this free
  static const maxNameBytes = 180;
  static const maxConcurrent = 3;
  static const approvalAttempts = 5;
  static const idleTimeout = Duration(minutes: 20);
  static const maxSession = Duration(hours: 2);

  /// DRM formats: refused with an explanation, never "played".
  static const drmExtensions = {'aa', 'aax', 'm4p'};

  /// Returns a safe file name or throws [TransferError].
  static String safeName(String raw) {
    var n = raw.replaceAll('\\', '/');
    if (n.contains('/')) throw TransferError('Folder names are not allowed in file names');
    n = n.replaceAll(RegExp(r'[\u0000-\u001f\u007f]'), '').trim();
    if (n.isEmpty || n == '.' || n == '..' || n.startsWith('.')) throw TransferError('Invalid file name');
    if (RegExp(r'[<>:"|?*]').hasMatch(n)) throw TransferError('File name contains characters that are not allowed');
    if (n.codeUnits.length > maxNameBytes) throw TransferError('File name is too long');
    final ext = MediaFormats.extensionOf(n);
    if (drmExtensions.contains(ext)) {
      throw TransferError('.$ext files are copy-protected (DRM). RetroWheel cannot play them.');
    }
    if (MediaFormats.kindOf(n) == null) throw TransferError('Not a supported audio or video file');
    return n;
  }

  /// Checks the first bytes match the kind of file the name claims, and
  /// that it is not a program or archive renamed to look like music.
  static String? contentProblem(String name, Uint8List head) {
    bool at(int o, List<int> sig) => head.length >= o + sig.length && List.generate(sig.length, (i) => head[o + i] == sig[i]).every((x) => x);
    bool ascii(int o, String s) => at(o, s.codeUnits);
    if (ascii(0, 'MZ') || at(0, [0x7f, 0x45, 0x4c, 0x46]) || ascii(0, '#!') || at(0, [0x50, 0x4b, 0x03, 0x04]) ||
        at(0, [0xCA, 0xFE, 0xBA, 0xBE]) || at(0, [0xCF, 0xFA, 0xED, 0xFE]) || ascii(0, '<!DOCTYPE') || ascii(0, '<html')) {
      return 'This file is a program, archive or web page, not media';
    }
    final ext = MediaFormats.extensionOf(name);
    final expect = switch (ext) {
      'flac' => ascii(0, 'fLaC') || ascii(0, 'ID3'),
      'ogg' || 'oga' || 'opus' || 'ogv' || 'spx' => ascii(0, 'OggS'),
      'wav' || 'wave' => ascii(0, 'RIFF') && ascii(8, 'WAVE') || ascii(0, 'RF64'),
      'avi' => ascii(0, 'RIFF') && ascii(8, 'AVI '),
      'aif' || 'aiff' || 'aifc' => ascii(0, 'FORM'),
      'm4a' || 'm4b' || 'mp4' || 'm4v' || 'mov' || '3gp' || '3g2' || 'alac' || 'm4r' => ascii(4, 'ftyp') || ascii(4, 'moov') || ascii(4, 'mdat') || ascii(4, 'free') || ascii(4, 'wide'),
      'mkv' || 'mka' || 'webm' || 'mk3d' => at(0, [0x1A, 0x45, 0xDF, 0xA3]),
      'wma' || 'wmv' || 'asf' => at(0, [0x30, 0x26, 0xB2, 0x75]),
      'mp3' || 'mp2' || 'mp1' => ascii(0, 'ID3') || (head.length > 1 && head[0] == 0xFF && (head[1] & 0xE0) == 0xE0),
      'aac' || 'adts' => ascii(0, 'ID3') || (head.length > 1 && head[0] == 0xFF && (head[1] & 0xF6) == 0xF0),
      'ape' => ascii(0, 'MAC '),
      'wv' => ascii(0, 'wvpk'),
      'caf' => ascii(0, 'caff'),
      _ => true, // other formats: probed by the engine on first play
    };
    return expect ? null : 'The file contents do not match its .$ext name';
  }
}

class TransferError implements Exception {
  TransferError(this.message, {this.status = 400});
  final String message;
  final int status;
  @override
  String toString() => message;
}

/// Crockford base32 without look-alikes (for short URL tokens).
const tokenAlphabet = '23456789abcdefghjkmnpqrstvwxyz';
