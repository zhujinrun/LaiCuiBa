import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/services/danmaku/danmaku_api.dart';
import 'package:lai_cui_ba/ui/widgets/danmaku_layer.dart';

void main() {
  DanmakuComment white(int ms, String text) =>
      DanmakuComment(timeMs: ms, text: text, color: 0xFFFFFF);

  test('炫彩弹幕只换白色弹幕，固定比例稳定挑选', () {
    final whiteComment = white(1000, '白色弹幕');
    const colored = DanmakuComment(
      timeMs: 1000,
      text: '红色弹幕',
      color: 0xFF0000,
    );
    expect(danmakuIsColorful(whiteComment, ratio: 1.0), isTrue);
    expect(danmakuIsColorful(whiteComment, ratio: 0.0), isFalse);
    expect(danmakuIsColorful(colored, ratio: 1.0), isFalse);
    // 同一条弹幕每次结果一样。
    expect(
      danmakuIsColorful(whiteComment, ratio: 0.3),
      danmakuIsColorful(whiteComment, ratio: 0.3),
    );

    final pick = danmakuColorfulFor(whiteComment);
    // 默认 30% 比例：在足够多白色弹幕里既会挑中一部分，也不会全挑。
    var picked = 0;
    for (var i = 0; i < 500; i++) {
      if (danmakuColorfulFor(white(i * 137, '弹幕$i')) != null) picked++;
    }
    expect(picked, greaterThan(50));
    expect(picked, lessThan(450));
    if (pick != null) {
      expect(pick.stroke.length, 2);
      expect(pick.fill, isNot(const Color(0xFFFFFFFF)));
    }
    expect(danmakuColorfulFor(colored), isNull);
  });

  test('弹幕舞台矩形按 BoxFit 扣掉黑边', () {
    const screen = Size(800, 600);
    const video = Size(1920, 1080);
    final contain = danmakuStageRect(
      screen: screen,
      video: video,
      fit: BoxFit.contain,
    );
    expect(contain, const Rect.fromLTWH(0, 75, 800, 450));

    final cover = danmakuStageRect(
      screen: screen,
      video: video,
      fit: BoxFit.cover,
    );
    expect(cover, const Rect.fromLTWH(0, 0, 800, 600));

    // 还没报出视频尺寸时按整屏处理，不让弹幕层消失。
    expect(
      danmakuStageRect(screen: screen, video: null, fit: BoxFit.contain),
      const Rect.fromLTWH(0, 0, 800, 600),
    );
  });
}
