import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 画面调节面板接线的源码守卫：面板居中、预设/效果开关都接到 PlayerPage，
/// 进页时把上次存的调节还原给 mpv，Anime4K 与黑边虚化各自有真实落点。
void main() {
  final source = File('lib/ui/pages/player_page.dart').readAsStringSync();

  test('画面调节面板和比例面板一样居中弹出', () {
    final panel = source.indexOf('if (_panel == _PlayerPanel.picture)');
    expect(panel, greaterThan(0));
    final block = source.substring(panel, panel + 700);
    expect(block, contains('Center('));
    expect(block, contains('child: PicturePanel('));
    expect(block, contains('onPresetsChanged: _setPresets'));
    expect(block, contains('onAnime4k: _toggleAnime4k'));
    expect(block, contains('onLetterboxBlur: _setLetterboxBlur'));
  });

  test('进页时把已存的画面调节与 Anime4K 还原到 mpv', () {
    expect(source, contains('await _sendAdjustToMpv(_adjust);'));
    expect(source, contains('if (_anime4k && !await _applyAnime4k())'));
  });

  test('Anime4K 走 mpv glsl-shaders 并回读确认，失败如实提示', () {
    expect(source, contains("setProperty('glsl-shaders'"));
    expect(source, contains("getProperty('glsl-shaders')"));
    expect(source, contains('Anime4kShaderStore.ensureFile()'));
    expect(source, contains('当前 MPV 图形后端无法启用 Anime4K'));
  });

  test('黑边虚化有背景层，且 Video 黑底让出透出虚化', () {
    expect(source, contains('_LetterboxBlurBackdrop(controller: _controller)'));
    expect(
      source,
      contains('fill: _letterboxBlur ? Colors.transparent : Colors.black'),
    );
  });
}
