import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/models/models.dart';
import 'package:lai_cui_ba/ui/widgets/danmaku_panel.dart';

void main() {
  testWidgets('弹幕面板按原版排布：标题、开关、滑块与关闭钮', (tester) async {
    var toggled = 0;
    var closed = 0;
    var top = false;
    var bottom = false;
    var autoMatch = true;
    var preferBuiltin = true;
    var picked = 0;
    var style = const DanmakuStyle();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, setState) => DanmakuPanel(
                on: false,
                onToggle: () => toggled++,
                blockTop: top,
                onBlockTop: (v) => setState(() => top = v),
                blockBottom: bottom,
                onBlockBottom: (v) => setState(() => bottom = v),
                style: style,
                onStyle: (s) => setState(() => style = s),
                autoMatch: autoMatch,
                onAutoMatch: (v) => setState(() => autoMatch = v),
                preferBuiltin: preferBuiltin,
                onPreferBuiltin: (v) => setState(() => preferBuiltin = v),
                pickSubtitle: '未配置弹幕源，可在 设置 › 弹幕源 中添加',
                pickBusy: false,
                onPick: () => picked++,
                onClose: () => closed++,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('弹幕'), findsOneWidget);
    expect(find.text('显示弹幕'), findsOneWidget);
    expect(find.text('选择弹幕'), findsOneWidget);
    expect(find.textContaining('未配置弹幕源'), findsOneWidget);
    expect(find.text('自动匹配弹幕'), findsOneWidget);
    expect(find.text('优先用视频自带的弹幕'), findsOneWidget);
    expect(
      find.text('源或平台自带弹幕时先用它，没有再用软件的弹幕源；关掉则反过来'),
      findsOneWidget,
    );
    expect(find.text('覆盖整个屏幕（含黑边）'), findsOneWidget);
    expect(find.text('炫彩弹幕'), findsOneWidget);
    expect(
      find.text('把一部分白色弹幕换成彩色和渐变描边，对之后出现的弹幕生效'),
      findsOneWidget,
    );
    for (final label in ['不透明度', '字号', '粗细', '描边', '显示区域', '滚动时长']) {
      expect(find.text(label), findsOneWidget, reason: '弹幕面板缺少 $label');
    }
    expect(find.text('80%'), findsOneWidget);
    expect(find.text('16'), findsOneWidget);
    expect(find.text('中等'), findsOneWidget);
    expect(find.text('1.2'), findsOneWidget);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('10秒'), findsOneWidget);
    expect(find.text('屏蔽顶部弹幕'), findsOneWidget);
    expect(find.text('屏蔽底部弹幕'), findsOneWidget);
    // 原版面板在「屏蔽顶部弹幕」前没有分组标题。
    expect(find.text('屏蔽区域'), findsNothing);

    Future<void> tapVisible(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pump();
    }

    Future<void> tapSwitch(String key) => tapVisible(
      find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byType(CupertinoSwitch),
      ),
    );

    await tapSwitch('danmaku_switch_display');
    expect(toggled, 1);
    await tapSwitch('danmaku_switch_auto');
    expect(autoMatch, isFalse);
    await tapSwitch('danmaku_switch_prefer_builtin');
    expect(preferBuiltin, isFalse);
    await tapSwitch('danmaku_switch_full_screen');
    expect(style.coverFullScreen, isTrue);
    await tapSwitch('danmaku_switch_colorful');
    expect(style.colorful, isTrue);
    await tapSwitch('danmaku_switch_block_top');
    expect(top, isTrue);
    await tapSwitch('danmaku_switch_block_bottom');
    expect(bottom, isTrue);

    // 选择弹幕入口行可点，且悬浮底色固定深色面板用的低透明白，不能跟着
    // 浅色主题的 hoverColor 变成近白底，否则白字看不见。
    final entryInk = tester.widget<InkWell>(
      find.ancestor(of: find.text('选择弹幕'), matching: find.byType(InkWell)),
    );
    expect(
      entryInk.overlayColor?.resolve({WidgetState.hovered}),
      const Color(0x14FFFFFF),
    );
    await tapVisible(find.text('选择弹幕'));
    expect(picked, 1);

    // 粗细是滑块：拨到最右变成「粗」，最左变成「细」。
    final weightSlider = tester.widget<Slider>(
      find.descendant(
        of: find.byKey(const Key('danmaku_slider_weight')),
        matching: find.byType(Slider),
      ),
    );
    weightSlider.onChanged!(2);
    await tester.pump();
    expect(style.fontWeight, 2);
    expect(find.text('粗'), findsOneWidget);
    weightSlider.onChanged!(0);
    await tester.pump();
    expect(style.fontWeight, 0);
    expect(find.text('细'), findsOneWidget);

    // 标题栏关闭钮。
    await tester.ensureVisible(find.byKey(const Key('danmaku_panel_close')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('danmaku_panel_close')));
    await tester.pump();
    expect(closed, 1);
  });

  testWidgets('1360×851 桌面窗口里弹幕面板完整显示且不溢出', (tester) async {
    tester.view.physicalSize = const Size(1360, 851);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.black,
          body: Center(
            child: DanmakuPanel(
              on: true,
              onToggle: () {},
              blockTop: false,
              onBlockTop: (_) {},
              blockBottom: true,
              onBlockBottom: (_) {},
              style: const DanmakuStyle(),
              onStyle: (_) {},
              autoMatch: true,
              onAutoMatch: (_) {},
              preferBuiltin: true,
              onPreferBuiltin: (_) {},
              pickSubtitle: '正在加载弹幕…',
              pickBusy: true,
              onPick: () {},
              onClose: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    final size = tester.getSize(find.byType(DanmakuPanel));
    expect(size.width, 400);
    // 15 行要能在一屏里放下，不出现滚动截断。
    expect(size.height, lessThanOrEqualTo(779));
    expect(find.text('屏蔽底部弹幕'), findsOneWidget);
  });
}
