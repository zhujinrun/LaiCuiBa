import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../services/picture.dart';
import 'player_panel_chrome.dart';
import 'remote_focusable.dart';

/// 播放页底栏「画面」按钮弹出的面板。
///
/// 对齐原版 1.1.9：居中弹框，标题「画面调节」+ 圆形关闭钮；上面一排预设
/// （臻彩 / 自然 / 动漫 与「＋ 存为预设」，自定义预设长按可删），中间五个
/// 滑块（亮度 / 对比度 / 饱和度 / 色相 / 伽马，按百分比显示，0% 是原始画面）；
/// 下面「Anime4K 增强」「黑边虚化」两个开关，底部一行左侧说明、右侧「恢复原始」。
/// 点预设 / 拖滑块即时生效、面板不自动关（和比例面板一样能边看边调），关闭走
/// 右上角圆钮或点面板外。
class PicturePanel extends StatelessWidget {
  const PicturePanel({
    super.key,
    required this.adjust,
    required this.onAdjust,
    required this.onClose,
    this.presets = const [],
    this.onPresetsChanged,
    this.anime4k = false,
    this.onAnime4k,
    this.letterboxBlur = false,
    this.onLetterboxBlur,
  });

  final PictureAdjust adjust;
  final ValueChanged<PictureAdjust> onAdjust;
  final VoidCallback onClose;

  /// 用户自己存的预设；内置三档固定在 [PicturePreset.builtIns]。
  final List<PicturePreset> presets;
  final ValueChanged<List<PicturePreset>>? onPresetsChanged;

  final bool anime4k;
  final ValueChanged<bool>? onAnime4k;

  final bool letterboxBlur;
  final ValueChanged<bool>? onLetterboxBlur;

  static const _hintStyle = TextStyle(
    fontSize: 11.5,
    height: 1.4,
    color: Color(0xA6FFFFFF),
  );

  @override
  Widget build(BuildContext context) {
    final allPresets = <PicturePreset>[...PicturePreset.builtIns, ...presets];
    return PlayerPanelShell(
      width: 392,
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 10, 2),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    '画面调节',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                InkWell(
                  key: const Key('picture-panel-close'),
                  onTap: onClose,
                  overlayColor: playerPanelInkOverlay,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: LcbColors.primaryDim.withValues(alpha: 0.55),
                      ),
                    ),
                    child: const Icon(Icons.close, size: 14, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 第一排只放预设胶囊，预设多了自己换行；「恢复原始」统一放底部。
                Wrap(
                  spacing: 6,
                  runSpacing: 7,
                  children: [
                    for (final preset in allPresets)
                      _PresetChip(
                        key: Key('picture-preset-${preset.name}'),
                        label: preset.name,
                        selected: preset.adjust == adjust,
                        onTap: () => onAdjust(preset.adjust),
                        onLongPress: preset.builtin
                            ? null
                            : () => _confirmDelete(context, preset),
                      ),
                    _PresetChip(
                      key: const Key('picture-preset-save'),
                      label: '＋ 存为预设',
                      selected: false,
                      onTap: () => _savePreset(context),
                    ),
                  ],
                ),
                if (presets.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  const Text('长按预设可删除', style: _hintStyle),
                ],
                const SizedBox(height: 10),
                _AdjustSlider(
                  key: const Key('picture-slider-brightness'),
                  label: '亮度',
                  value: adjust.brightness,
                  onChanged: (v) => onAdjust(adjust.copyWith(brightness: v)),
                ),
                _AdjustSlider(
                  key: const Key('picture-slider-contrast'),
                  label: '对比度',
                  value: adjust.contrast,
                  onChanged: (v) => onAdjust(adjust.copyWith(contrast: v)),
                ),
                _AdjustSlider(
                  key: const Key('picture-slider-saturation'),
                  label: '饱和度',
                  value: adjust.saturation,
                  onChanged: (v) => onAdjust(adjust.copyWith(saturation: v)),
                ),
                _AdjustSlider(
                  key: const Key('picture-slider-hue'),
                  label: '色相',
                  value: adjust.hue,
                  onChanged: (v) => onAdjust(adjust.copyWith(hue: v)),
                ),
                _AdjustSlider(
                  key: const Key('picture-slider-gamma'),
                  label: '伽马',
                  value: adjust.gamma,
                  onChanged: (v) => onAdjust(adjust.copyWith(gamma: v)),
                ),
                const SizedBox(height: 8),
                _EffectSwitch(
                  key: const Key('picture-anime4k'),
                  label: 'Anime4K 增强',
                  subtitle: 'Anime4K CNN x2 着色器，仅 MPV 内核',
                  value: anime4k,
                  onChanged: onAnime4k,
                ),
                _EffectSwitch(
                  key: const Key('picture-letterbox-blur'),
                  label: '黑边虚化',
                  subtitle: '画面和屏幕比例不同时，用模糊的画面填满黑边（MPV / MDK）',
                  value: letterboxBlur,
                  onChanged: onLetterboxBlur,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '0% 是原始画面；这里的亮度和屏幕亮度分开',
                        style: _hintStyle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _ResetButton(
                      key: const Key('picture-reset'),
                      enabled: !adjust.isNeutral,
                      onTap: () => onAdjust(PictureAdjust.none),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _savePreset(BuildContext context) async {
    var typed = '';
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xF21C1C1E),
        title: const Text(
          '保存为预设',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        content: TextField(
          key: const Key('picture-preset-name'),
          autofocus: true,
          maxLength: 12,
          style: const TextStyle(fontSize: 14, color: Colors.white),
          decoration: const InputDecoration(
            hintText: '预设名称',
            hintStyle: TextStyle(color: Color(0x80FFFFFF)),
            counterText: '',
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: Color(0x33FFFFFF)),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: Colors.white),
            ),
          ),
          onChanged: (v) => typed = v,
          onSubmitted: (v) => Navigator.of(dialogContext).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            key: const Key('picture-preset-save-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(typed),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (name == null || !context.mounted) return;
    final preset = PicturePreset(
      name: PicturePreset.cleanName(name),
      adjust: adjust,
    );
    // 同名预设按「覆盖」处理：新的一组值顶掉旧的，不堆同名项。
    final next = <PicturePreset>[
      for (final p in presets)
        if (p.name != preset.name) p,
      preset,
    ];
    onPresetsChanged?.call(next);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text('已保存预设“${preset.name}”'),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    PicturePreset preset,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xF21C1C1E),
        title: Text(
          '删除预设“${preset.name}”？',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            key: const Key('picture-preset-delete-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    onPresetsChanged?.call([
      for (final p in presets)
        if (p.name != preset.name) p,
    ]);
  }
}

/// 深色面板上的胶囊预设：选中用主题色实心，未选中灰底白字，悬停微亮。
/// 自定义预设支持长按（或桌面右键）删除。
class _PresetChip extends StatefulWidget {
  const _PresetChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.onLongPress,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  State<_PresetChip> createState() => _PresetChipState();
}

class _PresetChipState extends State<_PresetChip> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: ClickGestureDetector(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onSecondaryTap: widget.onLongPress,
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? LcbColors.primary
                : (_hover ? const Color(0x2EFFFFFF) : const Color(0x1AFFFFFF)),
            borderRadius: BorderRadius.circular(8),
          ),
          // 不能用 Container.alignment：Wrap 里会给子项传松约束，
          // alignment 会把每颗胶囊撑满整行。用 widthFactor: 1 的 Center
          // 让宽度随文字收紧、只在 28 高里垂直居中。
          child: Center(
            widthFactor: 1,
            child: Text(
              widget.label,
              maxLines: 1,
              style: TextStyle(
                fontSize: 12,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 单条调节滑块：左标签、中滑条、右百分比（0% 为原始画面）。
class _AdjustSlider extends StatelessWidget {
  const _AdjustSlider({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final v = value.clamp(-100, 100);
    return SizedBox(
      height: 32,
      child: Row(
        children: [
          SizedBox(
            width: 42,
            child: Text(
              label,
              style: const TextStyle(fontSize: 12.5, color: Colors.white),
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 3,
                activeTrackColor: LcbColors.primary,
                inactiveTrackColor: const Color(0x33FFFFFF),
                thumbColor: LcbColors.primary,
                overlayColor: LcbColors.primary.withValues(alpha: 0.16),
                thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 5.5,
                ),
                overlayShape: const RoundSliderOverlayShape(
                  overlayRadius: 12,
                ),
                trackShape: const RectangularSliderTrackShape(),
              ),
              child: Slider(
                value: v.toDouble(),
                min: -100,
                max: 100,
                onChanged: (x) => onChanged(x.round()),
              ),
            ),
          ),
          SizedBox(
            width: 42,
            child: Text(
              '$v%',
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 11.5,
                color: Color(0xFFB8B8BE),
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 面板里的效果开关：标题 + 一行说明 + 右侧开关。
class _EffectSwitch extends StatelessWidget {
  const _EffectSwitch({
    super.key,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.35,
                    color: Color(0xA6FFFFFF),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Transform.scale(
            scale: 0.72,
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

/// 底部「恢复原始」按钮：与预设胶囊同高同圆角的描边样式；
/// 可用时主题色描边与文字，禁用（画面已是原始值）时淡灰。
class _ResetButton extends StatefulWidget {
  const _ResetButton({
    super.key,
    required this.enabled,
    required this.onTap,
  });

  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_ResetButton> createState() => _ResetButtonState();
}

class _ResetButtonState extends State<_ResetButton> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    final fill = !enabled
        ? const Color(0x0AFFFFFF)
        : (_hover
            ? LcbColors.primary.withValues(alpha: 0.28)
            : LcbColors.primary.withValues(alpha: 0.16));
    final border = !enabled
        ? const Color(0x26FFFFFF)
        : LcbColors.primary.withValues(alpha: _hover ? 0.85 : 0.55);
    final labelColor = !enabled
        ? const Color(0x66FFFFFF)
        : (_hover ? Colors.white : LcbColors.primary);
    return MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: ClickGestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? widget.onTap : null,
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: fill,
            border: Border.all(color: border),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            widthFactor: 1,
            child: Text(
              '恢复原始',
              maxLines: 1,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: labelColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
