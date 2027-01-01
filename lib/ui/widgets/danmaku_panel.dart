import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import 'player_panel_chrome.dart';

/// 原版底栏聊天气泡打开的是居中的「弹幕」设置面板（带标题与关闭钮），
/// 不是一键开关。这里按原版顺序摆真能生效的项：显示弹幕、选择弹幕入口、
/// 自动匹配、优先用视频自带的弹幕、覆盖整个屏幕（含黑边）、炫彩弹幕、
/// 样式（不透明度/字号/粗细/描边/显示区域/滚动时长）、屏蔽顶部/底部。
class DanmakuPanel extends StatelessWidget {
  const DanmakuPanel({
    super.key,
    required this.on,
    required this.onToggle,
    required this.blockTop,
    required this.onBlockTop,
    required this.blockBottom,
    required this.onBlockBottom,
    required this.style,
    required this.onStyle,
    required this.autoMatch,
    required this.onAutoMatch,
    required this.preferBuiltin,
    required this.onPreferBuiltin,
    required this.pickSubtitle,
    required this.pickBusy,
    required this.onPick,
    required this.onClose,
  });

  final bool on;
  final VoidCallback onToggle;
  final bool blockTop;
  final ValueChanged<bool> onBlockTop;
  final bool blockBottom;
  final ValueChanged<bool> onBlockBottom;
  final DanmakuStyle style;
  final ValueChanged<DanmakuStyle> onStyle;
  final bool autoMatch;
  final ValueChanged<bool> onAutoMatch;

  /// 优先用视频自带的弹幕（源或平台自带弹幕时先用它）。
  final bool preferBuiltin;
  final ValueChanged<bool> onPreferBuiltin;

  /// 「选择弹幕」行下面那行小字：未配置源 / 正在加载弹幕… / 当前匹配与条数 / 失败原因。
  final String pickSubtitle;

  /// 正在自动匹配或取某一集弹幕时，行尾显示小转圈。
  final bool pickBusy;

  final VoidCallback onPick;

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.maybeOf(context)?.size.height ?? 720;
    return PlayerPanelShell(
      width: 400,
      maxHeight: (screen - 72).clamp(320.0, 760.0),
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PanelHeader(onClose: onClose),
          _SwitchRow(
            key: const Key('danmaku_switch_display'),
            label: '显示弹幕',
            value: on,
            onChanged: (_) => onToggle(),
          ),
          _PickRow(
            subtitle: pickSubtitle,
            busy: pickBusy,
            onTap: onPick,
          ),
          _SwitchRow(
            key: const Key('danmaku_switch_auto'),
            label: '自动匹配弹幕',
            value: autoMatch,
            onChanged: onAutoMatch,
          ),
          _SwitchRow(
            key: const Key('danmaku_switch_prefer_builtin'),
            label: '优先用视频自带的弹幕',
            subtitle: '源或平台自带弹幕时先用它，没有再用软件的弹幕源；关掉则反过来',
            value: preferBuiltin,
            onChanged: onPreferBuiltin,
          ),
          _SwitchRow(
            key: const Key('danmaku_switch_full_screen'),
            label: '覆盖整个屏幕（含黑边）',
            value: style.coverFullScreen,
            onChanged: (v) => onStyle(style.copyWith(coverFullScreen: v)),
          ),
          _SwitchRow(
            key: const Key('danmaku_switch_colorful'),
            label: '炫彩弹幕',
            subtitle: '把一部分白色弹幕换成彩色和渐变描边，对之后出现的弹幕生效',
            value: style.colorful,
            onChanged: (v) => onStyle(style.copyWith(colorful: v)),
          ),
          _SliderRow(
            key: const Key('danmaku_slider_opacity'),
            label: '不透明度',
            value: style.opacity,
            min: 0.2,
            max: 1.0,
            onChanged: (v) => onStyle(style.copyWith(opacity: v)),
            format: (v) => '${(v * 100).round()}%',
          ),
          _SliderRow(
            key: const Key('danmaku_slider_font_size'),
            label: '字号',
            value: style.fontSize,
            min: 12,
            max: 36,
            onChanged: (v) => onStyle(style.copyWith(fontSize: v.roundToDouble())),
            format: (v) => '${v.round()}',
          ),
          _SliderRow(
            key: const Key('danmaku_slider_weight'),
            label: '粗细',
            value: style.fontWeight.toDouble().clamp(0, 2).toDouble(),
            min: 0,
            max: 2,
            divisions: 2,
            onChanged: (v) {
              final level = v.round().clamp(0, 2);
              if (level == style.fontWeight) return;
              onStyle(style.copyWith(fontWeight: level));
            },
            format: (v) => _weightLabel(v.round()),
          ),
          _SliderRow(
            key: const Key('danmaku_slider_stroke'),
            label: '描边',
            value: style.strokeWidth,
            min: 0.5,
            max: 3.0,
            onChanged: (v) => onStyle(style.copyWith(strokeWidth: _round1(v))),
            format: (v) => v.toStringAsFixed(1),
          ),
          _SliderRow(
            key: const Key('danmaku_slider_area'),
            label: '显示区域',
            value: style.displayArea,
            min: 0.25,
            max: 1.0,
            onChanged: (v) => onStyle(style.copyWith(displayArea: v)),
            format: (v) => '${(v * 100).round()}%',
          ),
          _SliderRow(
            key: const Key('danmaku_slider_scroll'),
            label: '滚动时长',
            value: style.scrollSeconds,
            min: 5,
            max: 20,
            onChanged: (v) =>
                onStyle(style.copyWith(scrollSeconds: v.roundToDouble())),
            format: (v) => '${v.round()}秒',
          ),
          _SwitchRow(
            key: const Key('danmaku_switch_block_top'),
            label: '屏蔽顶部弹幕',
            value: blockTop,
            onChanged: onBlockTop,
          ),
          _SwitchRow(
            key: const Key('danmaku_switch_block_bottom'),
            label: '屏蔽底部弹幕',
            value: blockBottom,
            onChanged: onBlockBottom,
          ),
        ],
      ),
    );
  }

  static String _weightLabel(int level) =>
      level <= 0 ? '细' : (level >= 2 ? '粗' : '中等');

  static double _round1(double v) => (v * 10).round() / 10;
}

/// 面板标题栏：左「弹幕」，右圆形关闭钮。
class _PanelHeader extends StatelessWidget {
  const _PanelHeader({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 10, 4),
    child: Row(
      children: [
        const Expanded(
          child: Text(
            '弹幕',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
        InkWell(
          key: const Key('danmaku_panel_close'),
          onTap: onClose,
          overlayColor: playerPanelInkOverlay,
          customBorder: const CircleBorder(),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0x33FFFFFF)),
            ),
            child: const Icon(Icons.close, size: 15, color: Colors.white),
          ),
        ),
      ],
    ),
  );
}

/// 「选择弹幕」入口行：主标题 + 当前状态副标题 + 右箭头（或加载转圈）。
class _PickRow extends StatelessWidget {
  const _PickRow({
    required this.subtitle,
    required this.busy,
    required this.onTap,
  });

  final String subtitle;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
    child: Material(
      color: const Color(0x1FFFFFFF),
      borderRadius: BorderRadius.circular(LcbRadius.field),
      child: InkWell(
        borderRadius: BorderRadius.circular(LcbRadius.field),
        overlayColor: playerPanelInkOverlay,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '选择弹幕',
                      style: TextStyle(
                        fontSize: LcbType.bodyLarge,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: LcbType.labelSmall,
                        color: LcbColors.quietLabel,
                      ),
                    ),
                  ],
                ),
              ),
              if (busy)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white70,
                  ),
                )
              else
                Icon(
                  Icons.chevron_right,
                  size: 20,
                  color: LcbColors.quietLabel,
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    super.key,
    required this.label,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final sub = subtitle;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, sub == null ? 3 : 6, 12, sub == null ? 3 : 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: LcbType.bodyLarge,
                    color: Colors.white,
                  ),
                ),
                if (sub != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    style: TextStyle(
                      fontSize: LcbType.labelSmall,
                      height: 1.35,
                      color: LcbColors.quietLabel,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Transform.scale(
            scale: 0.82,
            child: CupertinoSwitch(
              value: value,
              activeTrackColor: LcbColors.primary,
              inactiveTrackColor: const Color(0xFF48484A),
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    this.divisions,
    required this.onChanged,
    required this.format,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;
  final String Function(double) format;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
    child: Row(
      children: [
        SizedBox(
          width: 64,
          child: Text(
            label,
            style: const TextStyle(fontSize: LcbType.body, color: Colors.white),
          ),
        ),
        Expanded(
          child: SizedBox(
            height: 32,
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: LcbColors.primary,
                inactiveTrackColor: const Color(0x33FFFFFF),
                thumbColor: Colors.white,
                overlayShape: SliderComponentShape.noOverlay,
                trackHeight: 2.5,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
                tickMarkShape: SliderTickMarkShape.noTickMark,
              ),
              child: Slider(
                value: value.clamp(min, max).toDouble(),
                min: min,
                max: max,
                divisions: divisions,
                onChanged: onChanged,
              ),
            ),
          ),
        ),
        SizedBox(
          width: 46,
          child: Text(
            format(value),
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: LcbType.labelSmall,
              color: LcbColors.quietLabel,
            ),
          ),
        ),
      ],
    ),
  );
}
