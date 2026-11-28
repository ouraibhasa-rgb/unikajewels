# Third-party notices

Full licence texts: `assets/licenses/`. Dart package licences are shown in the app (Settings › Open-Source Licences).

```
RetroWheel uses these native components, distributed as separate shared
libraries (libmpv.so on Android, Mpv/FFmpeg frameworks on iOS/macOS) that
are dynamically linked and can be replaced.

mpv (media player library)
  License: LGPL-2.1-or-later (built with -Dgpl=false)
  Source: https://github.com/mpv-player/mpv

FFmpeg (libavcodec, libavformat, libavfilter, libavutil, libswresample, libswscale)
  Android build: LGPL-3.0-or-later (configured --disable-gpl --disable-nonfree --enable-version3)
  iOS/macOS build: LGPL-2.1-or-later (--enable-gpl and --enable-nonfree omitted)
  Source: https://ffmpeg.org/download.html

dav1d (AV1 decoder) - BSD-2-Clause - https://code.videolan.org/videolan/dav1d
Mbed TLS - Apache-2.0 - https://github.com/Mbed-TLS/mbedtls
libxml2 - MIT - https://gitlab.gnome.org/GNOME/libxml2

Exact build scripts and versions used for the bundled binaries:
  Android:   https://github.com/media-kit/libmpv-android-video-build (release v1.1.7, "default" flavor)
  iOS/macOS: https://github.com/media-kit/libmpv-darwin-build ("default" flavor)

Written offer: for at least three years from the date you received this
app, the publisher will provide the complete corresponding source code of
these LGPL components, and the scripts used to build them, on request, for
no more than the cost of distribution. You may also replace the libraries:
the app's own source code and build instructions are published with it.
```
