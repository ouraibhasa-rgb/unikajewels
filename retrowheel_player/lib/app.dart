import 'package:material_ui/material_ui.dart';

import 'nav/nav.dart';
import 'ui/shell.dart';

class RetroWheelApp extends StatelessWidget {
  const RetroWheelApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: services,
      child: ListenableBuilder(
        listenable: services.theme,
        builder: (context, _) {
          final t = services.theme.theme;
          return MaterialApp(
            title: 'RetroWheel',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              useMaterial3: true,
              colorScheme: ColorScheme.fromSeed(seedColor: t.accent, brightness: t.systemBrightness),
            ),
            home: const PlayerShell(),
          );
        },
      ),
    );
  }
}
