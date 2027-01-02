import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/core/theme.dart';
import 'package:lai_cui_ba/services/picture.dart';
import 'package:lai_cui_ba/services/player_orientation.dart';
import 'package:lai_cui_ba/ui/widgets/aspect_panel.dart';

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(
    backgroundColor: Colors.black,
    body: Center(child: child),
  ),
);

void main() {
  setUp(() => LcbColors.applyTheme());
  tearDown(() => LcbColors.applyTheme());

  testWidgets('列出九档画面比例与四档屏幕方向，显示当前档说明', (tester) async {
    await tester.pumpWidget(
      _wrap(
        AspectPanel(
          mode: AspectMode.fit,
          onMode: _noopMode,
          orientation: PlayerOrientationMode.auto,
          onOrientation: _noopOrientation,
          onClose: () {},
          videoWidth: 3840,
          videoHeight: 1608,
        ),
      ),
    );

    expect(find.text('画面比例'), findsOneWidget);
    expect(find.text('屏幕方向'), findsOneWidget);
    for (final m in AspectMode.values) {
      expect(find.text(m.label), findsOneWidget, reason: '缺少比例档 ${m.label}');
      expect(find.byKey(Key('aspect-chip-${m.slug}')), findsOneWidget);
    }
    for (final o in PlayerOrientationMode.values) {
      expect(find.text(o.label), findsOneWidget, reason: '缺少方向档 ${o.label}');
      expect(find.byKey(Key('orientation-chip-${o.slug}')), findsOneWidget);
    }
    expect(find.text(AspectMode.fit.description), findsOneWidget);
    expect(
      find.text('检测为横屏视频（3840×1608）；选横屏 / 竖屏会立即切换并锁定'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('aspect-panel-close')), findsOneWidget);
  });

  testWidgets('点比例档上报那一档，点关闭钮才关闭', (tester) async {
    AspectMode? picked;
    var closed = 0;
    await tester.pumpWidget(
      _wrap(
        AspectPanel(
          mode: AspectMode.fit,
          onMode: (m) => picked = m,
          orientation: PlayerOrientationMode.auto,
          onOrientation: _noopOrientation,
          onClose: () => closed++,
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('aspect-chip-ratio16x9')));
    expect(picked, AspectMode.ratio16x9);
    expect(closed, 0, reason: '点比例档不应自动关面板');

    await tester.tap(find.byKey(const Key('aspect-panel-close')));
    expect(closed, 1);
  });

  testWidgets('点屏幕方向档上报那一档', (tester) async {
    PlayerOrientationMode? picked;
    await tester.pumpWidget(
      _wrap(
        AspectPanel(
          mode: AspectMode.fit,
          onMode: _noopMode,
          orientation: PlayerOrientationMode.auto,
          onOrientation: (o) => picked = o,
          onClose: () {},
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('orientation-chip-landscape')));
    expect(picked, PlayerOrientationMode.landscape);
  });

  testWidgets('说明行随比例/方向档位变化', (tester) async {
    Future<void> pump({
      required AspectMode mode,
      required PlayerOrientationMode orientation,
      int? w,
      int? h,
    }) => tester.pumpWidget(
      _wrap(
        AspectPanel(
          mode: mode,
          onMode: _noopMode,
          orientation: orientation,
          onOrientation: _noopOrientation,
          onClose: () {},
          videoWidth: w,
          videoHeight: h,
        ),
      ),
    );

    await pump(mode: AspectMode.ratio4x3, orientation: PlayerOrientationMode.portrait);
    expect(find.text('强制使用 4:3 画面比例'), findsOneWidget);
    expect(find.text('切换为竖屏'), findsOneWidget);

    await pump(mode: AspectMode.fit, orientation: PlayerOrientationMode.landscape);
    expect(find.text('切换为横屏'), findsOneWidget);

    await pump(mode: AspectMode.fit, orientation: PlayerOrientationMode.followPhone);
    expect(find.text('手机转到哪画面就转到哪（系统开了方向锁定时不转）'), findsOneWidget);

    await pump(
      mode: AspectMode.fit,
      orientation: PlayerOrientationMode.auto,
      w: 1080,
      h: 1920,
    );
    expect(
      find.text('检测为竖屏视频（1080×1920）；选横屏 / 竖屏会立即切换并锁定'),
      findsOneWidget,
    );

    await pump(mode: AspectMode.fit, orientation: PlayerOrientationMode.auto);
    expect(find.text('检测到视频方向后自动切换横竖屏'), findsOneWidget);
  });
}

void _noopMode(AspectMode _) {}
void _noopOrientation(PlayerOrientationMode _) {}
