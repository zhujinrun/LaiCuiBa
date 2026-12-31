import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import 'player_panel_chrome.dart';

/// 原版底栏聊天气泡打开的是「弹幕」设置面板，不是一键开关。
/// 这里按原版顺序摆真能生效的项：显示开关、选择弹幕入口、自动匹配、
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
    required this.hasSource,
    required this.autoMatch,
    required this.onAutoMatch,
    required this.pickSubtitle,
    required this.pickBusy,
    required this.onPick,
  });

  final bool on;
  final VoidCallback onToggle;
  final bool blockTop;
  final ValueChanged<bool> onBlockTop;
  final bool blockBottom;
  final ValueChanged<bool> onBlockBottom;
  final DanmakuStyle style;
  final ValueChanged<DanmakuStyle> onStyle;
  final bool hasSource;
  final bool autoMatch;
  final ValueChanged<bool> onAutoMatch;

  /// 「选择弹幕」行下面那行小字：未配置源 / 正在加载弹幕… / 当前匹配与条数 / 失败原因。
  final String pickSubtitle;

  /// 正在自动匹配或取某一集弹幕时，行尾显示小转圈。
  final bool pickBusy;

  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) => PlayerPanelShell(
    width: 340,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SwitchRow(label: '显示弹幕', value: on, onChanged: (_) => onToggle()),
        _PickRow(
          subtitle: pickSubtitle,
          busy: pickBusy,
          onTap: onPick,
        ),
        _SwitchRow(
          label: '自动匹配弹幕',
          value: autoMatch,
          onChanged: onAutoMatch,
        ),
        _SliderRow(
          label: '不透明度',
          value: style.opacity,
          min: 0.2,
          max: 1.0,
          onChanged: (v) => onStyle(style.copyWith(opacity: v)),
          format: (v) => '${(v * 100).round()}%',
        ),
        _SliderRow(
          label: '字号',
          value: style.fontSize,
          min: 12,
          max: 36,
          onChanged: (v) => onStyle(style.copyWith(fontSize: v.roundToDouble())),
          format: (v) => '${v.round()}',
        ),
        _ChoiceRow(
          label: '粗细',
          value: _weightLabel(style.fontWeight),
          onTap: () => onStyle(
            style.copyWith(fontWeight: (style.fontWeight + 1) % 3),
          ),
        ),
        _SliderRow(
          label: '描边',
          value: style.strokeWidth,
          min: 0.5,
          max: 3.0,
          onChanged: (v) =>
              onStyle(style.copyWith(strokeWidth: _round1(v))),
          format: (v) => v.toStringAsFixed(1),
        ),
        _SliderRow(
          label: '显示区域',
          value: style.displayArea,
          min: 0.25,
          max: 1.0,
          onChanged: (v) => onStyle(style.copyWith(displayArea: v)),
          format: (v) => '${(v * 100).round()}%',
        ),
        _SliderRow(
          label: '滚动时长',
          value: style.scrollSeconds,
          min: 5,
          max: 20,
          onChanged: (v) => onStyle(style.copyWith(scrollSeconds: v.roundToDouble())),
          format: (v) => '${v.round()}秒',
        ),
        const PanelGroupHeader('屏蔽区域'),
        _SwitchRow(
          label: '屏蔽顶部弹幕',
          value: blockTop,
          onChanged: onBlockTop,
        ),
        _SwitchRow(
          label: '屏蔽底部弹幕',
          value: blockBottom,
          onChanged: onBlockBottom,
        ),
        if (!hasSource)
          const PanelNote('还没有可用的弹幕源，可在 设置 > 弹幕源 里添加或启用一个。'),
      ],
    ),
  );

  static String _weightLabel(int level) =>
      level <= 0 ? '细' : (level >= 2 ? '粗' : '中等');

  static double _round1(double v) => (v * 10).round() / 10;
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
                    // ignore: prefer_const_constructors
                    SizedBox(height: 2),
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
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: LcbType.bodyLarge, color: Colors.white),
          ),
        ),
        Switch(
          value: value,
          activeThumbColor: LcbColors.primary,
          onChanged: onChanged,
        ),
      ],
    ),
  );
}

/// 点击循环切换档位的一行（粗细）。
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          SizedBox(
            width: 78,
            child: Text(
              label,
              style: const TextStyle(fontSize: LcbType.body, color: Colors.white),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: LcbType.body, color: LcbColors.quietLabel),
            ),
          ),
          Icon(Icons.unfold_more, size: 16, color: LcbColors.quietLabel),
        ],
      ),
    ),
  );
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    required this.format,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final String Function(double) format;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
    child: Row(
      children: [
        SizedBox(
          width: 78,
          child: Text(
            label,
            style: const TextStyle(fontSize: LcbType.body, color: Colors.white),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: LcbColors.primary,
              inactiveTrackColor: const Color(0x44FFFFFF),
              thumbColor: Colors.white,
              overlayShape: SliderComponentShape.noOverlay,
              trackHeight: 3,
            ),
            child: Slider(
              value: value.clamp(min, max).toDouble(),
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ),
        SizedBox(
          width: 44,
          child: Text(
            format(value),
            textAlign: TextAlign.right,
            style: TextStyle(fontSize: LcbType.labelSmall, color: LcbColors.quietLabel),
          ),
        ),
      ],
    ),
  );
}
