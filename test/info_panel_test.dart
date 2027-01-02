import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/ui/widgets/info_panel.dart';
import 'package:lai_cui_ba/ui/widgets/player_panel_chrome.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: child))));
}

void main() {
  testWidgets('信息显示面板按原版居中列出六行、迷你进度条、说明与关闭钮',
      (tester) async {
    await _pump(
      tester,
      InfoPanel(
        positions: const {},
        onChanged: (_) {},
        miniProgress: false,
        onMiniProgress: (_) {},
        onClose: () {},
      ),
    );

    expect(find.byType(PlayerPanelShell), findsOneWidget);
    expect(find.text('信息显示'), findsOneWidget);
    expect(find.byKey(const Key('info-panel-close')), findsOneWidget);
    for (final label in [
      '电量',
      '当前时间',
      '视频帧率',
      '分辨率',
      '播放进度',
      '网速',
      '迷你进度条',
    ]) {
      expect(find.text(label), findsOneWidget, reason: '缺了「$label」');
    }
    for (final spot in ['关', '左上', '右上', '左下', '右下']) {
      expect(find.text(spot), findsWidgets);
    }
    expect(
      find.text(
        '选中的信息常驻在画面角落，不随操作菜单隐藏。帧率需要 MPV 或 MDK 内核，'
        'ExoPlayer 下显示 --。迷你进度条是画面最底下一条线：蓝色已播放、浅蓝已缓冲，'
        '详情页小窗、全屏和系统悬浮小窗都会显示。',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('不编造数据'), findsNothing);
  });

  testWidgets('点击位置胶囊上报对应项，迷你进度条独立切换', (tester) async {
    Map<String, String> saved = {};
    bool? mini;
    await _pump(
      tester,
      InfoPanel(
        positions: const {'battery': 'topLeft'},
        onChanged: (v) => saved = v,
        miniProgress: false,
        onMiniProgress: (v) => mini = v,
        onClose: () {},
      ),
    );

    await tester.tap(find.text('右下').first);
    expect(saved['battery'], 'bottomRight');

    await tester.tap(find.text('开'));
    expect(mini, isTrue);
    await tester.tap(find.text('关').last);
    expect(mini, isFalse);
  });

  testWidgets('胶囊右对齐且与迷你进度条一行同宽，关闭钮触发回调', (tester) async {
    var closed = 0;
    await _pump(
      tester,
      InfoPanel(
        positions: const {},
        onChanged: (_) {},
        miniProgress: false,
        onMiniProgress: (_) {},
        onClose: () => closed++,
      ),
    );

    Rect chipRect(String label, int occurrence) {
      final text = find.text(label);
      expect(tester.widgetList<Text>(text).length, greaterThan(occurrence));
      final container = find.ancestor(
        of: text.at(occurrence),
        matching: find.byType(Container),
      );
      return tester.getRect(container.first);
    }

    final firstOff = chipRect('关', 0);
    final lastSpot = chipRect('右下', 0);
    final miniOff = chipRect('关', 6);
    final miniOn = chipRect('开', 0);
    // 五档胶囊右边缘与迷你进度条「开」的右边缘对齐，且迷你行靠右。
    expect(miniOn.right, closeTo(lastSpot.right, 1));
    expect(miniOff.right, lessThan(miniOn.left));
    expect(firstOff.height, 24);
    expect(lastSpot.width, 38);

    await tester.tap(find.byKey(const Key('info-panel-close')));
    expect(closed, 1);
  });
}
