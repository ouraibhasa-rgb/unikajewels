import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Keeps public copy consistent with the fact sheet and free of claims we
/// cannot back up.
void main() {
  final facts = jsonDecode(File('docs/discovery/facts.json').readAsStringSync()) as Map<String, dynamic>;
  final site = Directory('docs/discovery/website').listSync().whereType<File>().where((f) => f.path.endsWith('.html')).toList();
  final store = File('docs/discovery/STORE_LISTINGS.md').readAsStringSync();
  final pubVersion = RegExp(r'^version: ([\d.]+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync())!.group(1);

  test('fact sheet matches the app version and uses known statuses', () {
    expect(facts['version'], pubVersion);
    const ok = {'released', 'beta', 'planned', 'unsupported'};
    for (final p in [...facts['platforms'] as List, ...facts['features'] as List]) {
      expect(ok, contains((p as Map)['status']), reason: '$p');
    }
    expect(facts['ads'], isFalse);
    expect(facts['inAppPurchases'], isFalse);
    expect(facts['officialDownloads'], isEmpty, reason: 'nothing released: no download links may be published');
  });

  test('no banned claims in store or website copy', () {
    final banned = RegExp(
        r"\bbest\b|#1|number one|\bleading\b|trending|most secure|military.grade|plays everything|every format|any format|works on every|all devices|universal player|\baudited\b|end-to-end encrypt|hearing protection|studio.accurate|\b\d(\.\d)? ?stars?\b|downloads?\s+(count|over)",
        caseSensitive: false);
    for (final f in [...site, File('docs/discovery/STORE_LISTINGS.md')]) {
      final text = f.readAsStringSync()
          .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '')
          .replaceAll(RegExp(r'Rules checked.*?checked by `test/discovery_test.dart`\.', dotAll: true), '') // rule summary quotes the banned words
          .replaceAll(RegExp(r'No “plays everything” promise'), '')
          .replaceAll('We do not claim end-to-end encryption or an audit', '');
      final hit = banned.firstMatch(text);
      expect(hit, isNull, reason: '${f.path}: "${hit?.group(0)}"');
    }
  });

  test('no third-party brand names in store titles, subtitles or keywords', () {
    for (final label in ['Name', 'Subtitle', 'Keywords', 'Title', 'Short description', 'Promotional text']) {
      final v = RegExp('\\*\\*${RegExp.escape(label)}:\\*\\* (.+)').firstMatch(store)!.group(1)!;
      expect(v, isNot(matches(RegExp(r'ipod|apple|winamp|vlc|spotify|plex|poweramp', caseSensitive: false))), reason: label);
    }
  });

  test('store field limits', () {
    String f(String l) => RegExp('\\*\\*${RegExp.escape(l)}:\\*\\* (.+)').firstMatch(store)!.group(1)!.trim();
    expect(f('Name').length, lessThanOrEqualTo(30));
    expect(f('Subtitle').length, lessThanOrEqualTo(30));
    expect(utf8.encode(f('Keywords')).length, lessThanOrEqualTo(100));
    expect(f('Promotional text').length, lessThanOrEqualTo(170));
    expect(f('Title').length, lessThanOrEqualTo(30));
    expect(f('Short description').length, lessThanOrEqualTo(80));
  });

  test('structured data is valid, honest and matches the fact sheet', () {
    final index = File('docs/discovery/website/index.html').readAsStringSync();
    final ld = jsonDecode(RegExp(r'<script type="application/ld\+json">(.*?)</script>', dotAll: true).firstMatch(index)!.group(1)!) as Map;
    expect(ld['@type'], 'SoftwareApplication');
    expect(ld['softwareVersion'], facts['version']);
    expect((ld['offers'] as Map)['price'], '0');
    expect(ld.containsKey('aggregateRating') || ld.containsKey('review'), isFalse, reason: 'never fabricate ratings');
    final planned = [for (final p in facts['platforms'] as List) if (p['status'] == 'planned') p['name'] as String];
    for (final p in planned) {
      expect(ld['operatingSystem'], isNot(contains(p)), reason: 'planned platforms are not presented as available');
    }
  });

  test('every page has a title, description, canonical URL, draft noindex, and working internal links', () {
    final names = site.map((f) => f.uri.pathSegments.last).toSet();
    for (final f in site) {
      final t = f.readAsStringSync();
      expect(t, contains('<title>'));
      expect(t, contains('name="description"'));
      expect(t, contains('rel="canonical"'));
      expect(t, contains('name="robots" content="noindex"'), reason: 'drafts stay unindexed until launch');
      for (final m in RegExp(r'href="([a-z\-]+\.html)(#[\w-]+)?"').allMatches(t)) {
        expect(names, contains(m.group(1)), reason: '${f.path} → ${m.group(1)}');
      }
      for (final m in RegExp(r'src="(assets/[^"]+)"').allMatches(t)) {
        expect(File('docs/discovery/website/${m.group(1)}').existsSync(), isTrue, reason: '${f.path} → ${m.group(1)}');
      }
    }
  });
}
