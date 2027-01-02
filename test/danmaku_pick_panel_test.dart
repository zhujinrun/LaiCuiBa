import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/services/danmaku/danmaku_api.dart';
import 'package:lai_cui_ba/ui/widgets/danmaku_pick_panel.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Align(
      alignment: Alignment.topRight,
      child: SizedBox(width: 360, height: 640, child: child),
    ),
  ),
);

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

  testWidgets('选择弹幕：资源列表进分集列表，点一集回调并标出当前集', (tester) async {
    var searched = '';
    var picked = '';
    var closed = 0;
    String? expanded;
    var currentId = 101;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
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
            currentLabel: '第1集 · 3 条',
            onClose: () => closed++,
          ),
        ),
      ),
    );

    expect(find.text('选择弹幕'), findsOneWidget);
    expect(find.text('选择一个资源，再选对应的集数'), findsOneWidget);
    expect(find.text(anime.title), findsOneWidget);
    expect(find.text('选择这一集对应的分集'), findsNothing);
    expect(find.textContaining('当前：'), findsOneWidget);

    // 点资源进入分集列表：顶部变成「‹ 资源名」返回行。
    await tester.tap(find.text(anime.title));
    await tester.pump();
    expect(find.text('选择这一集对应的分集'), findsOneWidget);
    expect(find.text('第1集'), findsOneWidget);
    expect(find.text('第2集'), findsOneWidget);
    expect(find.byKey(const Key('danmaku_pick_back')), findsOneWidget);
    expect(find.byKey(const Key('danmaku_pick_query')), findsNothing);

    // 分集卡片的悬浮底色不能跟着浅色主题变成近白底（白字会看不见）。
    final epInk = tester.widget<InkWell>(
      find.ancestor(of: find.text('第2集'), matching: find.byType(InkWell)),
    );
    expect(
      epInk.overlayColor?.resolve({WidgetState.hovered}),
      const Color(0x14FFFFFF),
    );

    // 点第 2 集：回调带上这一集，当前集高亮跟着变。
    await tester.tap(find.text('第2集'));
    await tester.pump();
    expect(picked, '第2集');
    expect(currentId, 102);

    // 点返回行回到资源列表。
    await tester.tap(find.byKey(const Key('danmaku_pick_back')));
    await tester.pump();
    expect(find.text('选择一个资源，再选对应的集数'), findsOneWidget);
    expect(find.text('第2集'), findsNothing);

    // 搜索框提交把关键词交给回调。
    await tester.enterText(
      find.byKey(const Key('danmaku_pick_query')),
      '新片名',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(searched, '新片名');

    await tester.tap(find.byKey(const Key('danmaku_pick_close')));
    await tester.pump();
    expect(closed, 1);
  });

  testWidgets('没有可用弹幕源时只显示原版空态说明', (tester) async {
    await tester.pumpWidget(
      _host(
        const DanmakuPickPanel(
          initialQuery: '示例剧',
          onSearch: _noopString,
          searching: false,
          error: null,
          animes: [],
          expandedTitle: null,
          onToggleAnime: _noopTitle,
          pickingId: null,
          currentEpisodeId: null,
          onPickEpisode: _noopPick,
          currentLabel: null,
          onClose: _noop,
          hasSource: false,
        ),
      ),
    );
    expect(find.text('选择弹幕'), findsOneWidget);
    expect(
      find.text('还没有可用的弹幕源。\n请先到 设置 › 弹幕源 添加弹幕服务器地址。'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('danmaku_pick_query')), findsNothing);
    expect(find.textContaining('没有搜到'), findsNothing);
  });

  testWidgets('搜索中加载提示水平居中', (tester) async {
    await tester.pumpWidget(
      _host(
        DanmakuPickPanel(
          initialQuery: '示例剧',
          onSearch: (_) {},
          searching: true,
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
    );
    final drawer = tester.getRect(find.byType(DanmakuPickPanel));
    final spinner = tester.getRect(find.byType(CircularProgressIndicator));
    final label = tester.getRect(find.text('正在搜索弹幕源…'));
    final group = spinner.expandToInclude(label);
    expect(
      (group.center.dx - drawer.center.dx).abs(),
      lessThan(1.5),
      reason: '转圈与提示作为一组在抽屉里水平居中',
    );
  });

  testWidgets('搜索出错 / 没结果时显示对应提示', (tester) async {
    await tester.pumpWidget(
      _host(
        DanmakuPickPanel(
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
    );
    expect(find.text('「示例源」超时了'), findsOneWidget);

    await tester.pumpWidget(
      _host(
        DanmakuPickPanel(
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
    );
    expect(find.text('没有搜到相关弹幕，换个片名试试。'), findsOneWidget);
  });
}

void _noop() {}
void _noopString(String _) {}
void _noopTitle(String _) {}
void _noopPick(DanmakuAnime _, DanmakuMatch __) {}
