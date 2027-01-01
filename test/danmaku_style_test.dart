import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/models/models.dart';

void main() {
  group('DanmakuStyle', () {
    test('默认值对齐原版弹幕面板', () {
      const style = DanmakuStyle();
      expect(style.opacity, 0.8);
      expect(style.fontSize, 16);
      expect(style.fontWeight, 1);
      expect(style.strokeWidth, 1.2);
      expect(style.displayArea, 0.5);
      expect(style.scrollSeconds, 10);
      expect(style.colorful, isFalse);
      expect(style.coverFullScreen, isFalse);
    });

    test('toJson / fromJson 往返保留面板里改过的每一项', () {
      const style = DanmakuStyle(
        opacity: 0.6,
        fontSize: 24,
        fontWeight: 2,
        strokeWidth: 2.1,
        displayArea: 0.75,
        scrollSeconds: 14,
        colorful: true,
        coverFullScreen: true,
      );
      final back = DanmakuStyle.fromJson(style.toJson());
      expect(back.opacity, 0.6);
      expect(back.fontSize, 24);
      expect(back.fontWeight, 2);
      expect(back.strokeWidth, 2.1);
      expect(back.displayArea, 0.75);
      expect(back.scrollSeconds, 14);
      expect(back.colorful, isTrue);
      expect(back.coverFullScreen, isTrue);
    });

    test('坏值回落默认值并夹到合法区间', () {
      final back = DanmakuStyle.fromJson({
        'opacity': 5,
        'fontSize': 'abc',
        'fontWeight': 9,
        'strokeWidth': -1,
        'displayArea': 0.01,
        'scrollSeconds': 99,
      });
      expect(back.opacity, 1.0);
      expect(back.fontSize, 16);
      expect(back.fontWeight, 2);
      expect(back.strokeWidth, 0.0);
      expect(back.displayArea, 0.25);
      expect(back.scrollSeconds, 30);
      expect(DanmakuStyle.fromJson(null).fontSize, 16);
    });
  });

  test('AppSettings 往返保留弹幕自动匹配开关与样式', () {
    const settings = AppSettings(
      danmakuAutoMatch: false,
      danmakuPreferBuiltin: false,
      danmakuStyle: DanmakuStyle(fontSize: 20, fontWeight: 2),
    );
    final back = AppSettings.fromJson(settings.toJson());
    expect(back.danmakuAutoMatch, isFalse);
    expect(back.danmakuPreferBuiltin, isFalse);
    expect(back.danmakuStyle.fontSize, 20);
    expect(back.danmakuStyle.fontWeight, 2);
    expect(AppSettings.fromJson(const {}).danmakuAutoMatch, isTrue);
    // 原版「优先用视频自带的弹幕」默认开。
    expect(AppSettings.fromJson(const {}).danmakuPreferBuiltin, isTrue);
  });
}
