import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/core/theme.dart';
import 'package:lai_cui_ba/services/ratings.dart';
import 'package:lai_cui_ba/ui/widgets/player_comments_drawer.dart';
import 'package:lai_cui_ba/ui/widgets/player_panel_chrome.dart';

void main() {
  final originalFetch = RatingsService.fetchBody;

  const suggestJson =
      '[{"title":"云初令","year":"2026","episode":"24",'
      '"img":"https://img3.doubanio.com/p.jpg","id":"37069655","type":"movie"}]';

  String interestsJson(String created) => jsonEncode({
    'start': 0,
    'count': 20,
    'total': 58028,
    'interests': [
      {
        'id': '5010035120',
        'comment': '谁敢听这个原声台词，剧情好好看好好看',
        'create_time': created,
        'vote_count': 2090,
        'rating': {'star_count': 2, 'value': 2, 'max': 5},
        'user': {'name': '你没事吧', 'avatar': ''},
      },
      {
        'id': '5011314600',
        'comment': '女主角演得不错',
        'create_time': created,
        'vote_count': 3415,
        'rating': {'star_count': 5, 'value': 5, 'max': 5},
        'user': {'name': '不只是鹿过', 'avatar': ''},
      },
    ],
  });

  String createdAt() => DateTime.now()
      .subtract(const Duration(days: 19))
      .toString()
      .replaceFirst('T', ' ')
      .substring(0, 19);

  final uris = <Uri>[];

  setUp(() {
    uris.clear();
    RatingsService.fetchBody = (uri, headers) async {
      uris.add(uri);
      if (uri.path.contains('subject_suggest')) return suggestJson;
      if (uri.path.contains('/interests')) return interestsJson(createdAt());
      throw FormatException('unexpected uri: $uri');
    };
  });

  tearDown(() => RatingsService.fetchBody = originalFetch);

  Future<void> openDrawer(
    WidgetTester tester, {
    String title = '云初令',
    int? year = 2026,
    int closed = 0,
    void Function(int)? onCloseCount,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildBclTheme(),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topRight,
            child: SizedBox(
              width: 480,
              height: 640,
              child: CommentsDrawer(
                title: title,
                year: year,
                onClose: () => onCloseCount?.call(++closed),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();
  }

  testWidgets('播放页评论抽屉与选择弹幕共用右侧通栏外壳与圆形关闭钮', (tester) async {
    var closed = 0;
    await openDrawer(tester, onCloseCount: (v) => closed = v);

    expect(find.byType(PlayerDrawerShell), findsOneWidget);
    final shell = tester.widget<PlayerPanelShell>(
      find.descendant(
        of: find.byType(PlayerDrawerShell),
        matching: find.byType(PlayerPanelShell),
      ),
    );
    expect(shell.width, 480);
    expect(shell.fillHeight, isTrue);
    expect(shell.framed, isFalse);

    expect(find.text('评论'), findsOneWidget);
    expect(find.byKey(commentsDrawerCloseKey), findsOneWidget);
    expect(find.text('Bangumi'), findsOneWidget);
    expect(find.text('豆瓣'), findsOneWidget);
    expect(find.text('热度'), findsOneWidget);
    expect(find.text('时间'), findsOneWidget);
    expect(find.textContaining('读取评论不需要登录。'), findsNothing);

    await tester.tap(find.byKey(commentsDrawerCloseKey));
    await tester.pump();
    expect(closed, 1);
  });

  testWidgets('播放页评论抽屉展示豆瓣条目、总数与真实短评', (tester) async {
    await openDrawer(tester);

    expect(find.text('云初令'), findsOneWidget);
    expect(find.text('2026 · 24 集'), findsOneWidget);
    expect(find.text('更换'), findsOneWidget);
    expect(find.text('共 58028 条 · 已加载 2 条'), findsOneWidget);
    expect(find.text('你没事吧'), findsOneWidget);
    expect(find.text('谁敢听这个原声台词，剧情好好看好好看'), findsOneWidget);
    expect(find.text('不只是鹿过'), findsOneWidget);
    expect(find.text('2090'), findsOneWidget);
    expect(find.text('19 天前'), findsNWidgets(2));
  });

  testWidgets('点时间排序只提示且不发 time 请求', (tester) async {
    await openDrawer(tester);
    uris.clear();

    await tester.tap(find.text('时间'));
    await tester.pumpAndSettle();

    expect(find.text('豆瓣只对登录用户开放按时间排序的短评'), findsOneWidget);
    expect(uris, isEmpty);
  });

  testWidgets('更换条目进入候选列表并可选中重新加载', (tester) async {
    await openDrawer(tester);
    uris.clear();

    await tester.tap(find.text('更换'));
    await tester.pumpAndSettle();

    expect(find.text('返回评论'), findsOneWidget);
    expect(find.text('更换豆瓣条目'), findsOneWidget);
    expect(find.text('云初令'), findsOneWidget);
    expect(uris.any((u) => u.path.contains('subject_suggest')), isTrue);

    await tester.tap(find.text('云初令').last);
    await tester.pumpAndSettle();

    expect(find.text('共 58028 条 · 已加载 2 条'), findsOneWidget);
    expect(uris.any((u) => u.path.contains('/interests')), isTrue);
  });

  testWidgets('Bangumi 标签保持诚实空态', (tester) async {
    await openDrawer(tester);

    await tester.tap(find.text('Bangumi'));
    await tester.pump();

    expect(find.text('还没有人评论'), findsOneWidget);
    expect(find.text('共 58028 条 · 已加载 2 条'), findsNothing);
  });

  testWidgets('窄屏下抽屉受视口宽度约束不溢出', (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: buildBclTheme(),
        home: Scaffold(
          body: Stack(
            children: [
              const Positioned.fill(child: ColoredBox(color: Colors.black)),
              Positioned(
                top: 0,
                right: 0,
                bottom: 0,
                child: CommentsDrawer(title: '云初令', year: 2026, onClose: () {}),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.byType(PlayerDrawerShell)).width,
      lessThanOrEqualTo(360),
    );
  });
}
