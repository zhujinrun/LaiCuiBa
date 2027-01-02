import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/services/player_orientation.dart';

/// 播放页「屏幕方向」档位：解析、方向偏好与说明文案（对齐原版 1.1.9）。
void main() {
  test('parse round-trips every slug and falls back to auto', () {
    for (final m in PlayerOrientationMode.values) {
      expect(PlayerOrientationMode.parse(m.slug), m);
    }
    expect(PlayerOrientationMode.parse('follow'), PlayerOrientationMode.followPhone);
    expect(PlayerOrientationMode.parse('phone'), PlayerOrientationMode.followPhone);
    expect(PlayerOrientationMode.parse(null), PlayerOrientationMode.auto);
    expect(PlayerOrientationMode.parse('garbage'), PlayerOrientationMode.auto);
  });

  test('labels follow the original copy', () {
    expect(
      PlayerOrientationMode.values.map((m) => m.label).toList(),
      ['自动', '横屏', '竖屏', '跟随手机'],
    );
  });

  test('orientation preferences per mode', () {
    expect(
      playerOrientationsFor(PlayerOrientationMode.landscape),
      [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
    );
    expect(
      playerOrientationsFor(PlayerOrientationMode.portrait),
      [DeviceOrientation.portraitUp],
    );
    // 跟随手机 = 放开方向锁交给系统（系统方向锁定时不转）。
    expect(playerOrientationsFor(PlayerOrientationMode.followPhone), isEmpty);
    // 自动：尺寸未知不决定，横屏视频锁横屏、竖屏视频锁竖屏。
    expect(playerOrientationsFor(PlayerOrientationMode.auto), isNull);
    expect(
      playerOrientationsFor(PlayerOrientationMode.auto, width: 3840, height: 1608),
      [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
    );
    expect(
      playerOrientationsFor(PlayerOrientationMode.auto, width: 1080, height: 1920),
      [DeviceOrientation.portraitUp],
    );
  });

  test('applyPlayerOrientationMode never touches desktop and skips undecided auto', () async {
    final applied = <List<DeviceOrientation>>[];
    Future<void> apply(List<DeviceOrientation> value) async => applied.add(value);

    await applyPlayerOrientationMode(
      desktop: true,
      mode: PlayerOrientationMode.landscape,
      apply: apply,
    );
    await applyPlayerOrientationMode(
      desktop: false,
      mode: PlayerOrientationMode.auto,
      apply: apply,
    );
    expect(applied, isEmpty);

    await applyPlayerOrientationMode(
      desktop: false,
      mode: PlayerOrientationMode.landscape,
      apply: apply,
    );
    expect(applied, [
      [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
    ]);
  });

  test('hints match the original copy', () {
    expect(
      playerOrientationHint(PlayerOrientationMode.auto, width: 3840, height: 1608),
      '检测为横屏视频（3840×1608）；选横屏 / 竖屏会立即切换并锁定',
    );
    expect(
      playerOrientationHint(PlayerOrientationMode.auto, width: 1080, height: 1920),
      '检测为竖屏视频（1080×1920）；选横屏 / 竖屏会立即切换并锁定',
    );
    expect(
      playerOrientationHint(PlayerOrientationMode.auto),
      '检测到视频方向后自动切换横竖屏',
    );
    expect(playerOrientationHint(PlayerOrientationMode.landscape), '切换为横屏');
    expect(playerOrientationHint(PlayerOrientationMode.portrait), '切换为竖屏');
    expect(
      playerOrientationHint(PlayerOrientationMode.followPhone),
      '手机转到哪画面就转到哪（系统开了方向锁定时不转）',
    );
  });
}
