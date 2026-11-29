import 'package:path/path.dart' as p;

/// Kind of media a file holds.
enum MediaKind { audio, video }

/// Registry of every container/codec extension the bundled libmpv/FFmpeg
/// engine can decode. Kept deliberately broad: the engine probes the actual
/// stream, so an extension only needs to be "plausibly media" to be listed.
class MediaFormats {
  MediaFormats._();

  static const Set<String> audio = {
    'mp3', 'mp2', 'mp1', 'm4a', 'm4b', 'm4r', 'aac', 'adts', 'flac',
    'alac', 'wav', 'wave', 'bwf', 'aif', 'aiff', 'aifc', 'caf', 'ogg', 'oga',
    'opus', 'spx', 'wma', 'ape', 'wv', 'mpc', 'tta', 'tak', 'mka', 'amr',
    'awb', 'ac3', 'eac3', 'ec3', 'dts', 'dtshd', 'thd', 'mlp', 'dsf', 'dff',
    'au', 'snd', 'ra', 'voc', 'w64', 'rf64', 'mid', 'midi', 'kar', 'xm',
    'mod', 's3m', 'it', 'gsm', 'qcp', 'weba', 'shn', 'ofr',
  };

  /// Copy-protected (DRM) audiobook/music formats. Not supported: there is
  /// no authorized integration, so they are refused with an explanation.
  static const Set<String> drm = {'aa', 'aax', 'm4p'};

  static bool isDrm(String nameOrPath) => drm.contains(extensionOf(nameOrPath));

  static const Set<String> video = {
    'mp4', 'm4v', 'mkv', 'mk3d', 'webm', 'avi', 'divx', 'xvid', 'mov', 'qt',
    'wmv', 'asf', 'flv', 'f4v', '3gp', '3g2', 'ts', 'mts', 'm2ts', 'm2t',
    'tp', 'trp', 'mpg', 'mpeg', 'mpe', 'm1v', 'm2v', 'mpv', 'vob', 'ogv',
    'ogm', 'rm', 'rmvb', 'dv', 'mxf', 'nut', 'y4m', 'h264', 'h265', 'hevc',
    '264', '265', 'av1', 'ivf', 'evo', 'amv', 'wtv', 'dvr-ms', 'swf', 'vp9',
  };

  static String extensionOf(String nameOrPath) {
    final ext = p.extension(nameOrPath.split('?').first).toLowerCase();
    return ext.isEmpty ? '' : ext.substring(1);
  }

  /// Returns the kind for a file name, or `null` when it is not media.
  static MediaKind? kindOf(String nameOrPath) {
    final ext = extensionOf(nameOrPath);
    if (audio.contains(ext)) return MediaKind.audio;
    if (video.contains(ext)) return MediaKind.video;
    return null;
  }

  static bool isMedia(String nameOrPath) => kindOf(nameOrPath) != null;

  static List<String> get all => [...audio, ...video];
}
