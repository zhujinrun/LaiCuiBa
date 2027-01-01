import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/models/models.dart';
import 'package:lai_cui_ba/services/track_choice.dart';
import 'package:lai_cui_ba/ui/widgets/subtitle_panel.dart';
import 'package:lai_cui_ba/ui/widgets/subtitle_style.dart';
import 'package:lai_cui_ba/ui/widgets/subtitle_style_tab.dart';

Widget _wrap(Widget child) => MaterialApp(
  home: Scaffold(
    backgroundColor: Colors.black,
    body: Center(child: child),
  ),
);

void main() {
  group('SubtitleStylePref', () {
    test('默认样式与原版面板一致', () {
      const pref = SubtitleStylePref();
      expect(pref.position, 0);
      expect(pref.stroke, 1.0);
      expect(pref.textColor, 0xFFFFFFFF);
      expect(pref.outlineColor, 0xFF000000);
      expect(pref.fontFamily, '');
      expect(pref.bold, isFalse);
      expect(pref.translucentBg, isFalse);
      expect(pref.overrideAssStyle, isFalse);
    });

    test('JSON 往返与坏值夹紧', () {
      const pref = SubtitleStylePref(
        position: 0.4,
        stroke: 2.5,
        textColor: 0xFFFFE14D,
        outlineColor: 0xFF2A6CDF,
        fontFamily: 'serif',
        bold: true,
        translucentBg: true,
        overrideAssStyle: true,
      );
      final back = SubtitleStylePref.fromJson(pref.toJson());
      expect(back, pref);

      final clamped = SubtitleStylePref.fromJson(const {
        'position': 8,
        'stroke': -9,
        'textColor': 'FF8800',
        'fontFamily': 123,
        'bold': 'yes',
      });
      expect(clamped.position, 1.0);
      expect(clamped.stroke, 0.0);
      expect(clamped.textColor, 0xFFFF8800);
      expect(clamped.fontFamily, '');
      expect(clamped.bold, isFalse);
      expect(SubtitleStylePref.fromJson('bad'), const SubtitleStylePref());
    });

    test('AppSettings 里持久化', () {
      const pref = SubtitleStylePref(stroke: 2.0, bold: true);
      const settings = AppSettings(subtitleStyle: pref);
      final back = AppSettings.fromJson(settings.toJson());
      expect(back.subtitleStyle, pref);
      expect(settings.copyWith(subtitleSize: 42).subtitleStyle, pref);
    });
  });

  group('LcbSubtitleStyle.ofStyle', () {
    test('文字颜色、粗体、字体与半透明底真实生效', () {
      const pref = SubtitleStylePref(
        textColor: 0xFFFFE14D,
        fontFamily: 'serif',
        bold: true,
        translucentBg: true,
        stroke: 0,
      );
      final style = LcbSubtitleStyle.ofStyle(42, pref).style;
      expect(style.fontSize, 42);
      expect(style.color, const Color(0xFFFFE14D));
      expect(style.fontFamily, 'serif');
      expect(style.fontWeight, FontWeight.w700);
      expect(style.backgroundColor, const Color(0x99000000));
      expect(style.shadows, isNull);
    });

    test('描边颜色按八方向铺开，次字幕不垫底块', () {
      const pref = SubtitleStylePref(
        stroke: 2,
        outlineColor: 0xFF2A6CDF,
        translucentBg: true,
      );
      final style = LcbSubtitleStyle.ofStyle(32, pref).style;
      expect(style.shadows?.length, 8);
      expect(style.shadows?.first.color, const Color(0xFF2A6CDF));
      expect(style.backgroundColor, const Color(0x99000000));

      final second = LcbSubtitleStyle.secondaryOfStyle(32, pref);
      expect(second.backgroundColor, isNull);
      expect(second.fontSize, 25.6);
    });

    test('位置滑块抬高字幕', () {
      final base = LcbSubtitleStyle.ofStyle(
        32,
        const SubtitleStylePref(),
      ).padding;
      final raised = LcbSubtitleStyle.ofStyle(
        32,
        const SubtitleStylePref(position: 0.5),
      ).padding;
      expect(raised.bottom, greaterThan(base.bottom));
    });
  });

  testWidgets('样式页签按原版列出预览、滑块、色板、字体与三个开关', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SubtitleStylePref? changed;
    var size = 32;
    await tester.pumpWidget(
      _wrap(
        SizedBox(
          width: 360,
          height: 720,
          child: SubtitlePanel(
            choices: const TrackChoices(),
            subtitleSize: size,
            onSubtitleSizeChanged: (v) => size = v,
            onSubtitleStyleChanged: (v) => changed = v,
          ),
        ),
      ),
    );
    await tester.tap(find.text('样式'));
    await tester.pump();

    expect(find.text('字幕预览 Subtitle'), findsOneWidget);
    expect(find.text('大小'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.text('位置'), findsOneWidget);
    // 位置与字体各显示一次「默认」。
    expect(find.text('默认'), findsNWidgets(2));
    expect(find.text('描边'), findsOneWidget);
    expect(find.text('1.0'), findsOneWidget);
    expect(find.text('文字颜色'), findsOneWidget);
    expect(find.text('描边颜色'), findsOneWidget);
    expect(find.text('字体'), findsOneWidget);
    expect(find.text('粗体'), findsOneWidget);
    expect(find.text('半透明底'), findsOneWidget);
    expect(find.text('覆盖字幕自带样式'), findsOneWidget);
    expect(find.text('文字后面垫一块黑底，亮的画面上也看得清'), findsOneWidget);
    expect(find.text('ASS 特效字幕也改用这里的样式（特效会变成普通文字）'), findsOneWidget);
    expect(find.textContaining('设置 > 播放 > 字幕 > 样式'), findsNothing);

    // 选一个预置文字色、开粗体与半透明底，回调给出更新后的样式。
    await tester.tap(
      find.byKey(const ValueKey('subtitle-text-swatch-ffffffff')),
    );
    await tester.pump();
    expect(changed?.textColor, subtitleTextSwatches.first);

    await tester.tap(find.byType(CupertinoSwitch).at(0));
    await tester.pump();
    expect(changed?.bold, isTrue);
    expect(changed?.translucentBg, isFalse);

    await tester.tap(find.byType(CupertinoSwitch).at(1));
    await tester.pump();
    expect(changed?.translucentBg, isTrue);

    await tester.tap(find.byType(CupertinoSwitch).at(2));
    await tester.pump();
    expect(changed?.overrideAssStyle, isTrue);
  });
}
