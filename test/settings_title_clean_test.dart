import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lai_cui_ba/main.dart';
import 'package:lai_cui_ba/services/store.dart';

Future<AppStore> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1920, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  SharedPreferences.setMockInitialValues({});
  final store = await AppStore.load();
  await tester.pumpWidget(LcbApp(store: store));
  await tester.pump(const Duration(milliseconds: 900));
  return store;
}

/// 「集名与标题净化」的能力已全部并入 AI 大模型子页的同名分组，
/// 入口只有设置 > AI 大模型 一处。
Future<void> _openAiPage(WidgetTester tester) async {
  await tester.tap(find.text('设置').first);
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('AI 大模型'));
  await tester.tap(find.text('AI 大模型'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('AI 大模型页的分组不再有「AI 集名」，总开关仍真实写回', (tester) async {
    final store = await _pumpApp(tester);
    await _openAiPage(tester);

    // 是否用 AI 由大模型是否配置决定，界面不再有单独的「AI 集名」开关。
    expect(find.text('AI 集名'), findsNothing);
    expect(find.text('详情页集名净化'), findsOneWidget);
    expect(find.text('集名乱序自动整理'), findsOneWidget);
    expect(find.text('显示方式'), findsOneWidget);
    expect(find.text('搜索结果标题净化'), findsOneWidget);

    expect(store.settings.titleCleanEnabled, isFalse);
    await tester.ensureVisible(find.text('集名乱序自动整理'));
    await tester.tap(find.text('集名乱序自动整理'));
    await tester.pumpAndSettle();
    expect(store.settings.titleCleanEnabled, isTrue);
  });

  testWidgets('设置搜索能搜到集名净化入口（指向 AI 大模型）', (tester) async {
    await _pumpApp(tester);
    await tester.tap(find.text('设置').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-search-trigger')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('settings-search-field')),
      '集名',
    );
    await tester.pumpAndSettle();
    // 结果行渲染 title + path 两个文本：标题命中一次、面包屑再命中一次。
    expect(find.textContaining('集名与标题净化'), findsNWidgets(2));
    expect(find.textContaining('设置 › AI 大模型'), findsOneWidget);
  });
}
