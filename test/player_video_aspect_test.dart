import 'dart:io';
import 'dart:ui' show Size;

import 'package:flutter/painting.dart' show BoxFit;
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/services/picture.dart';
import 'package:lai_cui_ba/ui/pages/player_page.dart';

void main() {
  group('固定比例画框：按档位比例取屏幕内最大居中矩形', () {
    const landscape = Size(1920, 1080);
    const portrait = Size(1080, 1920);

    test('自适应与拉伸档占满整屏', () {
      for (final m in AspectMode.values.where((m) => m.ratio == null)) {
        expect(playerVideoFrame(m, landscape), landscape, reason: m.label);
        expect(playerVideoFrame(m, portrait), portrait, reason: m.label);
      }
    });

    test('横屏下各固定比例', () {
      expect(playerVideoFrame(AspectMode.ratio16x9, landscape), landscape);
      expect(
        playerVideoFrame(AspectMode.ratio4x3, landscape),
        const Size(1440, 1080),
      );
      expect(
        playerVideoFrame(AspectMode.ratio1x1, landscape),
        const Size(1080, 1080),
      );
      expect(
        playerVideoFrame(AspectMode.ratio9x16, landscape),
        const Size(607.5, 1080),
      );
    });

    test('竖屏下宽度受限', () {
      expect(
        playerVideoFrame(AspectMode.ratio16x9, portrait),
        const Size(1080, 607.5),
      );
      expect(
        playerVideoFrame(AspectMode.ratio4x3, portrait),
        const Size(1080, 810),
      );
      expect(playerVideoFrame(AspectMode.ratio9x16, portrait), portrait);
    });

    test('尺寸为零时不炸，原样返回', () {
      expect(
        playerVideoFrame(AspectMode.ratio4x3, Size.zero),
        Size.zero,
      );
    });
  });

  test('固定比例档拉伸填满画框，其余档沿用档位自己的 BoxFit', () {
    expect(playerVideoBoxFit(AspectMode.fit), BoxFit.contain);
    expect(playerVideoBoxFit(AspectMode.fill), BoxFit.cover);
    expect(playerVideoBoxFit(AspectMode.stretch), BoxFit.fill);
    expect(playerVideoBoxFit(AspectMode.fitHeight), BoxFit.fitHeight);
    expect(playerVideoBoxFit(AspectMode.fitWidth), BoxFit.fitWidth);
    for (final m in AspectMode.values.where((m) => m.ratio != null)) {
      expect(playerVideoBoxFit(m), BoxFit.fill, reason: m.label);
    }
  });

  test('不把固定比例传给 Video.aspectRatio，避免 media_kit 清不掉旧比例', () {
    final source = File('lib/ui/pages/player_page.dart').readAsStringSync();
    final videoStart = source.indexOf('child: Video(');
    expect(videoStart, greaterThan(0));
    final videoBody = source.substring(
      videoStart,
      videoStart + 500 > source.length ? source.length : videoStart + 500,
    );
    expect(videoBody, isNot(contains('aspectRatio:')));
    expect(videoBody, contains('playerVideoBoxFit(aspect)'));
    expect(source, contains('playerVideoFrame(aspect, screenSize)'));
  });
}
