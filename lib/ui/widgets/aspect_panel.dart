import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../services/picture.dart';
import '../../services/player_orientation.dart';
import 'player_panel_chrome.dart';
import 'remote_focusable.dart';

/// 播放页底栏「比例」按钮弹出的面板：画面比例九档 + 屏幕方向四档。
///
/// 对齐原版 1.1.9：顶部标题 + 圆形关闭钮，中间是胶囊档位（自适应 / 裁剪铺满
/// / 拉伸全屏 / 高度拉伸 / 宽度拉伸 / 16:9 / 4:3 / 1:1 / 9:16），下方跟着当前
/// 比例的说明；再往下是「屏幕方向」（自动 / 横屏 / 竖屏 / 跟随手机）和一行
/// 检测/行为说明。点档位即时生效、面板不自动关（可以边看画面边换档），
/// 关闭走右上角圆钮或点面板外。
class AspectPanel extends StatelessWidget {
  const AspectPanel({
    super.key,
    required this.mode,
    required this.onMode,
    required this.orientation,
    required this.onOrientation,
    required this.onClose,
    this.videoWidth,
    this.videoHeight,
  });

  final AspectMode mode;
  final ValueChanged<AspectMode> onMode;
  final PlayerOrientationMode orientation;
  final ValueChanged<PlayerOrientationMode> onOrientation;
  final VoidCallback onClose;

  /// 视频解码尺寸（`video-params` 的 dw × dh）；未出画面时为 null。
  final int? videoWidth;
  final int? videoHeight;

  static const _hintStyle = TextStyle(
    fontSize: 11.5,
    height: 1.4,
    color: Color(0xA6FFFFFF),
  );

  @override
  Widget build(BuildContext context) {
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
                    '画面比例',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                InkWell(
                  key: const Key('aspect-panel-close'),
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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 7,
                  children: [
                    for (final m in AspectMode.values)
                      _ChoiceChip(
                        key: Key('aspect-chip-${m.slug}'),
                        label: m.label,
                        selected: m == mode,
                        onTap: () => onMode(m),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(mode.description, style: _hintStyle),
                const SizedBox(height: 12),
                const Text(
                  '屏幕方向',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 7,
                  children: [
                    for (final o in PlayerOrientationMode.values)
                      _ChoiceChip(
                        key: Key('orientation-chip-${o.slug}'),
                        label: o.label,
                        selected: o == orientation,
                        onTap: () => onOrientation(o),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  playerOrientationHint(
                    orientation,
                    width: videoWidth,
                    height: videoHeight,
                  ),
                  style: _hintStyle,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 深色面板上的胶囊选项：选中用主题色实心，未选中灰底白字，悬停微亮。
class _ChoiceChip extends StatefulWidget {
  const _ChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_ChoiceChip> createState() => _ChoiceChipState();
}

class _ChoiceChipState extends State<_ChoiceChip> {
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
          // 让宽度随文字收紧、只在 32 高里垂直居中。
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
