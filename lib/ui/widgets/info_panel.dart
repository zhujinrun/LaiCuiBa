import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'player_panel_chrome.dart';
import 'remote_focusable.dart';

/// 原版「信息显示」面板：居中弹框，标题「信息显示」+ 圆形关闭钮；
/// 六行每项可选 关 / 左上 / 右上 / 左下 / 右下，迷你进度条只有 关 / 开。
/// 选完即时生效、面板不自动关，关闭走右上角圆钮或点面板外。
class InfoPanel extends StatelessWidget {
  const InfoPanel({
    super.key,
    required this.positions,
    required this.onChanged,
    required this.miniProgress,
    required this.onMiniProgress,
    required this.onClose,
  });

  static const rows = [
    ('battery', '电量'),
    ('clock', '当前时间'),
    ('frameRate', '视频帧率'),
    ('resolution', '分辨率'),
    ('progress', '播放进度'),
    ('speed', '网速'),
  ];
  static const spots = [
    ('off', '关'),
    ('topLeft', '左上'),
    ('topRight', '右上'),
    ('bottomLeft', '左下'),
    ('bottomRight', '右下'),
  ];

  static const _hintStyle = TextStyle(
    fontSize: 11.5,
    height: 1.4,
    color: Color(0xA6FFFFFF),
  );

  final Map<String, String> positions;
  final ValueChanged<Map<String, String>> onChanged;
  final bool miniProgress;
  final ValueChanged<bool> onMiniProgress;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => PlayerPanelShell(
    width: 400,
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
                  '信息显示',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              InkWell(
                key: const Key('info-panel-close'),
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
          padding: const EdgeInsets.fromLTRB(16, 4, 12, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (key, label) in rows)
                _Row(
                  label: label,
                  children: [
                    for (final (slug, text) in spots)
                      _Chip(
                        label: text,
                        selected: (positions[key] ?? 'off') == slug,
                        onTap: () => onChanged({...positions, key: slug}),
                      ),
                  ],
                ),
              _Row(
                label: '迷你进度条',
                alignRight: true,
                children: [
                  _Chip(
                    label: '关',
                    selected: !miniProgress,
                    onTap: () => onMiniProgress(false),
                  ),
                  _Chip(
                    label: '开',
                    selected: miniProgress,
                    onTap: () => onMiniProgress(true),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                '选中的信息常驻在画面角落，不随操作菜单隐藏。帧率需要 MPV 或 MDK 内核，'
                'ExoPlayer 下显示 --。迷你进度条是画面最底下一条线：蓝色已播放、浅蓝已缓冲，'
                '详情页小窗、全屏和系统悬浮小窗都会显示。',
                style: _hintStyle,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.children,
    this.alignRight = false,
  });

  final String label;
  final List<Widget> children;
  final bool alignRight;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 34,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: Colors.white),
          ),
        ),
        const SizedBox(width: 6),
        if (alignRight)
          Align(
            alignment: Alignment.centerRight,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 5,
              children: children,
            ),
          )
        else
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 5,
            children: children,
          ),
      ],
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MouseRegion(
    cursor: SystemMouseCursors.click,
    child: ClickGestureDetector(
      onTap: onTap,
      child: Container(
        width: label.length > 1 ? 38 : 26,
        height: 24,
        decoration: BoxDecoration(
          color: selected ? Colors.white : const Color(0xFF2B2B2D),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? Colors.black : const Color(0xFFB8B8BE),
            ),
          ),
        ),
      ),
    ),
  );
}
