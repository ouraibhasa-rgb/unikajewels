import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:retrowheel/devices/hub_client.dart';
import 'package:retrowheel/devices/identity.dart';
import 'package:retrowheel/devices/link_play.dart';

import 'devices_test.dart' show World;
import 'hub_test.dart' show Env, paired;
import 'support/harness.dart';

Map<String, Object?> cmd(String type, [Map<String, Object?> args = const {}, int? qv]) =>
    {'id': RemoteCommand.newId(), 'type': type, 'args': args, 'queueVersion': ?qv};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => HttpOverrides.global = null);

  group('protocol validation', () {
    test('guests may only play, pause, skip and change volume', () {
      expect(RemoteCommand.validate(cmd('pause'), isGuest: true), isNull);
      expect(RemoteCommand.validate(cmd('volume', {'level': 40}), isGuest: true), isNull);
      expect(RemoteCommand.validate(cmd('play_queue', {'trackIds': ['a']}), isGuest: true), startsWith('Guests'));
      expect(RemoteCommand.validate(cmd('remove', {'index': 1}, 3), isGuest: true), startsWith('Guests'));
    });

    test('arguments, ids, expiry and queue versions are checked', () {
      expect(RemoteCommand.validate(cmd('rm -rf'), isGuest: false), 'Unsupported command');
      expect(RemoteCommand.validate({'id': 'x', 'type': 'play'}, isGuest: false), 'Bad command id');
      expect(RemoteCommand.validate(cmd('volume', {'level': 400}), isGuest: false), contains('Bad arguments'));
      expect(RemoteCommand.validate(cmd('seek', {'positionMs': -1}), isGuest: false), contains('Bad arguments'));
      expect(RemoteCommand.validate(cmd('repeat', {'mode': 'forever'}), isGuest: false), contains('Bad arguments'));
      expect(RemoteCommand.validate(cmd('play_queue', {'trackIds': List.filled(501, 'a')}), isGuest: false), contains('Bad arguments'));
      expect(RemoteCommand.validate(cmd('remove', {'index': 1}), isGuest: false), contains('queue version'));
      expect(RemoteCommand.validate({...cmd('play'), 'ttlMs': 60000}, isGuest: false), 'Bad expiry');
    });

    test('rate limiter uses a sliding window', () {
      var t = 0;
      final r = RateLimiter(3, const Duration(seconds: 10), now: () => t);
      expect([r.allow('a'), r.allow('a'), r.allow('a'), r.allow('a')], [true, true, true, false]);
      expect(r.allow('b'), isTrue, reason: 'per key');
      t = 10000;
      expect(r.allow('a'), isTrue);
    });
  });

  group('player executor', () {
    late Harness h;
    late LinkPlayExecutor ex;
    var now = 1000000;
    RemoteCommand rc(String type, [Map<String, Object?> args = const {}, int? qv, int ttl = 10000]) =>
        RemoteCommand(id: RemoteCommand.newId(), type: type, args: args, issuedAt: now, expiresAt: now + ttl, queueVersion: qv);

    setUp(() async {
      h = await makeHarness(tracks: sampleTracks());
      ex = LinkPlayExecutor(h.services.playback, h.services.library.byStableId, now: () => now)
        ..enabled = true
        ..deviceName = 'TV';
      await h.services.playback.playQueue(h.services.library.songs, 0);
    });

    test('off by default refuses with a clear reason', () async {
      ex.enabled = false;
      final a = await ex.run(rc('pause'));
      expect(a.status, AckStatus.rejected);
      expect(a.reason, contains('turned off on TV'));
      expect(h.engine.isPlaying, isTrue);
    });

    test('duplicate delivery is applied once and answered the same', () async {
      final c = rc('next');
      final a1 = await ex.run(c);
      final idx = h.services.playback.index;
      final a2 = await ex.run(c);
      expect(a2, same(a1));
      expect(h.services.playback.index, idx);
    });

    test('late commands expire; stale queue edits are refused', () async {
      final late_ = rc('pause', const {}, null, 5000);
      now += 6000;
      expect((await ex.run(late_)).status, AckStatus.expired);
      expect(h.engine.isPlaying, isTrue);
      final seen = ex.queueVersion;
      await h.services.playback.playQueue(h.services.library.songs.reversed.toList(), 0); // someone else changed Up Next
      expect((await ex.run(rc('remove', {'index': 2}, seen))).status, AckStatus.stale);
      expect((await ex.run(rc('remove', {'index': 2}, ex.queueVersion))).status, AckStatus.applied);
    });

    test('state versions increase with every change; seek, volume, shuffle, repeat', () async {
      final v0 = ex.state()['stateVersion'] as int;
      await ex.run(rc('volume', {'level': 30}));
      await ex.run(rc('repeat', {'mode': 'one'}));
      await ex.run(rc('shuffle', {'on': true}));
      await ex.run(rc('seek', {'positionMs': 5000}));
      final st = ex.state();
      expect(st['stateVersion'] as int, greaterThan(v0));
      expect(st['volume'], 30);
      expect(st['repeat'], 'one');
      expect(st['shuffle'], true);
      expect(h.engine.lastSeek, const Duration(seconds: 5));
      expect(st.toString(), isNot(contains('/m/')), reason: 'no file paths leave the device');
    });

    test('play_queue: unknown songs explain the phone-file dependency; partial lists are reported', () async {
      final none = await ex.run(rc('play_queue', {'trackIds': ['nope']}));
      expect(none.status, AckStatus.rejected);
      expect(none.reason, contains('only on your phone'));
      final ids = [h.services.library.songs[1].stableId, 'missing'];
      final some = await ex.run(rc('play_queue', {'trackIds': ids}));
      expect(some.status, AckStatus.applied);
      expect(some.reason, contains('1 songs are not available'));
      expect(h.services.playback.current, h.services.library.songs[1]);
    });
  });

  group('through a real hub', () {
    late Env e;
    setUp(() async {
      e = Env();
      await e.up();
    });
    tearDown(() => e.down());

    Future<(HubClient, HubLink)> guest(String name) async {
      final client = HubClient(await DeviceIdentity.generate());
      final link = await client.pair(e.base, e.hub.newPairingCode(role: 'guest').code, name: name, type: 'phone');
      return (client, link);
    }

    test('roles, duplicates, expiry, acks and rate limits', () async {
      final (tv, tl) = await paired(e, name: 'TV');
      final (owner, ol) = await paired(e, name: 'Owner');
      final (g, gl) = await guest('Guest');
      final tvId = tv.identity.id;
      expect(e.hub.devices[g.identity.id]!.role, 'guest');
      await expectLater(g.call(gl, 'POST', '/remote', {'target': tvId, ...cmd('play_queue', {'trackIds': ['a']})}),
          throwsA(predicate((x) => (x as HubError).status == 403)));
      await g.call(gl, 'POST', '/remote', {'target': tvId, ...cmd('pause')});
      // Guests cannot promote themselves.
      await expectLater(g.call(gl, 'POST', '/devices/role', {'id': g.identity.id, 'role': 'owner'}), throwsA(isA<HubError>()));

      final c = cmd('next');
      await owner.call(ol, 'POST', '/remote', {'target': tvId, ...c});
      final dup = await owner.call(ol, 'POST', '/remote', {'target': tvId, ...c});
      expect(dup['duplicate'], isTrue);
      await expectLater(g.call(gl, 'POST', '/remote', {'target': tvId, ...c}), throwsA(predicate((x) => (x as HubError).status == 409)));

      final pending = (await tv.call(tl, 'GET', '/remote/pending'))['commands'] as List;
      expect(pending.map((m) => m['type']), ['pause', 'next'], reason: 'multiple controllers, one ordered queue, no duplicate');
      await tv.call(tl, 'POST', '/remote/ack', CommandAck(c['id'] as String, AckStatus.applied, stateVersion: 7).toJson());
      final st = await owner.call(ol, 'GET', '/remote/status?id=${c['id']}');
      expect((st['ack'] as Map)['stateVersion'], 7);
      await expectLater(g.call(gl, 'GET', '/remote/status?id=${c['id']}'), throwsA(isA<HubError>()), reason: 'only the sender sees the result');

      final slow = cmd('play');
      await owner.call(ol, 'POST', '/remote', {'target': tvId, ...slow});
      e.now = e.now.add(const Duration(seconds: 11));
      expect((await tv.call(tl, 'GET', '/remote/pending'))['commands'], isEmpty);
      expect(((await owner.call(ol, 'GET', '/remote/status?id=${slow['id']}'))['ack'] as Map)['status'], 'expired');

      var limited = false;
      for (var i = 0; i < 40 && !limited; i++) {
        try {
          await owner.call(ol, 'POST', '/remote', {'target': tvId, ...cmd('volume_up')});
        } on HubError catch (x) {
          limited = x.status == 429;
        }
      }
      expect(limited, isTrue);
    });

    test('state publishes ignore older versions from the same session', () async {
      final (tv, tl) = await paired(e, name: 'TV');
      final (phone, pl) = await paired(e, name: 'Phone');
      await tv.call(tl, 'POST', '/remote/state', {'state': {'stateVersion': 5, 'boot': 'b', 'title': 'New'}});
      final r = await tv.call(tl, 'POST', '/remote/state', {'state': {'stateVersion': 4, 'boot': 'b', 'title': 'Old'}});
      expect(r['ok'], isFalse);
      final got = await phone.call(pl, 'GET', '/remote/state?device=${tv.identity.id}');
      expect((got['state'] as Map)['title'], 'New');
      expect(got['online'], isTrue);
    });
  });

  test('end to end: controller commands play on the player; controller leaving does not stop it', () async {
    final w = World();
    await w.up();
    addTearDown(w.down);
    await w.pairPhone(); // ds = the player (e.g. a TV)
    w.ds.linkPlayReceive = true;
    final (ctl, cl) = await paired(w.env, name: 'Controller');
    final hubSongs = w.h.services.library.all.where((t) => t.uri.startsWith('hub:')).toList();
    final c = cmd('play_queue', {'trackIds': [for (final t in hubSongs) t.stableId], 'start': 1});
    await ctl.call(cl, 'POST', '/remote', {'target': w.ds.identity.id, ...c});
    await w.ds.tick();
    expect(w.h.services.playback.current, hubSongs[1]);
    expect(w.h.engine.isPlaying, isTrue);
    final ack = (await ctl.call(cl, 'GET', '/remote/status?id=${c['id']}'))['ack'] as Map;
    expect(ack['status'], 'applied');
    final st = (await ctl.call(cl, 'GET', '/remote/state?device=${w.ds.identity.id}'))['state'] as Map;
    expect(st['title'], hubSongs[1].title);
    // The controller goes away entirely.
    await w.env.hub.revoke(ctl.identity.id);
    await w.ds.tick();
    expect(w.h.engine.isPlaying, isTrue);
  });
}
