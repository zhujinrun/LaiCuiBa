import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/models/models.dart';
import 'package:lai_cui_ba/ui/widgets/danmaku_panel.dart';

void main() {
  testWidgets('弹幕图标打开的是设置面板，不是一键开关', (tester) async {
    var toggled = 0;
    var top = false;
    var bottom = false;
    var autoMatch = true;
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
                hasSource: true,
                autoMatch: autoMatch,
                onAutoMatch: (v) => setState(() => autoMatch = v),
                pickSubtitle: '未配置弹幕源，可在 设置 - 弹幕源 中添加',
                pickBusy: false,
                onPick: () => picked++,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('显示弹幕'), findsOneWidget);
    expect(find.text('选择弹幕'), findsOneWidget);
    expect(find.textContaining('未配置弹幕源'), findsOneWidget);
    expect(find.text('自动匹配弹幕'), findsOneWidget);
    // 样式项按原版补齐：不透明度 / 字号 / 粗细 / 描边 / 显示区域 / 滚动时长。
    for (final label in ['不透明度', '字号', '粗细', '描边', '显示区域', '滚动时长']) {
      expect(find.text(label), findsOneWidget, reason: '弹幕面板缺少 $label');
    }
    expect(find.text('中等'), findsOneWidget);
    expect(find.text('屏蔽顶部弹幕'), findsOneWidget);
    expect(find.text('屏蔽底部弹幕'), findsOneWidget);

    // 面板比 600 高的默认测试窗口长，点之前先把目标滚进可视区。
    Future<void> tapVisible(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pump();
    }

    // 开关顺序：显示弹幕、自动匹配弹幕、屏蔽顶部弹幕、屏蔽底部弹幕。
    await tapVisible(find.byType(Switch).at(0));
    expect(toggled, 1);
    await tapVisible(find.byType(Switch).at(1));
    expect(autoMatch, isFalse);
    await tapVisible(find.byType(Switch).at(2));
    expect(top, isTrue);
    await tapVisible(find.byType(Switch).at(3));
    expect(bottom, isTrue);

    // 选择弹幕入口行可点。
    await tapVisible(find.text('选择弹幕'));
    expect(picked, 1);

    // 粗细点击循环：中等 → 粗 → 细。
    await tapVisible(find.text('粗细'));
    expect(style.fontWeight, 2);
    expect(find.text('粗'), findsOneWidget);
    await tapVisible(find.text('粗细'));
    expect(style.fontWeight, 0);
    expect(find.text('细'), findsOneWidget);
  });
}
