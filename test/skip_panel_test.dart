import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/core/theme.dart';
import 'package:lai_cui_ba/services/skip_rule.dart';
import 'package:lai_cui_ba/ui/widgets/player_panel_chrome.dart';
import 'package:lai_cui_ba/ui/widgets/skip_panel.dart';

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(backgroundColor: Colors.black, body: Center(child: child)),
);

String _fieldText(WidgetTester tester, String key) =>
    tester.widget<TextField>(find.byKey(Key(key))).controller!.text;

/// The panel is the only place a per-work intro can be set, so these cover what
/// it says and what a step / typed value hands back — not just that it renders.
void main() {
  const global = SkipRule(
    intro: Duration(seconds: 90),
    outro: Duration(seconds: 60),
  );

  testWidgets('跟随全局时显示全局秒数，点 + 以 5 秒步长写本剧覆盖', (tester) async {
    SkipOverride? picked;
    await tester.pumpWidget(
      _wrap(
        SkipPanel(
          global: global,
          own: SkipOverride.none,
          effective: global,
          onPicked: (o) => picked = o,
          onClose: () {},
        ),
      ),
    );

    expect(find.text('本剧片头片尾'), findsOneWidget);
    expect(find.text('当前生效：片头 90 秒 · 片尾 60 秒'), findsOneWidget);
    expect(_fieldText(tester, 'skip_intro_field'), '90');
    expect(_fieldText(tester, 'skip_outro_field'), '60');

    // 片头 +5：只覆盖片头，片尾继续跟随全局。
    await tester.tap(find.byKey(const Key('skip_intro_plus')));
    await tester.pump();
    expect(picked, const SkipOverride(introMs: 95000));
  });

  testWidgets('片尾的 − 改的是片尾，步长同样是 5 秒', (tester) async {
    SkipOverride? picked;
    await tester.pumpWidget(
      _wrap(
        SkipPanel(
          global: global,
          own: const SkipOverride(introMs: 30000),
          effective: const SkipRule(
            intro: Duration(seconds: 30),
            outro: Duration(seconds: 60),
          ),
          onPicked: (o) => picked = o,
          onClose: () {},
        ),
      ),
    );

    expect(_fieldText(tester, 'skip_intro_field'), '30');
    expect(_fieldText(tester, 'skip_outro_field'), '60');

    await tester.tap(find.byKey(const Key('skip_outro_minus')));
    await tester.pump();
    expect(picked?.outroMs, 55000);
    expect(picked?.introMs, 30000, reason: '改片尾不该动片头');
  });

  testWidgets('输入框可以直接键入秒数并回车提交', (tester) async {
    SkipOverride? picked;
    await tester.pumpWidget(
      _wrap(
        SkipPanel(
          global: global,
          own: SkipOverride.none,
          effective: global,
          onPicked: (o) => picked = o,
          onClose: () {},
        ),
      ),
    );

    await tester.enterText(find.byKey(const Key('skip_intro_field')), '45');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(picked, const SkipOverride(introMs: 45000));
  });

  testWidgets('输入 0 表示本剧关掉这一项，而不是跟随全局', (tester) async {
    SkipOverride? picked;
    await tester.pumpWidget(
      _wrap(
        SkipPanel(
          global: global,
          own: const SkipOverride(introMs: 30000),
          effective: const SkipRule(
            intro: Duration(seconds: 30),
            outro: Duration(seconds: 60),
          ),
          onPicked: (o) => picked = o,
          onClose: () {},
        ),
      ),
    );

    await tester.enterText(find.byKey(const Key('skip_intro_field')), '0');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(picked, const SkipOverride(introMs: 0));
  });

  testWidgets('输入超过 900 按 900 保存，空值或没变化不写覆盖', (tester) async {
    SkipOverride? picked;
    await tester.pumpWidget(
      _wrap(
        SkipPanel(
          global: global,
          own: SkipOverride.none,
          effective: global,
          onPicked: (o) => picked = o,
          onClose: () {},
        ),
      ),
    );

    // 空值：不保存，输入框恢复显示当前生效值。
    await tester.enterText(find.byKey(const Key('skip_intro_field')), '');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(picked, isNull);
    expect(_fieldText(tester, 'skip_intro_field'), '90');

    // 键入和跟随全局相同的值：不凭空生成本剧覆盖。
    await tester.enterText(find.byKey(const Key('skip_intro_field')), '90');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(picked, isNull);

    // 超过上限：按 900 秒保存。
    await tester.enterText(find.byKey(const Key('skip_intro_field')), '999');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(picked, const SkipOverride(introMs: 900000));
  });

  testWidgets('每个字段都能单独回到跟随全局，另一半保留', (tester) async {
    SkipOverride? picked;
    await tester.pumpWidget(
      _wrap(
        SkipPanel(
          global: global,
          own: const SkipOverride(introMs: 30000, outroMs: 120000),
          effective: const SkipRule(
            intro: Duration(seconds: 30),
            outro: Duration(seconds: 120),
          ),
          onPicked: (o) => picked = o,
          onClose: () {},
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('skip_intro_follow')));
    await tester.pump();

    expect(picked?.introMs, isNull, reason: '片头回到跟随全局');
    expect(picked?.outroMs, 120000, reason: '片尾的自定义不该被一起清掉');
  });

  testWidgets('清除本剧设置只在有覆盖时可见，但高度始终预留不跳动', (tester) async {
    SkipOverride? picked;
    await tester.pumpWidget(
      _wrap(
        SkipPanel(
          global: global,
          own: SkipOverride.none,
          effective: global,
          onPicked: (o) => picked = o,
          onClose: () {},
        ),
      ),
    );
    final clearRow = find.byKey(const Key('skip_clear_row'));
    final visibility = find.ancestor(
      of: find.text('清除本剧设置'),
      matching: find.byType(Visibility),
    );
    final emptyHeight = tester
        .getSize(find.byKey(const Key('skip_panel_root')))
        .height;
    expect(tester.getSize(clearRow).height, 46);
    expect(tester.widget<Visibility>(visibility).visible, isFalse);
    // 未设置本剧覆盖时点它不应触发清除回调。
    await tester.tap(find.text('清除本剧设置'), warnIfMissed: false);
    await tester.pump();
    expect(picked, isNull);

    await tester.pumpWidget(
      _wrap(
        SkipPanel(
          global: global,
          own: const SkipOverride(introMs: 15000),
          effective: const SkipRule(
            intro: Duration(seconds: 15),
            outro: Duration(seconds: 60),
          ),
          onPicked: (o) => picked = o,
          onClose: () {},
        ),
      ),
    );
    expect(find.text('当前生效：片头 15 秒 · 片尾 60 秒'), findsOneWidget);
    expect(_fieldText(tester, 'skip_intro_field'), '15');
    expect(tester.getSize(clearRow).height, 46);
    expect(
      tester.getSize(find.byKey(const Key('skip_panel_root'))).height,
      emptyHeight,
      reason: '本剧覆盖出现时清除行显隐切换，面板总高度不能变',
    );
    expect(tester.widget<Visibility>(visibility).visible, isTrue);
    await tester.tap(find.text('清除本剧设置'));
    await tester.pump();
    expect(picked, SkipOverride.none);
  });

  testWidgets('全局默认关闭时面板仍可设本剧，顶部只写最终生效值', (tester) async {
    SkipOverride? picked;
    await tester.pumpWidget(
      _wrap(
        SkipPanel(
          global: SkipRule.none,
          own: SkipOverride.none,
          effective: SkipRule.none,
          onPicked: (o) => picked = o,
          onClose: () {},
        ),
      ),
    );

    expect(find.text('当前生效：片头 不跳 · 片尾 不跳'), findsOneWidget);
    expect(find.textContaining('全局默认已关闭'), findsNothing);
    expect(_fieldText(tester, 'skip_intro_field'), '0');

    await tester.tap(find.byKey(const Key('skip_intro_plus')));
    await tester.pump();
    expect(picked, const SkipOverride(introMs: 5000));
  });

  testWidgets('直播整块只读并说明原因', (tester) async {
    SkipOverride? picked;
    await tester.pumpWidget(
      _wrap(
        SkipPanel(
          global: global,
          own: const SkipOverride(introMs: 30000),
          effective: const SkipRule(intro: Duration(seconds: 30)),
          live: true,
          onPicked: (o) => picked = o,
          onClose: () {},
        ),
      ),
    );

    expect(find.text('直播不支持跳过片头片尾'), findsOneWidget);
    expect(tester.widget<TextField>(find.byKey(const Key('skip_intro_field'))).enabled, isFalse);
    await tester.tap(
      find.byKey(const Key('skip_intro_plus')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(picked, isNull);
    await tester.tap(
      find.byKey(const Key('skip_intro_follow')),
      warnIfMissed: false,
    );
    await tester.pump();
    expect(picked, isNull);
    await tester.tap(find.text('清除本剧设置'), warnIfMissed: false);
    await tester.pump();
    expect(picked, isNull);
  });

  testWidgets('高亮的是实际生效的值', (tester) async {
    await tester.pumpWidget(
      _wrap(
        SkipPanel(
          global: const SkipRule(intro: Duration(seconds: 90)),
          own: const SkipOverride(introMs: 45000),
          effective: const SkipRule(intro: Duration(seconds: 45)),
          onPicked: (_) {},
          onClose: () {},
        ),
      ),
    );

    // 45 秒不在 5 秒步长上：状态行与输入框都如实写出来，而不是装作 45→50。
    expect(find.text('当前生效：片头 45 秒 · 片尾 不跳'), findsOneWidget);
    expect(_fieldText(tester, 'skip_intro_field'), '45');
  });

  testWidgets('与弹幕设置面板共用通用外壳和标题栏，圆形关闭钮可点', (tester) async {
    var closed = 0;
    await tester.pumpWidget(
      _wrap(
        SkipPanel(
          global: global,
          own: SkipOverride.none,
          effective: global,
          onPicked: (_) {},
          onClose: () => closed++,
        ),
      ),
    );
    expect(find.byType(PlayerPanelShell), findsOneWidget);
    expect(find.byType(PlayerPanelHeader), findsOneWidget);
    expect(tester.getSize(find.byKey(const Key('skip_panel_root'))).width, 400);

    await tester.tap(find.byKey(const Key('skip_panel_close')));
    await tester.pump();
    expect(closed, 1);
  });

  testWidgets('面板在 400 宽度内不溢出', (tester) async {
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 400,
          child: SkipPanel(
            global: global,
            own: const SkipOverride(introMs: 30000, outroMs: 0),
            effective: const SkipRule(intro: Duration(seconds: 30)),
            onPicked: (_) {},
            onClose: () {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('输入框与 ± 按钮同高，鼠标悬停不继承浅色主题 hoverColor 变白底', (
    tester,
  ) async {
    // 用真实主题（浅色主题的 ThemeData.hoverColor 是近白色），复现深色浮层里
    // InputDecorator 把 hoverColor 混进 fillColor 导致白底白字的问题。
    await tester.pumpWidget(
      MaterialApp(
        theme: buildBclTheme(themeMode: 'light'),
        home: Scaffold(
          backgroundColor: Colors.black,
          body: Center(
            child: SkipPanel(
              global: global,
              own: SkipOverride.none,
              effective: global,
              onPicked: (_) {},
              onClose: () {},
            ),
          ),
        ),
      ),
    );

    final fieldBox = find.byKey(const Key('skip_intro_field_box'));
    final minus = find.byKey(const Key('skip_intro_minus'));
    final plus = find.byKey(const Key('skip_intro_plus'));
    final fieldSize = tester.getSize(fieldBox);
    expect(fieldSize.height, 28);
    expect(fieldSize.height, tester.getSize(minus).height);
    expect(fieldSize.height, tester.getSize(plus).height);

    // 不再用 InputDecoration(filled: true)，否则 hoverColor 会刷成白底。
    final textField = tester.widget<TextField>(
      find.byKey(const Key('skip_intro_field')),
    );
    expect(textField.decoration?.filled ?? false, isFalse);

    final gesture = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
    );
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(fieldBox));
    await tester.pump();

    final box = tester.widget<Container>(fieldBox);
    final color = (box.decoration as BoxDecoration).color!;
    // 悬停只叠一层 12% 白（0x1FFFFFFF），仍是深色底，白字看得清。
    expect(color, const Color(0x1FFFFFFF));
    expect(color.a, lessThan(0.3));
  });
}
