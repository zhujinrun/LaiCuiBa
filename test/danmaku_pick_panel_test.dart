import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/services/danmaku/danmaku_api.dart';
import 'package:lai_cui_ba/ui/widgets/danmaku_pick_panel.dart';

void main() {
  const anime = DanmakuAnime(
    title: '示例剧(2026)【电视剧】from demo',
    episodes: [
      DanmakuMatch(
        episodeId: 101,
        animeTitle: '示例剧(2026)【电视剧】from demo',
        episodeTitle: '第1集',
      ),
      DanmakuMatch(
        episodeId: 102,
        animeTitle: '示例剧(2026)【电视剧】from demo',
        episodeTitle: '第2集',
      ),
    ],
  );

  testWidgets('选择弹幕页按资源展开分集，点一集回调并标出当前集', (tester) async {
    var searched = '';
    var picked = '';
    var closed = 0;
    String? expanded = anime.title;
    var currentId = 101;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: StatefulBuilder(
              builder: (context, setState) => DanmakuPickPanel(
                initialQuery: '示例剧',
                onSearch: (q) => searched = q,
                searching: false,
                error: null,
                animes: const [anime],
                expandedTitle: expanded,
                onToggleAnime: (title) =>
                    setState(() => expanded = expanded == title ? null : title),
                pickingId: null,
                currentEpisodeId: currentId,
                onPickEpisode: (a, ep) => setState(() {
                  picked = ep.episodeTitle;
                  currentId = ep.episodeId;
                }),
                currentLabel: '示例剧(2026) · 第1集 · 3 条',
                onClose: () => closed++,
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('选择弹幕'), findsOneWidget);
    expect(find.text('选择一个资源，再选对应的集数'), findsOneWidget);
    expect(find.text('选择这一集对应的分集'), findsOneWidget);
    expect(find.text('第1集'), findsOneWidget);
    expect(find.text('第2集'), findsOneWidget);
    expect(find.textContaining('当前：'), findsOneWidget);

    // 点第 2 集：回调带上这一集，当前集高亮跟着变。
    await tester.tap(find.text('第2集'));
    await tester.pump();
    expect(picked, '第2集');
    expect(currentId, 102);

    // 点资源标题收起分集。
    await tester.tap(find.text(anime.title));
    await tester.pump();
    expect(find.text('第1集'), findsNothing);

    // 搜索框提交把关键词交给回调。
    await tester.enterText(
      find.byKey(const Key('danmaku_pick_query')),
      '新片名',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(searched, '新片名');

    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();
    expect(closed, 1);
  });

  testWidgets('搜索出错 / 没结果时显示对应提示', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: DanmakuPickPanel(
              initialQuery: '示例剧',
              onSearch: (_) {},
              searching: false,
              error: '「示例源」超时了',
              animes: const [],
              expandedTitle: null,
              onToggleAnime: (_) {},
              pickingId: null,
              currentEpisodeId: null,
              onPickEpisode: (_, __) {},
              currentLabel: null,
              onClose: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.text('「示例源」超时了'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: DanmakuPickPanel(
              initialQuery: '示例剧',
              onSearch: (_) {},
              searching: false,
              error: null,
              animes: const [],
              expandedTitle: null,
              onToggleAnime: (_) {},
              pickingId: null,
              currentEpisodeId: null,
              onPickEpisode: (_, __) {},
              currentLabel: null,
              onClose: () {},
            ),
          ),
        ),
      ),
    );
    expect(find.text('没有搜到相关资源，换个片名再试'), findsOneWidget);
  });
}
