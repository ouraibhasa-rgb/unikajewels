// ignore_for_file: avoid_print
// Run: dart run tool/backtest.dart
// Time-split recommendation backtest on synthetic, non-personal history.
import 'package:retrowheel/insights/backtest.dart';

void main() {
  for (final seed in [1, 2, 3]) {
    final data = syntheticHistory(seed: seed);
    final split = data.sessions[(data.sessions.length * 0.8).floor()].startedAtUtc;
    final bt = Backtest(data.library, data.sessions, split, seed: seed);
    print('seed $seed — train ${bt.train.length} sessions, test ${bt.test.length} sessions');
    for (final m in bt.run()) {
      print('  $m');
    }
  }
  print('Note: these metrics describe listening behaviour (plays, skips, variety); they do not measure mood or satisfaction.');
}
