import 'package:flutter/rendering.dart' show BoxFit;
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/services/picture.dart';

/// 画面比例 / 画面调节的纯逻辑：档位解析、调节值序列化与 mpv 属性映射。
void main() {
  group('AspectMode', () {
    test('nine modes carry a slug, a label and a BoxFit', () {
      expect(AspectMode.values.length, 9);
      final bySlug = {
        for (final m in AspectMode.values) m.slug: m,
      };
      expect(bySlug.keys, [
        'fit',
        'fill',
        'stretch',
        'fitHeight',
        'fitWidth',
        'ratio16x9',
        'ratio4x3',
        'ratio1x1',
        'ratio9x16',
      ]);
      expect(AspectMode.fit.boxFit, BoxFit.contain);
      expect(AspectMode.fill.boxFit, BoxFit.cover);
      expect(AspectMode.stretch.boxFit, BoxFit.fill);
      expect(AspectMode.fitHeight.boxFit, BoxFit.fitHeight);
      expect(AspectMode.fitWidth.boxFit, BoxFit.fitWidth);
      for (final m in AspectMode.values) {
        if (m.slug.startsWith('ratio')) {
          expect(m.boxFit, BoxFit.contain);
          expect(m.ratio, isNotNull, reason: '${m.label} 应有固定比例');
        } else {
          expect(m.ratio, isNull, reason: '${m.label} 不应锁比例');
        }
      }
      expect(AspectMode.ratio16x9.ratio, closeTo(16 / 9, 1e-9));
      expect(AspectMode.ratio4x3.ratio, closeTo(4 / 3, 1e-9));
      expect(AspectMode.ratio1x1.ratio, 1);
      expect(AspectMode.ratio9x16.ratio, closeTo(9 / 16, 1e-9));
      expect(AspectMode.ratio16x9.description, '强制使用 16:9 画面比例');
    });

    test('parse round-trips every slug and falls back to fit', () {
      for (final m in AspectMode.values) {
        expect(AspectMode.parse(m.slug), m);
      }
      expect(AspectMode.parse('crop'), AspectMode.fill);
      expect(AspectMode.parse(null), AspectMode.fit);
      expect(AspectMode.parse('garbage'), AspectMode.fit);
    });

    test('labels and descriptions match the original copy', () {
      expect(
        AspectMode.values.map((m) => m.label).toList(),
        ['自适应', '裁剪铺满', '拉伸全屏', '高度拉伸', '宽度拉伸', '16:9', '4:3', '1:1', '9:16'],
      );
      expect(AspectMode.fit.description, '保持视频原始比例，完整显示画面');
      expect(AspectMode.fill.description, '保持原始比例铺满屏幕，边缘可能被裁掉');
      expect(AspectMode.stretch.description, '拉伸到屏幕边缘，不保留原始比例');
      expect(AspectMode.fitHeight.description, '高度铺满，宽度等比放大，超出部分裁掉');
      expect(AspectMode.fitWidth.description, '宽度铺满，高度等比放大，超出部分裁掉');
    });
  });

  group('PictureAdjust', () {
    test('none is the neutral default', () {
      expect(PictureAdjust.none.isNeutral, isTrue);
      expect(PictureAdjust.none.brightness, 0);
      expect(PictureAdjust.none.gamma, 0);
    });

    test('copyWith overrides only the given field', () {
      final a = PictureAdjust.none.copyWith(brightness: 30);
      expect(a.brightness, 30);
      expect(a.contrast, 0);
      expect(a.isNeutral, isFalse);
    });

    test('round-trips through json', () {
      const a = PictureAdjust(
        brightness: -20,
        contrast: 10,
        saturation: 5,
        hue: 0,
        gamma: 15,
      );
      final back = PictureAdjust.fromJson(a.toJson());
      expect(back, a);
    });

    test('clamps out-of-range values and drops junk', () {
      final back = PictureAdjust.fromJson({
        'brightness': 500,
        'contrast': 'not a number',
        'saturation': -300,
      });
      expect(back.brightness, 100);
      expect(back.contrast, 0);
      expect(back.saturation, -100);
    });

    test('null json is neutral', () {
      expect(PictureAdjust.fromJson(null), PictureAdjust.none);
    });

    test('mpvProperties maps the five sliders to mpv property names', () {
      const a = PictureAdjust(
        brightness: 10,
        contrast: 20,
        saturation: 30,
        hue: 40,
        gamma: 50,
      );
      expect(a.mpvProperties, [
        ('brightness', 10),
        ('contrast', 20),
        ('saturation', 30),
        ('hue', 40),
        ('gamma', 50),
      ]);
    });
  });
}
