import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lai_cui_ba/services/danmaku/danmaku_api.dart';
import 'package:lai_cui_ba/services/store.dart';

void main() {
  test('reorderDanmakuSources keeps builtin first and reorders custom ones',
      () async {
    AppStore.seedSampleUserData = false;
    addTearDown(() => AppStore.seedSampleUserData = true);
    SharedPreferences.setMockInitialValues({
      'seeded': true,
      'settings': jsonEncode({
        'danmakuSources': [
          {'id': 'a', 'name': 'A', 'baseUrl': 'https://a.example.com'},
          {'id': 'b', 'name': 'B', 'baseUrl': 'https://b.example.com'},
        ],
      }),
    });

    final store = await AppStore.load();
    final a = store.danmakuSources.firstWhere((s) => s.id == 'a');
    final b = store.danmakuSources.firstWhere((s) => s.id == 'b');
    // 测速把 B 排到 A 前面。
    await store.reorderDanmakuSources([b, a]);

    final ids = store.danmakuSources.map((s) => s.id).toList();
    expect(ids.first, DanmakuSource.builtin.id);
    expect(ids.indexOf('b'), lessThan(ids.indexOf('a')));
  });
}
