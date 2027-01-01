import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/services/player/subtitle_file.dart';
import 'package:lai_cui_ba/services/subtitle/sites.dart';
import 'package:lai_cui_ba/services/track_choice.dart';
import 'package:lai_cui_ba/ui/widgets/player_panel_chrome.dart';
import 'package:lai_cui_ba/ui/widgets/subtitle_panel.dart';
import 'package:lai_cui_ba/ui/widgets/subtitle_style_tab.dart';

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(
    backgroundColor: Colors.black,
    body: Center(child: child),
  ),
);

void main() {
  testWidgets('字幕抽屉复用右侧通栏外壳与圆形关闭钮', (tester) async {
    var closed = 0;
    await tester.pumpWidget(
      _wrap(
        SubtitlePanel(choices: const TrackChoices(), onClose: () => closed++),
      ),
    );

    expect(find.byType(PlayerDrawerShell), findsOneWidget);
    final shell = tester.widget<PlayerPanelShell>(
      find.descendant(
        of: find.byType(PlayerDrawerShell),
        matching: find.byType(PlayerPanelShell),
      ),
    );
    expect(shell.width, 360);
    expect(shell.fillHeight, isTrue);
    expect(shell.surfaceColor, const Color(0xF6121213));
    expect(shell.glassEnabled, isFalse);
    final drawer = tester.widget<PlayerDrawerShell>(
      find.byType(PlayerDrawerShell),
    );
    expect(drawer.headerPadding?.left, 22);
    expect(drawer.headerPadding?.right, 18);
    expect(drawer.closeIconSize, 20);
    // 标题栏与第一个页签都叫「字幕」。
    expect(find.text('字幕'), findsNWidgets(2));
    expect(find.byKey(subtitlePanelCloseKey), findsOneWidget);

    await tester.tap(find.byKey(subtitlePanelCloseKey));
    expect(closed, 1);
  });

  testWidgets('一条字幕轨都没有时也说清，并留着本地文件这条路', (tester) async {
    await tester.pumpWidget(
      _wrap(const SubtitlePanel(choices: TrackChoices())),
    );

    expect(find.text('关闭字幕'), findsOneWidget);
    expect(find.textContaining('没有内嵌字幕'), findsOneWidget);
    expect(find.text('搜索在线字幕…'), findsOneWidget);
    expect(
      find.text(
        'SubHD、射手网（ASSRT）、OpenSubtitles 与已配置的搜索地址都会搜；凭据在 设置 > 账号管理 > 字幕网站 填写',
      ),
      findsOneWidget,
    );
    expect(find.text('AI 翻译本集字幕'), findsNothing);
    expect(find.text('选择本地字幕文件…'), findsOneWidget);
    expect(find.text('从手机里选 srt / ass / vtt 等字幕文件'), findsOneWidget);
    // 没挂字幕时不该有「取消外挂字幕」这一行。
    expect(find.text('不再使用外挂字幕'), findsNothing);
  });

  testWidgets('内嵌字幕带一个「关闭」，点关闭报的是 no', (tester) async {
    TrackOption? picked;
    await tester.pumpWidget(
      _wrap(
        SubtitlePanel(
          choices: const TrackChoices(
            subtitle: [
              TrackOption(id: '2', language: 'zh'),
              TrackOption(id: '3', language: 'en'),
            ],
            subtitleId: '2',
          ),
          onSubtitle: (t) => picked = t,
        ),
      ),
    );

    expect(find.text('关闭字幕'), findsOneWidget);
    await tester.tap(find.text('关闭字幕'));
    expect(picked?.id, 'no');
  });

  testWidgets('挂上字幕后面板显示它是哪一份，并给一个取消入口', (tester) async {
    var cleared = 0;
    await tester.pumpWidget(
      _wrap(
        SubtitlePanel(
          choices: const TrackChoices(
            subtitle: [TrackOption(id: '2', language: 'zh')],
            subtitleId: '2',
          ),
          externalSubtitleLabel: '01.ass',
          onClearSubtitleFile: () => cleared++,
        ),
      ),
    );

    expect(find.text('外挂：01.ass'), findsOneWidget);
    await tester.tap(find.text('不再使用外挂字幕'));
    expect(cleared, 1);
  });

  testWidgets('选择本地字幕文件在抽屉内浏览目录并直接挂上', (tester) async {
    final dir = Directory('test/.tmp_subtitle_picker');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    final sub = Directory(p.join(dir.path, '剧集'))..createSync();
    File(
      p.join(sub.path, 'demo.srt'),
    ).writeAsStringSync('1\n00:00:00,000 --> 00:00:01,000\n你好\n');
    File(p.join(dir.path, 'notes.txt')).writeAsStringSync('ignore');

    SubtitleFile? picked;
    try {
      await tester.pumpWidget(
        _wrap(
          SubtitlePanel(
            choices: const TrackChoices(),
            pickerDirectory: dir,
            onSubtitleFilePicked: (file) => picked = file,
          ),
        ),
      );
      await tester.tap(find.text('选择本地字幕文件…'));
      await tester.pump();

      expect(find.text('剧集'), findsOneWidget);
      expect(find.text('notes.txt'), findsNothing);
      expect(
        find.text('支持 srt / ass / ssa / vtt / sub 与 zip 压缩包'),
        findsOneWidget,
      );

      await tester.tap(find.text('剧集'));
      await tester.pump();
      expect(find.text('demo.srt'), findsOneWidget);

      await tester.tap(find.text('demo.srt'));
      await tester.pump();
      expect(picked?.label, 'demo.srt');
    } finally {
      dir.deleteSync(recursive: true);
    }
  });

  testWidgets('搜索在线字幕进入抽屉内搜索子页并显示季集与站点状态', (tester) async {
    var openSites = 0;
    await tester.pumpWidget(
      _wrap(
        SubtitlePanel(
          choices: const TrackChoices(),
          title: '云初令',
          season: 1,
          episode: 3,
          sites: const [
            SubtitleSite(
              id: 's1',
              name: '演示站',
              urlTemplate: 'https://example.invalid/search?q={query}',
            ),
          ],
          onOpenSubtitleSites: () => openSites++,
        ),
      ),
    );

    await tester.tap(find.text('搜索在线字幕…'));
    await tester.pump();

    expect(find.text('搜索'), findsOneWidget);
    expect(find.text('季'), findsOneWidget);
    expect(find.text('集'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.textContaining('演示站'), findsOneWidget);
    expect(
      find.text('字幕来自公开的字幕网站，仅供个人学习使用。下载后记在这一集上，下次播放自动挂上。'),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(CupertinoIcons.chevron_left));
    await tester.pump();
    expect(find.text('搜索在线字幕…'), findsOneWidget);

    expect(openSites, 0);
  });

  testWidgets('搜索子页切换页签后切回字幕保留搜索内容与输入', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const SubtitlePanel(
          choices: TrackChoices(),
          title: '云初令',
          season: 1,
          episode: 3,
        ),
      ),
    );
    await tester.tap(find.text('搜索在线字幕…'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '两京十五日');
    await tester.pump();
    expect(find.text('搜索'), findsOneWidget);

    await tester.tap(find.text('样式'));
    await tester.pump();
    expect(find.byType(SubtitleStyleTab), findsOneWidget);
    expect(find.text('搜索'), findsNothing);

    await tester.tap(find.text('次字幕'));
    await tester.pump();
    expect(find.byType(SubtitleStyleTab), findsNothing);
    expect(find.text('搜索'), findsNothing);

    await tester.tap(find.text('字幕').last);
    await tester.pump();
    expect(find.text('搜索'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '两京十五日',
    );

    await tester.tap(find.byIcon(CupertinoIcons.chevron_left));
    await tester.pump();
    expect(find.text('搜索在线字幕…'), findsOneWidget);
  });

  testWidgets('搜索子页的搜索框与季集数字按原版居中对齐', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const SubtitlePanel(
          choices: TrackChoices(),
          title: '云初令',
          season: 1,
          episode: 3,
        ),
      ),
    );
    await tester.tap(find.text('搜索在线字幕…'));
    await tester.pump();

    expect(find.byIcon(CupertinoIcons.search), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.textAlignVertical, TextAlignVertical.center);
    expect(field.expands, isTrue);
    expect(field.decoration?.contentPadding, EdgeInsets.zero);
    // 真实中文字体的墨迹在行框内偏低约 4px，整体上移使视觉居中。
    final shift = tester.widget<Transform>(
      find.ancestor(
        of: find.byType(TextField),
        matching: find.byType(Transform),
      ).first,
    );
    expect(shift.transform[12], 0);
    expect(shift.transform[13], -4);
    // 原版在搜索子页仍保留四页签。
    for (final label in const ['字幕', '次字幕', 'AI 翻译', '样式']) {
      expect(find.text(label), findsWidgets);
    }

    final fieldBox = tester.widget<Container>(
      find.ancestor(
        of: find.byType(TextField),
        matching: find.byWidgetPredicate(
          (w) => w is Container && w.constraints?.maxHeight == 36,
        ),
      ),
    );
    expect(fieldBox.constraints?.maxHeight, 36);

    final valueBox = tester.widget<SizedBox>(
      find.ancestor(
        of: find.text('3'),
        matching: find.byWidgetPredicate(
          (w) => w is SizedBox && w.width == 30 && w.height == 30,
        ),
      ),
    );
    expect(valueBox.width, 30);
    expect(valueBox.height, 30);
    expect(
      find.descendant(
        of: find.byWidget(valueBox),
        matching: find.byType(Center),
      ),
      findsOneWidget,
    );
  });

  testWidgets('共用抽屉外壳默认样式不受字幕抽屉覆盖', (tester) async {
    await tester.pumpWidget(
      _wrap(
        PlayerDrawerShell(
          title: '示例抽屉',
          onClose: () {},
          child: const SizedBox(),
        ),
      ),
    );
    final shell = tester.widget<PlayerPanelShell>(
      find.descendant(
        of: find.byType(PlayerDrawerShell),
        matching: find.byType(PlayerPanelShell),
      ),
    );
    final drawer = tester.widget<PlayerDrawerShell>(
      find.byType(PlayerDrawerShell),
    );
    expect(shell.width, 360);
    expect(shell.surfaceColor, isNull);
    expect(shell.glassEnabled, isNull);
    expect(drawer.headerPadding, isNull);
    expect(drawer.closeIconSize, 18);
  });

  testWidgets('没有配置字幕网站时给出可点的设置引导', (tester) async {
    var openSites = 0;
    await tester.pumpWidget(
      _wrap(
        SubtitlePanel(
          choices: const TrackChoices(),
          onOpenSubtitleSites: () => openSites++,
        ),
      ),
    );

    await tester.tap(find.text('搜索在线字幕…'));
    await tester.pump();

    expect(find.text('未设置字幕网站（点这里）'), findsOneWidget);
    await tester.tap(find.text('未设置字幕网站（点这里）'));
    expect(openSites, 1);
    await tester.tap(find.text('搜索'));
    await tester.pump();
    expect(find.text('没有可用的字幕网站，点这里设置'), findsOneWidget);
    await tester.tap(find.text('没有可用的字幕网站，点这里设置'));
    expect(openSites, 2);
  });

  testWidgets('次字幕页关闭与原版说明', (tester) async {
    String? picked;
    await tester.pumpWidget(
      _wrap(
        SubtitlePanel(
          choices: const TrackChoices(),
          onSecondarySubtitle: (slug) => picked = slug,
        ),
      ),
    );

    await tester.tap(find.text('次字幕'));
    await tester.pump();

    expect(find.text('关闭次字幕'), findsOneWidget);
    expect(find.text('当前视频没有内嵌字幕，次字幕只能选文件里自带的'), findsOneWidget);
    expect(find.text('次字幕显示在画面上方，可以和主字幕组成双语对照。'), findsOneWidget);
    await tester.tap(find.text('关闭次字幕'));
    expect(picked, 'off');
  });

  testWidgets('次字幕页列出可识别语言的内嵌轨', (tester) async {
    String? picked;
    await tester.pumpWidget(
      _wrap(
        SubtitlePanel(
          choices: const TrackChoices(
            subtitle: [TrackOption(id: '2', language: 'zh')],
            subtitleId: 'no',
          ),
          secondarySubtitle: 'off',
          onSecondarySubtitle: (slug) => picked = slug,
        ),
      ),
    );

    await tester.tap(find.text('次字幕'));
    await tester.pump();

    expect(find.text('中文（次字幕）'), findsOneWidget);
    await tester.tap(find.text('中文（次字幕）'));
    expect(picked, 'zh');
  });

  testWidgets('AI 翻译未配置大模型时给原版提示，配置后可开关', (tester) async {
    var toggled = 0;
    await tester.pumpWidget(
      _wrap(
        SubtitlePanel(
          choices: const TrackChoices(),
          aiReady: false,
          onToggleAi: () => toggled++,
        ),
      ),
    );

    await tester.tap(find.text('AI 翻译'));
    await tester.pump();
    expect(find.text('还没有配置大模型：到 设置 > AI 大模型 填好 API Key 再来开启'), findsOneWidget);

    await tester.pumpWidget(
      _wrap(
        SubtitlePanel(
          choices: const TrackChoices(),
          aiReady: true,
          onToggleAi: () => toggled++,
        ),
      ),
    );
    await tester.tap(find.text('AI 翻译'));
    await tester.pump();
    await tester.tap(find.text('开启 AI 翻译本集字幕'));
    await tester.pump();
    expect(toggled, 1);
  });
}
