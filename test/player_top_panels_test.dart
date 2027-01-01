import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/ui/widgets/comments_dialog.dart';
import 'package:lai_cui_ba/ui/widgets/kernel_dialog.dart';
import 'package:lai_cui_ba/ui/widgets/kernel_panel.dart';
import 'package:lai_cui_ba/ui/widgets/player_panel_chrome.dart';

Widget _host(VoidCallback onTap) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: ElevatedButton(onPressed: onTap, child: const Text('open')),
    ),
  ),
);

void main() {
  testWidgets('播放内核面板复用 PlayerPanelShell 并按原版列出 MPV / ExoPlayer / MDK', (
    tester,
  ) async {
    final picked = <String>[];
    var closed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: KernelPanel(onPick: picked.add, onClose: () => closed++),
          ),
        ),
      ),
    );

    expect(find.byType(PlayerPanelShell), findsOneWidget);
    expect(find.byType(PlayerPanelHeader), findsOneWidget);
    expect(find.text('播放内核'), findsOneWidget);
    expect(find.byKey(const Key('kernel_panel_close')), findsOneWidget);
    for (final label in ['MPV', 'ExoPlayer', 'MDK']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('兼容模式最广，支持 PGS / ASS 字幕'), findsOneWidget);
    expect(find.text('仅 Android / iOS 可用'), findsOneWidget);
    expect(find.text('libmdk，低开销并支持 FFmpeg 软解'), findsOneWidget);
    expect(find.textContaining('杜比 P5 出现紫绿画面'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);
    expect(tester.getSize(find.byType(PlayerPanelShell)).width, 400);

    await tester.tap(find.byKey(const ValueKey('kernel-option:exoplayer')));
    await tester.pump();
    expect(picked, ['exoplayer']);

    await tester.tap(find.byKey(const Key('kernel_panel_close')));
    await tester.pump();
    expect(closed, 1);
  });

  testWidgets('设置页默认播放内核弹框按 1.1.9 列出 MPV / MDK 且当前 MPV', (tester) async {
    await tester.pumpWidget(
      _host(() => showKernelDialog(tester.element(find.byType(Scaffold)))),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('默认播放内核'), findsOneWidget);
    expect(find.text('MPV'), findsOneWidget);
    expect(find.text('MDK'), findsOneWidget);
    expect(find.text('ExoPlayer'), findsNothing);
    expect(find.byIcon(Icons.check), findsOneWidget);

    await tester.tap(find.text('MDK'));
    await tester.pumpAndSettle();
    expect(find.text('MDK 内核尚未接入，当前仍用 MPV'), findsOneWidget);
  });

  testWidgets('评论抽屉只有原版外壳和诚实的空态', (tester) async {
    await tester.pumpWidget(
      _host(() => showCommentsDialog(tester.element(find.byType(Scaffold)))),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('评论'), findsOneWidget);
    expect(find.byKey(commentsDialogShellKey), findsOneWidget);
    expect(find.byKey(commentsDialogCloseKey), findsOneWidget);
    expect(find.text('Bangumi'), findsOneWidget);
    expect(find.text('豆瓣'), findsOneWidget);
    expect(find.text('热度'), findsOneWidget);
    expect(find.text('时间'), findsOneWidget);
    expect(find.text('还没有人评论'), findsOneWidget);
    expect(find.textContaining('读取评论不需要登录。'), findsOneWidget);
    expect(find.textContaining('查找作品'), findsNothing);
    expect(find.textContaining('不显示未经核实的内容'), findsNothing);
  });
}
