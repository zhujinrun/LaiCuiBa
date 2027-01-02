import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart' show Icons;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lai_cui_ba/core/store_scope.dart';
import 'package:lai_cui_ba/main.dart';
import 'package:lai_cui_ba/services/store.dart';
import 'package:lai_cui_ba/services/ui_locale.dart';
import 'package:lai_cui_ba/ui/widgets/danmaku_source_dialogs.dart';

Future<void> _pumpApp(WidgetTester tester) async {
  UiLocale.debugReset();
  tester.view.physicalSize = const Size(1920, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  SharedPreferences.setMockInitialValues({});
  final store = await AppStore.load();
  await tester.pumpWidget(LcbApp(store: store));
  await tester.pump(const Duration(milliseconds: 900));
}

Future<void> _openDanmakuSource(WidgetTester tester) async {
  await tester.tap(find.text('设置').first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('播放'));
  await tester.pumpAndSettle();
  // 弹幕源入口按 1.1.9 留在播放设置里，不再从「弹幕」子页绕一层。
  await tester.ensureVisible(find.text('弹幕源'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('弹幕源'));
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, Key field, String text) async {
  await tester.enterText(
    find.descendant(of: find.byKey(field), matching: find.byType(EditableText)),
    text,
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    // 保存前试搜会连一次真实弹幕源，测试里替换成恒可用，避免挂住用例。
    debugDanmakuSourceProbe = (_) async => null;
  });

  tearDown(() {
    debugDanmakuSourceProbe = null;
  });

  testWidgets('弹幕源空态与三选一添加入口按 1.1.9 对齐', (tester) async {
    await _pumpApp(tester);
    await _openDanmakuSource(tester);

    expect(find.text('还没有弹幕源'), findsOneWidget);
    expect(
      find.text(
        '可以填自己部署的 LogVar 弹幕 API 地址、弹弹play 开放平台的应用凭证，或者下载一个弹幕插件直接在本机运行。播放时会按片名和集数自动匹配弹幕。',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('danmaku_source_empty_add')), findsOneWidget);
    // 页头「+」和空态按钮都能进同一个添加入口。
    expect(find.byIcon(CupertinoIcons.plus), findsOneWidget);

    await tester.tap(find.byKey(const Key('danmaku_source_empty_add')));
    await tester.pumpAndSettle();
    expect(find.text('添加弹幕源'), findsWidgets);
    for (final label in [
      'LogVar 弹幕服务器',
      '弹弹play 开放平台',
      '本机弹幕插件（JS）',
    ]) {
      expect(find.text(label), findsOneWidget, reason: '添加弹幕源缺少 $label');
    }
  });

  testWidgets('LogVar 表单保存真实地址，名称和说明逐字对齐', (tester) async {
    await _pumpApp(tester);
    await _openDanmakuSource(tester);
    await tester.tap(find.byKey(const Key('danmaku_source_empty_add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('LogVar 弹幕服务器'));
    await tester.pumpAndSettle();

    expect(find.text('弹幕服务器'), findsOneWidget);
    expect(
      find.text('填写到 token 为止的根地址，不要带 /api/v2。保存前会试搜一次确认可用。'),
      findsOneWidget,
    );
    const url = 'http://192.168.1.2:9321/87654321';
    expect(find.text(url), findsOneWidget);

    await _enter(tester, const Key('danmaku_logvar_name'), '我的 LogVar');
    await _enter(tester, const Key('danmaku_logvar_url'), url);
    await tester.tap(find.byKey(const Key('danmaku_logvar_save')));
    await tester.pumpAndSettle();

    expect(find.text('还没有弹幕源'), findsNothing);
    expect(find.text('我的 LogVar'), findsOneWidget);
    expect(find.text(url), findsOneWidget);
    final store = tester.widget<StoreScope>(find.byType(StoreScope)).notifier!;
    expect(
      store.danmakuSources.any((s) => s.name == '我的 LogVar' && s.baseUrl == url),
      isTrue,
    );
  });

  testWidgets('弹幕源行按原版：圆角方图标、右侧开关切换、点行进编辑', (tester) async {
    await _pumpApp(tester);
    await _openDanmakuSource(tester);
    await tester.tap(find.byKey(const Key('danmaku_source_empty_add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('LogVar 弹幕服务器'));
    await tester.pumpAndSettle();
    const url = 'http://192.168.1.2:9321/87654321';
    await _enter(tester, const Key('danmaku_logvar_name'), '我的 LogVar');
    await _enter(tester, const Key('danmaku_logvar_url'), url);
    await tester.tap(find.byKey(const Key('danmaku_logvar_save')));
    await tester.pumpAndSettle();

    // 原版已配置状态：不再有「已配置」分组或底部再加一行添加入口；
    // 行右侧是开关，不是「已启用 / 停用」文字。
    expect(find.text('已配置'), findsNothing);
    expect(find.text('添加弹幕源'), findsNothing);
    expect(find.text('已启用'), findsNothing);
    expect(find.text('停用'), findsNothing);
    expect(find.byIcon(Icons.chat), findsOneWidget);
    expect(find.text('测速'), findsOneWidget);

    final store = tester.widget<StoreScope>(find.byType(StoreScope)).notifier!;
    final source = store.danmakuSources.firstWhere(
      (s) => s.name == '我的 LogVar',
    );
    final switchFinder = find.byKey(Key('danmaku_source_switch_${source.id}'));
    expect(switchFinder, findsOneWidget);

    // 点开关只切换启用状态，不会误开编辑弹框。
    await tester.tap(switchFinder);
    await tester.pumpAndSettle();
    expect(
      store.danmakuSources.firstWhere((s) => s.id == source.id).enabled,
      isFalse,
    );
    expect(find.text('弹幕服务器'), findsNothing);
    await tester.tap(switchFinder);
    await tester.pumpAndSettle();
    expect(
      store.danmakuSources.firstWhere((s) => s.id == source.id).enabled,
      isTrue,
    );

    // 点行进编辑弹框：编辑沿用该类型的表单标题（LogVar 服务器），地址已回填。
    await tester.tap(find.text('我的 LogVar'));
    await tester.pumpAndSettle();
    expect(find.text('弹幕服务器'), findsOneWidget);
    final urlField = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const Key('danmaku_logvar_url')),
        matching: find.byType(EditableText),
      ),
    );
    expect(urlField.controller.text, url);
  });

  testWidgets('弹幕源输入框有字才出现清空按钮', (tester) async {
    await _pumpApp(tester);
    await _openDanmakuSource(tester);
    await tester.tap(find.byKey(const Key('danmaku_source_empty_add')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('LogVar 弹幕服务器'));
    await tester.pumpAndSettle();

    final nameField = find.byKey(const Key('danmaku_logvar_name'));
    final clearInName = find.descendant(
      of: nameField,
      matching: find.byKey(const Key('danmaku_source_field_clear')),
    );
    expect(clearInName, findsNothing);
    await _enter(tester, const Key('danmaku_logvar_name'), '我的 LogVar');
    expect(clearInName, findsOneWidget);
    await tester.tap(clearInName);
    await tester.pumpAndSettle();
    expect(clearInName, findsNothing);
    final editable = tester.widget<EditableText>(
      find.descendant(of: nameField, matching: find.byType(EditableText)),
    );
    expect(editable.controller.text, isEmpty);
  });

  testWidgets('弹弹play 表单必填校验与保存后回显', (tester) async {
    await _pumpApp(tester);
    await _openDanmakuSource(tester);
    await tester.tap(find.byIcon(CupertinoIcons.plus));
    await tester.pumpAndSettle();
    await tester.tap(find.text('弹弹play 开放平台'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        '弹弹play 的接口要用开发者自己的应用凭证：在弹弹play 开放平台开发者中心注册并创建应用后得到 AppId 和 AppSecret。凭证只保存在本机，备份和同步不会带走 AppSecret。',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('danmaku_dandan_save')));
    await tester.pumpAndSettle();
    expect(find.text('请填写 AppId 和 AppSecret'), findsOneWidget);

    await _enter(tester, const Key('danmaku_dandan_app_id'), 'app');
    await _enter(tester, const Key('danmaku_dandan_secret'), 'sec');
    await tester.tap(find.byKey(const Key('danmaku_dandan_save')));
    await tester.pumpAndSettle();

    expect(find.text('弹弹play'), findsOneWidget);
    final store = tester.widget<StoreScope>(find.byType(StoreScope)).notifier!;
    expect(
      store.danmakuSources.any(
        (s) => s.isBuiltin && s.appId == 'app' && s.appSecret == 'sec',
      ),
      isTrue,
    );
  });

  testWidgets('本机弹幕插件表单按原版文案摆行，未启动组件环境时给出说明', (tester) async {
    await _pumpApp(tester);
    await _openDanmakuSource(tester);
    await tester.tap(find.byIcon(CupertinoIcons.plus));
    await tester.pumpAndSettle();
    await tester.tap(find.text('本机弹幕插件（JS）'));
    await tester.pumpAndSettle();

    expect(find.text('本机弹幕插件'), findsOneWidget);
    expect(
      find.textContaining('默认是 LogVar 弹幕的插件版：不用自己搭服务器'),
      findsOneWidget,
    );
    const pluginUrl =
        'https://raw.githubusercontent.com/huangxd-/ForwardWidgets/refs/heads/main/widgets/danmu_auto.js';
    final pluginField = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const Key('danmaku_plugin_url')),
        matching: find.byType(EditableText),
      ),
    );
    expect(pluginField.controller.text, pluginUrl);
    await tester.tap(find.byKey(const Key('danmaku_plugin_download')));
    await tester.pumpAndSettle();
    // 测试进程没有启动组件运行环境：不假装下载成功，直接说清楚。
    expect(find.text('当前环境没有组件运行环境，本机弹幕插件不可用'), findsOneWidget);
  });
}
