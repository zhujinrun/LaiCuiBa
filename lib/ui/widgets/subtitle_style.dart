import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../models/models.dart';

/// 视频上那行字幕的样式。
///
/// 桌面上 media_kit 没开 libass（`PlayerConfiguration.libass` 默认 false），所以
/// 字幕不是 mpv 画出来的，而是 `Video` 把 `sub-text` 当成一个 Flutter `Text` 画
/// 在画面上——这也是为什么设置页里的字号能立刻生效，不需要重开文件：它改的是
/// 一个 `TextStyle`，不是 mpv 的属性。
///
/// 尺寸档位在 [presets] 里，设置页与测试共用同一张表，界面上的「大」和真机上
/// 的字号不会对不上。
abstract final class LcbSubtitleStyle {
  /// 32 是 media_kit 的默认字号，也是这里「标准」的取值——不改设置时画面跟
  /// 原版一致。
  static const standard = 32;

  static const presets = <int, String>{24: '小', 32: '标准', 42: '大', 54: '特大'};

  /// 最接近 [size] 的档位名，认不出就退回「标准」。
  static String labelOf(int size) {
    var best = standard;
    for (final s in presets.keys) {
      if ((s - size).abs() < (best - size).abs()) best = s;
    }
    return presets[best] ?? '标准';
  }

  /// 兼容旧入口：等价于关闭描边、开启半透明底的字幕样式。
  static SubtitleViewConfiguration of(int size) =>
      ofStyle(size, const SubtitleStylePref(stroke: 0, translucentBg: true));

  /// 播放页「字幕 → 样式」的真实渲染配置。
  static SubtitleViewConfiguration ofStyle(int size, SubtitleStylePref pref) {
    final px = size < 16 ? 16 : (size > 96 ? 96 : size);
    return SubtitleViewConfiguration(
      style: _textStyle(px.toDouble(), pref),
      textAlign: TextAlign.center,
      padding: EdgeInsets.fromLTRB(24, 0, 24, 36 + pref.position * 180),
    );
  }

  /// 次字幕的样式：画面上方，比主字幕小一号。
  ///
  /// 用描边而不是半透明底——上方常常是天空、白墙，底块会很显眼；两条字幕
  /// 都带底块也会把画面切得很碎。
  static TextStyle secondaryOf(int size) =>
      secondaryOfStyle(size, const SubtitleStylePref(stroke: 1.0));

  static TextStyle secondaryOfStyle(int size, SubtitleStylePref pref) {
    final base = size < 16 ? 16 : (size > 96 ? 96 : size);
    final px = (base * 0.8).clamp(14.0, 76.0);
    // 次字幕始终用描边，不垫半透明底块，免得把画面切成上下两块。
    return _textStyle(px, pref.copyWith(translucentBg: false), height: 1.3);
  }

  static TextStyle _textStyle(
    double fontSize,
    SubtitleStylePref pref, {
    double height = 1.35,
  }) {
    final radius = pref.stroke > 0 ? pref.stroke : 0.0;
    final shadows = radius <= 0
        ? const <Shadow>[]
        : <Shadow>[
            for (final dx in const [-1.0, 0.0, 1.0])
              for (final dy in const [-1.0, 0.0, 1.0])
                if (dx != 0 || dy != 0)
                  Shadow(
                    color: Color(pref.outlineColor),
                    blurRadius: radius * 0.6,
                    offset: Offset(dx * radius, dy * radius),
                  ),
          ];
    return TextStyle(
      height: height,
      fontSize: fontSize,
      letterSpacing: 0,
      wordSpacing: 0,
      fontFamily: pref.fontFamily.isEmpty ? null : pref.fontFamily,
      color: Color(pref.textColor),
      fontWeight: pref.bold ? FontWeight.w700 : FontWeight.w500,
      backgroundColor: pref.translucentBg ? const Color(0x99000000) : null,
      shadows: shadows.isEmpty ? null : shadows,
    );
  }
}
