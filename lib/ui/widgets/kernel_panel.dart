import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'player_panel_chrome.dart';
import 'remote_focusable.dart';

/// 播放页顶栏「MPV」打开的原版「播放内核」面板。
///
/// 与弹幕 / 片头片尾面板同用 [PlayerPanelShell] 居中浮层，不走设置页那份
/// `showLcbChoiceDialog` 白卡弹框。原版三档并排摆出；当前构建只接入 MPV，
/// 选中 ExoPlayer / MDK 时由调用方给出诚实提示，不假装切换成功。
class KernelPanel extends StatelessWidget {
  const KernelPanel({
    super.key,
    this.current = 'mpv',
    required this.onPick,
    required this.onClose,
  });

  static const options = <({String value, String label, String hint})>[
    (value: 'mpv', label: 'MPV', hint: '兼容模式最广，支持 PGS / ASS 字幕'),
    (value: 'exoplayer', label: 'ExoPlayer', hint: '仅 Android / iOS 可用'),
    (value: 'mdk', label: 'MDK', hint: 'libmdk，低开销并支持 FFmpeg 软解'),
  ];

  /// 当前真正在用的内核值；只有 'mpv' 已接入。
  final String current;
  final ValueChanged<String> onPick;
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
          PlayerPanelHeader(
            title: '播放内核',
            onClose: onClose,
            closeKey: const Key('kernel_panel_close'),
          ),
          for (final option in options)
            _KernelOptionCard(
              key: ValueKey('kernel-option:${option.value}'),
              label: option.label,
              hint: option.hint,
              selected: option.value == current,
              onTap: () => onPick(option.value),
            ),
          const PanelNote(
            '从当前进度继续播放。杜比 P5 出现紫绿画面时用 ExoPlayer + 硬解；'
            '不同内核的音轨、字幕能力可能不同。',
          ),
        ],
      ),
    );
  }
}

class _KernelOptionCard extends StatefulWidget {
  const _KernelOptionCard({
    super.key,
    required this.label,
    required this.hint,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String hint;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_KernelOptionCard> createState() => _KernelOptionCardState();
}

class _KernelOptionCardState extends State<_KernelOptionCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    const base = Color(0xFF26262A);
    final normal = widget.selected
        ? Color.alphaBlend(LcbColors.primary.withValues(alpha: 0.16), base)
        : base;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: ClickGestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: _hover
                  ? Color.alphaBlend(const Color(0x14FFFFFF), normal)
                  : normal,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.label,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: widget.selected
                              ? LcbColors.primary
                              : Colors.white,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        widget.hint,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF9A9AA2),
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.selected)
                  const Icon(Icons.check, size: 16, color: Color(0xCCFFFFFF)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
