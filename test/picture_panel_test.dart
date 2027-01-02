import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/core/theme.dart';
import 'package:lai_cui_ba/services/picture.dart';
import 'package:lai_cui_ba/ui/widgets/picture_panel.dart';

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(
    backgroundColor: Colors.black,
    body: Center(child: child),
  ),
);

Future<void> _pump(WidgetTester tester, Widget child) async {
  // 面板内容比默认 800×600 测试窗口高，放大到桌面尺寸免得底部开关被滚出可视区。
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_wrap(child));
}

void main() {
  setUp(() => LcbColors.applyTheme());
  tearDown(() => LcbColors.applyTheme());

  testWidgets('对齐原版：标题、五个调节量、预设、两个开关与底部说明都在', (tester) async {
    await _pump(
      tester,
      const PicturePanel(
        adjust: PictureAdjust.none,
        onAdjust: _noop,
        onClose: _noopClose,
      ),
    );

    expect(find.text('画面调节'), findsOneWidget);
    for (final label in ['亮度', '对比度', '饱和度', '色相', '伽马']) {
      expect(find.text(label), findsOneWidget, reason: '缺少调节项 $label');
    }
    // 五个滑块原始值都按百分比显示。
    expect(find.text('0%'), findsNWidgets(5));
    for (final p in PicturePreset.builtIns) {
      expect(
        find.byKey(Key('picture-preset-${p.name}')),
        findsOneWidget,
        reason: '缺少预设 ${p.name}',
      );
    }
    expect(find.text('＋ 存为预设'), findsOneWidget);
    expect(find.text('Anime4K 增强'), findsOneWidget);
    expect(find.text('Anime4K CNN x2 着色器，仅 MPV 内核'), findsOneWidget);
    expect(find.text('黑边虚化'), findsOneWidget);
    expect(find.text('画面和屏幕比例不同时，用模糊的画面填满黑边（MPV / MDK）'), findsOneWidget);
    expect(find.text('0% 是原始画面；这里的亮度和屏幕亮度分开'), findsOneWidget);
    expect(find.text('恢复原始'), findsOneWidget);
    expect(find.byKey(const Key('picture-panel-close')), findsOneWidget);
    expect(find.text('长按预设可删除'), findsNothing);
    // 比例已经拆到「比例」按钮下，这里不该再出现。
    expect(find.text('画面比例'), findsNothing);
    for (final m in AspectMode.values) {
      expect(find.text(m.label), findsNothing);
    }
  });

  testWidgets('点内置预设套用对应数值，且不自动关面板', (tester) async {
    PictureAdjust? next;
    var closed = 0;
    await _pump(
      tester,
      PicturePanel(
        adjust: PictureAdjust.none,
        onAdjust: (a) => next = a,
        onClose: () => closed++,
      ),
    );

    await tester.tap(find.byKey(const Key('picture-preset-臻彩')));
    expect(
      next,
      const PictureAdjust(brightness: 1, contrast: 12, saturation: 26),
    );
    await tester.tap(find.byKey(const Key('picture-preset-自然')));
    expect(next, const PictureAdjust(contrast: 2, saturation: 2));
    await tester.tap(find.byKey(const Key('picture-preset-动漫')));
    expect(
      next,
      const PictureAdjust(brightness: 2, contrast: 10, saturation: 24),
    );
    expect(closed, 0, reason: '点预设不应自动关面板');

    await tester.tap(find.byKey(const Key('picture-panel-close')));
    expect(closed, 1);
  });

  testWidgets('当前值与某个预设一致时该预设高亮，恢复原始在底部说明右侧', (tester) async {
    await _pump(
      tester,
      const PicturePanel(
        adjust: PictureAdjust(contrast: 2, saturation: 2),
        onAdjust: _noop,
        onClose: _noopClose,
      ),
    );

    // 高亮用主题色实心；未选中的是半透明白底。
    Color? decorationColor(String name) {
      final containers = tester.widgetList<Container>(
        find.descendant(
          of: find.byKey(Key('picture-preset-$name')),
          matching: find.byType(Container),
        ),
      );
      for (final c in containers) {
        final d = c.decoration;
        if (d is BoxDecoration && d.color != null) return d.color;
      }
      return null;
    }

    expect(decorationColor('自然'), LcbColors.primary);
    expect(decorationColor('臻彩'), isNot(LcbColors.primary));
    expect(decorationColor('动漫'), isNot(LcbColors.primary));

    // 恢复原始只在底部出现一次，位于底部说明右侧、第一排预设下方。
    final saveRect = tester.getRect(find.byKey(const Key('picture-preset-save')));
    final hintRect = tester.getRect(
      find.text('0% 是原始画面；这里的亮度和屏幕亮度分开'),
    );
    final resetRect = tester.getRect(find.byKey(const Key('picture-reset')));
    expect(resetRect.top, greaterThan(saveRect.bottom));
    expect(resetRect.left, greaterThanOrEqualTo(hintRect.right));
    expect(resetRect.top, lessThan(hintRect.bottom));
    expect(resetRect.bottom, greaterThan(hintRect.top));

    // 按钮样式：与预设胶囊同高同圆角，带描边而非裸文字。
    final resetDecoration = tester
        .widgetList<Container>(
          find.descendant(
            of: find.byKey(const Key('picture-reset')),
            matching: find.byType(Container),
          ),
        )
        .map((c) => c.decoration)
        .whereType<BoxDecoration>()
        .firstWhere((d) => d.border != null);
    expect(resetRect.height, 28);
    expect(resetDecoration.borderRadius, BorderRadius.circular(8));
    expect(resetDecoration.border, isA<Border>());
  });

  testWidgets('拖亮度滑块上报新值，其余不变', (tester) async {
    PictureAdjust? next;
    await _pump(
      tester,
      PicturePanel(
        adjust: PictureAdjust.none,
        onAdjust: (a) => next = a,
        onClose: _noopClose,
      ),
    );

    await tester.drag(
      find.byKey(const Key('picture-slider-brightness')),
      const Offset(60, 0),
    );
    await tester.pump();

    expect(next, isNotNull);
    expect(next!.brightness, isNot(0));
    expect(next!.contrast, 0);
    expect(next!.saturation, 0);
    expect(next!.hue, 0);
    expect(next!.gamma, 0);
  });

  testWidgets('非原始值时点「恢复原始」回到全 0；原始值时不响应', (tester) async {
    PictureAdjust? next;
    await _pump(
      tester,
      PicturePanel(
        adjust: const PictureAdjust(contrast: 12),
        onAdjust: (a) => next = a,
        onClose: _noopClose,
      ),
    );
    await tester.tap(find.byKey(const Key('picture-reset')));
    expect(next, PictureAdjust.none);

    var taps = 0;
    await _pump(
      tester,
      PicturePanel(
        adjust: PictureAdjust.none,
        onAdjust: (_) => taps++,
        onClose: _noopClose,
      ),
    );
    await tester.tap(find.byKey(const Key('picture-reset')));
    expect(taps, 0);
  });

  testWidgets('两个效果开关分别上报 Anime4K 与黑边虚化', (tester) async {
    bool? anime;
    bool? blur;
    await _pump(
      tester,
      PicturePanel(
        adjust: PictureAdjust.none,
        onAdjust: _noop,
        onClose: _noopClose,
        anime4k: false,
        onAnime4k: (v) => anime = v,
        letterboxBlur: true,
        onLetterboxBlur: (v) => blur = v,
      ),
    );

    final switches = find.byType(CupertinoSwitch);
    expect(switches, findsNWidgets(2));
    await tester.tap(switches.at(0));
    expect(anime, isTrue);
    await tester.tap(switches.at(1));
    expect(blur, isFalse);
  });

  testWidgets('＋ 存为预设：输入名字保存当前数值，留空记作「未命名」', (tester) async {
    List<PicturePreset>? saved;
    await _pump(
      tester,
      PicturePanel(
        adjust: const PictureAdjust(contrast: 9, saturation: 8),
        onAdjust: _noop,
        onClose: _noopClose,
        onPresetsChanged: (list) => saved = list,
      ),
    );

    await tester.tap(find.byKey(const Key('picture-preset-save')));
    await tester.pumpAndSettle();
    expect(find.text('保存为预设'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('picture-preset-name')), '夜间');
    await tester.tap(find.byKey(const Key('picture-preset-save-confirm')));
    await tester.pumpAndSettle();

    expect(saved, const [
      PicturePreset(
        name: '夜间',
        adjust: PictureAdjust(contrast: 9, saturation: 8),
      ),
    ]);
    expect(find.text('已保存预设“夜间”'), findsOneWidget);

    await tester.tap(find.byKey(const Key('picture-preset-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('picture-preset-save-confirm')));
    await tester.pumpAndSettle();
    expect(saved, const [
      PicturePreset(
        name: '未命名',
        adjust: PictureAdjust(contrast: 9, saturation: 8),
      ),
    ]);
  });

  testWidgets('长按自定义预设确认后删除，内置预设不可删', (tester) async {
    List<PicturePreset>? saved;
    const custom = PicturePreset(
      name: '夜间',
      adjust: PictureAdjust(contrast: 9),
    );
    await _pump(
      tester,
      PicturePanel(
        adjust: PictureAdjust.none,
        onAdjust: _noop,
        onClose: _noopClose,
        presets: const [custom],
        onPresetsChanged: (list) => saved = list,
      ),
    );
    expect(find.text('长按预设可删除'), findsOneWidget);
    expect(find.byKey(const Key('picture-preset-夜间')), findsOneWidget);

    await tester.longPress(find.byKey(const Key('picture-preset-夜间')));
    await tester.pumpAndSettle();
    expect(find.text('删除预设“夜间”？'), findsOneWidget);
    await tester.tap(find.byKey(const Key('picture-preset-delete-confirm')));
    await tester.pumpAndSettle();
    expect(saved, isEmpty);

    // 内置预设长按不弹删除确认框。
    await tester.longPress(find.byKey(const Key('picture-preset-自然')));
    await tester.pumpAndSettle();
    expect(find.textContaining('删除预设'), findsNothing);
  });
}

void _noop(PictureAdjust _) {}
void _noopClose() {}
