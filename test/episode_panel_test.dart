import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/services/track_choice.dart';
import 'package:lai_cui_ba/ui/widgets/episode_panel.dart';
import 'package:lai_cui_ba/ui/widgets/player_panel_chrome.dart';
import 'package:lai_cui_ba/ui/widgets/track_panel.dart';

Future<void> _wide(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1920, 1040);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('列出每一集，标题写着总集数', (tester) async {
    await _wide(tester);
    await tester.pumpWidget(
      _wrap(
        EpisodePanel(
          episodes: [for (var i = 1; i <= 12; i++) '第$i集'],
          currentIndex: 0,
          onPick: (_) {},
        ),
      ),
    );

    expect(find.text('选集'), findsOneWidget);
    expect(find.text('共 12 集'), findsOneWidget);
    expect(find.text('第1集'), findsOneWidget);
    expect(find.text('第12集'), findsOneWidget);
  });

  testWidgets('点哪一集就报哪一个下标，点正在播的那集不发生任何事', (tester) async {
    await _wide(tester);
    final picked = <int>[];
    await tester.pumpWidget(
      _wrap(
        EpisodePanel(
          episodes: [for (var i = 1; i <= 6; i++) '第$i集'],
          currentIndex: 2,
          onPick: picked.add,
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('episode-chip-2')));
    await tester.pump();
    expect(picked, isEmpty);

    await tester.tap(find.byKey(const ValueKey('episode-chip-4')));
    await tester.pump();
    expect(picked, [4]);
  });

  testWidgets('没有集号的作品用下标兜底，长名字省略中间保留首尾', (tester) async {
    await _wide(tester);
    await tester.pumpWidget(
      _wrap(
        EpisodePanel(
          episodes: const ['', '第十二集：一个特别特别长的标题'],
          currentIndex: -1,
          onPick: (_) {},
        ),
      ),
    );

    expect(find.text('1'), findsOneWidget);
    // 超过 14 字时省略中间：保留开头「第十二集：一个」和结尾「特别长的标题」，
    // 比只砍尾部更能认出是哪一集，也不会顶破 64 宽的格子。
    expect(find.text('第十二集：一个…特别长的标题'), findsOneWidget);
  });

  testWidgets('选集抽屉能搜索并能倒序', (tester) async {
    await _wide(tester);
    await tester.pumpWidget(
      _wrap(
        EpisodePanel(
          episodes: [for (var i = 1; i <= 12; i++) '第$i集'],
          currentIndex: 0,
          onPick: (_) {},
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '第3');
    await tester.pumpAndSettle();
    expect(find.text('第3集'), findsOneWidget);
    expect(find.text('第4集'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('episode-sort-toggle')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('第12集')).dy,
      lessThan(tester.getTopLeft(find.text('第11集')).dy),
      reason: '点排序图标后按倒序展示',
    );
  });

  testWidgets('剧集与线路拆成两个页签，点「线路」显示线路并隐藏剧集', (tester) async {
    await _wide(tester);
    final picked = <int>[];
    await tester.pumpWidget(
      _wrap(
        EpisodePanel(
          episodes: const ['第1集', '第2集', '第3集'],
          currentIndex: 0,
          onPick: (_) {},
          tracks: TrackSections(
            choices: const TrackChoices(),
            lines: const ['线路一', '线路二'],
            lineIndex: 0,
            onLine: picked.add,
          ),
        ),
      ),
    );

    expect(find.byType(PlayerDrawerTabs), findsOneWidget);
    expect(find.text('剧集'), findsOneWidget);
    expect(find.text('线路'), findsOneWidget);
    expect(find.text('选集'), findsOneWidget);
    expect(find.text('共 3 集'), findsOneWidget);
    expect(find.byKey(const ValueKey('episode-chip-0')), findsOneWidget);
    expect(find.text('线路一'), findsNothing);
    final episodeCard = tester.getRect(
      find.byKey(const ValueKey('episode-chip-0')),
    );

    await tester.tap(find.text('线路'));
    await tester.pumpAndSettle();
    expect(find.text('线路一'), findsOneWidget);
    expect(find.byKey(const ValueKey('episode-chip-0')), findsNothing);
    final lineCard = tester.getRect(find.byType(PlayerChoiceCard).first);
    expect(lineCard.left, episodeCard.left);
    expect(lineCard.right, episodeCard.right);
    expect(find.text('共 3 集'), findsNothing);

    await tester.tap(find.text('线路二'));
    await tester.pump();
    expect(picked, [1]);

    await tester.tap(find.text('剧集'));
    await tester.pumpAndSettle();
    expect(find.text('线路一'), findsNothing);
    expect(find.byKey(const ValueKey('episode-chip-0')), findsOneWidget);
  });

  testWidgets('切线路重开时默认落在线路页签，不用再点一次', (tester) async {
    await _wide(tester);
    await tester.pumpWidget(
      _wrap(
        EpisodePanel(
          episodes: const ['第1集', '第2集'],
          currentIndex: 1,
          onPick: (_) {},
          initialTracksExpanded: true,
          tracks: TrackSections(
            choices: const TrackChoices(),
            lines: const ['线路一', '线路二'],
            lineIndex: 1,
            onLine: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('线路一'), findsOneWidget);
    expect(find.text('线路二'), findsOneWidget);
    expect(find.byKey(const ValueKey('episode-chip-1')), findsNothing);

    await tester.tap(find.text('剧集'));
    await tester.pumpAndSettle();
    expect(find.text('线路一'), findsNothing);
    expect(find.byKey(const ValueKey('episode-chip-1')), findsOneWidget);
  });

  testWidgets('搜索只在剧集页签生效，切到线路会退出搜索', (tester) async {
    await _wide(tester);
    await tester.pumpWidget(
      _wrap(
        EpisodePanel(
          episodes: const ['第1集', '第2集'],
          currentIndex: 0,
          onPick: (_) {},
          tracks: TrackSections(
            choices: const TrackChoices(),
            lines: const ['线路一', '线路二'],
            lineIndex: 0,
            onLine: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '第2');
    await tester.pumpAndSettle();
    expect(find.text('第2集'), findsOneWidget);
    expect(find.text('第1集'), findsNothing);

    await tester.tap(find.text('线路'));
    await tester.pumpAndSettle();
    expect(find.text('线路一'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.text('剧集'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('episode-chip-0')), findsOneWidget);
    expect(find.byIcon(Icons.search), findsOneWidget);
  });

  testWidgets('没有剧集只有线路时，抽屉标题改为切换线路', (tester) async {
    await _wide(tester);
    await tester.pumpWidget(
      _wrap(
        EpisodePanel(
          episodes: const [],
          currentIndex: -1,
          onPick: (_) {},
          tracks: TrackSections(
            choices: const TrackChoices(),
            lines: const ['线路一', '线路二'],
            lineIndex: 0,
            onLine: (_) {},
          ),
        ),
      ),
    );

    expect(find.text('切换线路'), findsOneWidget);
    expect(find.text('线路一'), findsOneWidget);
    expect(find.text('共 0 集'), findsNothing);
    expect(find.byIcon(Icons.search), findsNothing);
    expect(find.text('没有匹配的剧集'), findsNothing);
    expect(
      find.byType(PlayerDrawerTabs),
      findsNothing,
      reason: '没有剧集时整个抽屉就是来选线路的，不用再摆页签',
    );
  });

  testWidgets('没有可切内容时不摆线路组', (tester) async {
    await _wide(tester);
    await tester.pumpWidget(
      _wrap(
        EpisodePanel(
          episodes: const ['第1集', '第2集'],
          currentIndex: 0,
          onPick: (_) {},
        ),
      ),
    );

    expect(find.text('线路'), findsNothing);
    expect(find.text('切换线路'), findsNothing);
    expect(find.text('选集'), findsOneWidget);
  });

  testWidgets('选集沿用字幕抽屉外壳：贴边通栏、360 宽、圆形关闭钮生效', (tester) async {
    await _wide(tester);
    var closed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              Positioned(
                top: 0,
                right: 0,
                bottom: 0,
                child: EpisodePanel(
                  episodes: const ['第1集', '第2集'],
                  currentIndex: 0,
                  onPick: (_) {},
                  onClose: () => closed++,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final shell = tester.widget<PlayerDrawerShell>(
      find.byType(PlayerDrawerShell),
    );
    expect(shell.width, 360);
    expect(shell.title, '选集');
    final rect = tester.getRect(find.byType(PlayerDrawerShell));
    expect(rect.right, 1920);
    expect(rect.width, 360);
    expect(rect.top, 0);
    expect(rect.bottom, 1040);

    await tester.tap(find.byKey(const ValueKey('episode-panel-close')));
    await tester.pump();
    expect(closed, 1);
  });
}
