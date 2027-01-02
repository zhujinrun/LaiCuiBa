import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import 'choice_dialog.dart' show showLcbChoiceDialog;
import 'remote_focusable.dart';
import 'subtitle_style.dart';

/// 原版「字幕 → 样式」页签里的预置颜色；最后一项是自定义取色。
const subtitleTextSwatches = <int>[
  0xFFFFFFFF,
  0xFFFFE14D,
  0xFF4DD8E8,
  0xFF6BE07A,
  0xFFF08AB8,
  0xFFFFA94D,
];

const subtitleOutlineSwatches = <int>[
  0xFF000000,
  0xFF4A4A4A,
  0xFFFFFFFF,
  0xFF2A6CDF,
  0xFFD93B3B,
];

const subtitleFontChoices = <String, String>{
  '': '默认',
  'sans-serif': '黑体',
  'serif': '宋体',
  'monospace': '等宽',
};

/// 播放页右侧字幕抽屉里的「样式」页签。
///
/// 预览、大小/位置/描边滑块、文字与描边色板、字体、粗体、半透明底与
/// 「覆盖字幕自带样式」全部直接改 [SubtitleStylePref] / 字号，立即生效并写回设置。
class SubtitleStyleTab extends StatelessWidget {
  const SubtitleStyleTab({
    super.key,
    required this.subtitleSize,
    required this.style,
    required this.onSizeChanged,
    required this.onStyleChanged,
  });

  final int subtitleSize;
  final SubtitleStylePref style;
  final ValueChanged<int> onSizeChanged;
  final ValueChanged<SubtitleStylePref> onStyleChanged;

  @override
  Widget build(BuildContext context) {
    final sizeScale = (subtitleSize / LcbSubtitleStyle.standard).clamp(
      0.5,
      2.0,
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _preview(sizeScale),
          const SizedBox(height: 10),
          _sliders(sizeScale),
          const SizedBox(height: 10),
          _swatches(context),
          const SizedBox(height: 10),
          _fontAndSwitches(context),
        ],
      ),
    );
  }

  Widget _preview(double sizeScale) {
    final preview = LcbSubtitleStyle.ofStyle(subtitleSize, style).style;
    return Container(
      height: 76,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(LcbRadius.card),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3B546F), Color(0xFF8A6A4E)],
        ),
      ),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          '字幕预览 Subtitle',
          style: preview.copyWith(
            fontSize: (14 * sizeScale).clamp(10.0, 24.0),
            backgroundColor: style.translucentBg
                ? const Color(0x99000000)
                : null,
          ),
        ),
      ),
    );
  }

  Widget _sliders(double sizeScale) => _card(
    children: [
      _sliderRow(
        label: '大小',
        value: sizeScale,
        min: 0.5,
        max: 2.0,
        display: '${(sizeScale * 100).round()}%',
        onChanged: (v) => onSizeChanged(
          (LcbSubtitleStyle.standard * v).round().clamp(16, 64),
        ),
      ),
      _sliderRow(
        label: '位置',
        value: style.position,
        min: 0,
        max: 1,
        display: style.position <= 0.001
            ? '默认'
            : '${(style.position * 100).round()}%',
        onChanged: (v) => onStyleChanged(style.copyWith(position: v)),
      ),
      _sliderRow(
        label: '描边',
        value: style.stroke,
        min: 0,
        max: 3,
        display: style.stroke.toStringAsFixed(1),
        onChanged: (v) => onStyleChanged(style.copyWith(stroke: v)),
      ),
    ],
  );

  Widget _swatches(BuildContext context) => _card(
    children: [
      _swatchGroup(
        context: context,
        label: '文字颜色',
        keyPrefix: 'subtitle-text-swatch',
        colors: subtitleTextSwatches,
        selected: style.textColor,
        onPick: (c) =>
            onStyleChanged(style.copyWith(textColor: c | 0xFF000000)),
      ),
      const SizedBox(height: 12),
      _swatchGroup(
        context: context,
        label: '描边颜色',
        keyPrefix: 'subtitle-outline-swatch',
        colors: subtitleOutlineSwatches,
        selected: style.outlineColor,
        onPick: (c) =>
            onStyleChanged(style.copyWith(outlineColor: c | 0xFF000000)),
      ),
    ],
  );

  Widget _fontAndSwitches(BuildContext context) => _card(
    children: [
      ClickGestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () async {
          final picked = await showLcbChoiceDialog<String>(
            context: context,
            title: '字幕字体',
            options: [
              for (final entry in subtitleFontChoices.entries)
                (value: entry.key, label: entry.value, hint: null),
            ],
            isCurrent: (v) => v == style.fontFamily,
          );
          if (picked != null) {
            onStyleChanged(style.copyWith(fontFamily: picked));
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              const Text(
                '字体',
                style: TextStyle(fontSize: LcbType.body, color: Colors.white),
              ),
              const Spacer(),
              Text(
                subtitleFontChoices[style.fontFamily] ?? '默认',
                style: TextStyle(
                  fontSize: LcbType.body,
                  color: LcbColors.quietLabel,
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                CupertinoIcons.chevron_right,
                size: 14,
                color: LcbColors.quietLabel,
              ),
            ],
          ),
        ),
      ),
      _switchRow(
        label: '粗体',
        value: style.bold,
        onChanged: (v) => onStyleChanged(style.copyWith(bold: v)),
      ),
      _switchRow(
        label: '半透明底',
        subtitle: '文字后面垫一块黑底，亮的画面上也看得清',
        value: style.translucentBg,
        onChanged: (v) => onStyleChanged(style.copyWith(translucentBg: v)),
      ),
      _switchRow(
        label: '覆盖字幕自带样式',
        subtitle: 'ASS 特效字幕也改用这里的样式（特效会变成普通文字）',
        value: style.overrideAssStyle,
        onChanged: (v) => onStyleChanged(style.copyWith(overrideAssStyle: v)),
      ),
    ],
  );

  Widget _card({required List<Widget> children}) => Container(
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
    decoration: BoxDecoration(
      color: const Color(0x1FFFFFFF),
      borderRadius: BorderRadius.circular(LcbRadius.card),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  Widget _sliderRow({
    required String label,
    required double value,
    required double min,
    required double max,
    required String display,
    required ValueChanged<double> onChanged,
  }) => Row(
    children: [
      SizedBox(
        width: 34,
        child: Text(
          label,
          style: const TextStyle(fontSize: LcbType.body, color: Colors.white),
        ),
      ),
      Expanded(
        child: CupertinoSlider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          activeColor: LcbColors.primary,
          thumbColor: Colors.white,
          onChanged: onChanged,
        ),
      ),
      SizedBox(
        width: 38,
        child: Text(
          display,
          textAlign: TextAlign.right,
          style: TextStyle(
            fontSize: LcbType.caption,
            color: LcbColors.quietLabel,
          ),
        ),
      ),
    ],
  );

  Widget _swatchGroup({
    required BuildContext context,
    required String label,
    required String keyPrefix,
    required List<int> colors,
    required int selected,
    required ValueChanged<int> onPick,
  }) {
    final isCustom = !colors.contains(selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: LcbType.body, color: Colors.white),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final color in colors) ...[
              _swatch(
                key: ValueKey('$keyPrefix-${color.toRadixString(16)}'),
                color: color,
                selected: selected == color,
                onTap: () => onPick(color),
              ),
              const SizedBox(width: 10),
            ],
            _customSwatch(
              context: context,
              selected: isCustom,
              color: isCustom ? selected : null,
              onPick: onPick,
            ),
          ],
        ),
      ],
    );
  }

  Widget _swatch({
    Key? key,
    required int color,
    required bool selected,
    required VoidCallback onTap,
  }) => ClickGestureDetector(
    key: key,
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Color(color),
        border: Border.all(
          color: selected ? Colors.white : const Color(0x55FFFFFF),
          width: selected ? 2 : 1,
        ),
      ),
    ),
  );

  Widget _customSwatch({
    required BuildContext context,
    required bool selected,
    required int? color,
    required ValueChanged<int> onPick,
  }) => ClickGestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () async {
      final picked = await _showColorPicker(
        context,
        color == null ? const Color(0xFFFFFFFF) : Color(color),
      );
      if (picked != null) onPick(picked);
    },
    child: Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color == null ? const Color(0x33FFFFFF) : Color(color),
        border: Border.all(
          color: selected ? Colors.white : const Color(0x55FFFFFF),
          width: selected ? 2 : 1,
        ),
      ),
      child: const Icon(Icons.colorize, size: 14, color: Colors.white),
    ),
  );

  Widget _switchRow({
    required String label,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: LcbType.body,
                  color: Colors.white,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: LcbType.label,
                    color: LcbColors.quietLabel,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 10),
        CupertinoSwitch(
          value: value,
          activeTrackColor: LcbColors.primary,
          onChanged: onChanged,
        ),
      ],
    ),
  );
}

Future<int?> _showColorPicker(BuildContext context, Color initial) async {
  final controller = TextEditingController(
    text:
        '#${initial.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
  );
  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: const Color(0xFF26262A),
      title: const Text(
        '自定义颜色',
        style: TextStyle(fontSize: 16, color: Colors.white),
      ),
      content: SizedBox(
        width: 260,
        child: TextField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            labelText: 'HEX（如 #FF8800）',
            labelStyle: TextStyle(color: Color(0xFFA1A1A6)),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: Color(0x55FFFFFF)),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, controller.text),
          child: const Text('确定'),
        ),
      ],
    ),
  );
  controller.dispose();
  if (result == null) return null;
  final hex = result.trim().replaceFirst('#', '');
  final full = hex.length == 6 ? 'FF$hex' : hex;
  if (full.length != 8) return null;
  return int.tryParse(full, radix: 16);
}
