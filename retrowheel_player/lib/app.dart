import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import 'nav/nav.dart';
import 'ui/shell.dart';
import 'core/branding.dart';

class RetroWheelApp extends StatelessWidget {
  const RetroWheelApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: services,
      child: ListenableBuilder(
        listenable: Listenable.merge([services.theme, services.settings]),
        builder: (context, _) {
          final t = services.theme.theme;
          return MaterialApp(
            title: appName,
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              useMaterial3: true,
              // Web only: bundled font (no CDN fetch). Native keeps system font.
              fontFamily: kIsWeb ? 'RWRoboto' : null,
              colorScheme: ColorScheme.fromSeed(seedColor: t.accent, brightness: t.systemBrightness),
            ),
            // Large-text setting multiplies (never overrides) the OS scale.
            builder: (context, child) {
              final mq = MediaQuery.of(context);
              final scale = services.settings.textScale;
              if (scale == 1.0) return child!;
              return MediaQuery(
                data: mq.copyWith(textScaler: TextScaler.linear(mq.textScaler.scale(1) * scale)),
                child: child!,
              );
            },
            home: const PlayerShell(),
          );
        },
      ),
    );
  }
}
