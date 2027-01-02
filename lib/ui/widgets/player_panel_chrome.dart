import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'glass_surface.dart';
import 'remote_focusable.dart';

/// 播放页右下角那些浮层（字幕 / 轨道 / 画面比例 / 画面调节 / 选集）共用的外壳。
///
/// 这些面板原来各写一份 Container + 装饰 + 滚动区，宽度和圆角也是各写一遍的
/// 数字；拆成「字幕 / 比例 / 画面」三个之后就是五份，改一次样式要改五处。
/// 外壳只负责「长什么样」，内容仍然由各自的面板决定。
class PlayerPanelShell extends StatelessWidget {
  const PlayerPanelShell({
    super.key,
    required this.child,
    this.width = 300,
    this.scrollable = true,
    this.maxHeight,
    this.fillHeight = false,
    this.radius,
    this.framed = true,
    this.padding = const EdgeInsets.symmetric(vertical: 6),
    this.surfaceColor,
    this.glassEnabled,
  });

  final Widget child;
  final double width;

  /// 选集这类自己管滚动的面板传 false，免得滚动条套滚动条。
  final bool scrollable;

  /// 面板最大高度；空则按窗口高度留出上下边距后的旧公式。
  final double? maxHeight;

  /// 通栏抽屉（选择弹幕）由父级给定拉满的高度，不再夹一个 maxHeight。
  final bool fillHeight;

  /// 圆角；空则用默认卡片圆角。
  final BorderRadius? radius;

  /// 是否画边框与投影；贴边通栏抽屉不需要。
  final bool framed;

  /// 内容内边距；可滚动面板传 `EdgeInsets.zero` 自己管。
  final EdgeInsets padding;

  /// 表面底色；空则沿用播放器浮层默认色。
  final Color? surfaceColor;

  /// 是否启用液态玻璃；空则跟随设置页。
  final bool? glassEnabled;

  @override
  Widget build(BuildContext context) {
    // 一行 34、一组标题 24。窗口矮的时候跟着收，剩下的靠滚动，而不是把最后
    // 几行切在屏幕外。
    final screen = MediaQuery.maybeOf(context)?.size.height ?? 720;
    final limit = maxHeight ?? (screen - 220).clamp(180.0, 560.0);
    final content = scrollable
        ? SingleChildScrollView(
            padding: padding,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [child],
            ),
          )
        : child;
    final radiusValue = radius ?? BorderRadius.circular(LcbRadius.card);
    return LcbGlassSurface(
      color: surfaceColor ?? const Color(0xF21C1C1E),
      enabled: glassEnabled,
      borderRadius: radiusValue,
      child: Container(
        width: width,
        constraints: fillHeight
            ? const BoxConstraints()
            : BoxConstraints(maxHeight: limit),
        decoration: framed
            ? BoxDecoration(
                border: Border.all(color: const Color(0x1FFFFFFF)),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x66000000),
                    blurRadius: 24,
                    offset: Offset(0, 8),
                  ),
                ],
              )
            : null,
        child: content,
      ),
    );
  }
}

/// 播放页右侧通栏抽屉（「选择弹幕」「评论」）共用的外壳与标题栏。
///
/// 右侧通栏抽屉（「选择弹幕」「评论」）共用的外壳与标题栏：左侧 16 圆角、
/// 贴边无边框的暗色抽屉，以及「20/w700 白色标题 + 圆形关闭钮」的标题行。
/// 宽度由各抽屉自行指定（选择弹幕沿用 360，评论按原版 480），窄屏时不超过视口。
class PlayerDrawerShell extends StatelessWidget {
  const PlayerDrawerShell({
    super.key,
    required this.title,
    required this.onClose,
    required this.child,
    this.closeKey,
    this.width = 360,
    this.surfaceColor,
    this.glassEnabled,
    this.headerPadding,
    this.closeIconSize = 18,
  });

  final String title;
  final VoidCallback onClose;
  final Widget child;
  final Key? closeKey;
  final double width;
  final Color? surfaceColor;
  final bool? glassEnabled;

  /// 标题行内边距；空则用抽屉默认内边距。
  final EdgeInsets? headerPadding;
  final double closeIconSize;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.maybeOf(context);
    final topInset = media?.padding.top ?? 0;
    // 宽度由各抽屉指定；窄屏手机不超出视口。
    final effectiveWidth = media == null
        ? width
        : width.clamp(0.0, media.size.width);
    return PlayerPanelShell(
      width: effectiveWidth,
      fillHeight: true,
      scrollable: false,
      framed: false,
      radius: const BorderRadius.horizontal(left: Radius.circular(16)),
      padding: EdgeInsets.zero,
      surfaceColor: surfaceColor,
      glassEnabled: glassEnabled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding:
                headerPadding ?? EdgeInsets.fromLTRB(18, 16 + topInset, 10, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                InkWell(
                  key: closeKey,
                  onTap: onClose,
                  overlayColor: playerPanelInkOverlay,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: LcbColors.primaryDim.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Icon(
                      Icons.close,
                      size: closeIconSize,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// 通栏抽屉顶部的分段页签条（字幕抽屉 / 选集抽屉共用）。
class PlayerDrawerTabs extends StatelessWidget {
  const PlayerDrawerTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0x13FFFFFF),
        borderRadius: BorderRadius.circular(LcbRadius.control),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: _PlayerDrawerTabChip(
                label: labels[i],
                selected: selected == i,
                onTap: () => onChanged(i),
              ),
            ),
        ],
      ),
    ),
  );
}

class _PlayerDrawerTabChip extends StatelessWidget {
  const _PlayerDrawerTabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ClickGestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: selected ? const Color(0x3AFFFFFF) : Colors.transparent,
        borderRadius: BorderRadius.circular(LcbRadius.sm),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: LcbType.body,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? Colors.white : LcbColors.quietLabel,
        ),
      ),
    ),
  );
}

/// 深色浮层里 InkWell 的悬浮/按压底色。不能继承全局 `hoverColor`：浅色主题
/// 下它接近白色，整块泛白会把白色/浅灰文字盖得看不见。
final WidgetStateProperty<Color?> playerPanelInkOverlay =
    WidgetStateProperty.resolveWith((states) {
  if (states.contains(WidgetState.pressed)) return const Color(0x33FFFFFF);
  if (states.contains(WidgetState.focused)) return const Color(0x29FFFFFF);
  if (states.contains(WidgetState.hovered)) return const Color(0x14FFFFFF);
  return null;
});

/// 居中设置面板的标题栏：左标题、右圆形关闭钮（弹幕 / 片头片尾共用）。
class PlayerPanelHeader extends StatelessWidget {
  const PlayerPanelHeader({
    super.key,
    required this.title,
    required this.onClose,
    this.closeKey,
  });

  final String title;
  final VoidCallback onClose;
  final Key? closeKey;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 6, 10, 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
        InkWell(
          key: closeKey,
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

/// 面板里的小组标题（「线路」「画质」「字幕」…）。
class PanelGroupHeader extends StatelessWidget {
  const PanelGroupHeader(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // ignore: prefer_const_constructors
      padding: EdgeInsets.fromLTRB(14, 10, 14, 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: LcbType.labelSmall,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
          color: LcbColors.quietLabel,
        ),
      ),
    );
  }
}

/// 面板里可选的一行：主文字 + 可选的右侧灰字 + 选中打勾。
class PanelRow extends StatefulWidget {
  const PanelRow({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.detail,
    this.subtitle,
  });

  final String label;

  /// 右侧的灰色说明（编码、分辨率、声道…）。
  final String? detail;

  /// 主文字下面的一行小字，用来说明这一档是什么。
  final String? subtitle;

  final bool selected;
  final VoidCallback onTap;

  @override
  State<PanelRow> createState() => _PanelRowState();
}

class _PanelRowState extends State<PanelRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final color = widget.selected ? LcbColors.primary : Colors.white;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: ClickGestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          // 有副标题的这一行要有两行的高度，否则会把它挤成省略号。
          constraints: const BoxConstraints(minHeight: 34),
          padding: EdgeInsets.fromLTRB(
            14,
            widget.subtitle == null ? 0 : 7,
            14,
            widget.subtitle == null ? 0 : 7,
          ),
          color: _hover ? const Color(0x14FFFFFF) : Colors.transparent,
          child: Row(
            children: [
              Expanded(
                child: widget.subtitle == null
                    ? Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: LcbType.bodyLarge,
                          fontWeight: widget.selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: color,
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            widget.label,
                            style: TextStyle(
                              fontSize: LcbType.bodyLarge,
                              fontWeight: widget.selected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: color,
                            ),
                          ),
                          // ignore: prefer_const_constructors
                          SizedBox(height: 2),
                          Text(
                            widget.subtitle!,
                            style: TextStyle(
                              fontSize: LcbType.labelSmall,
                              color: LcbColors.quietLabel,
                            ),
                          ),
                        ],
                      ),
              ),
              if (widget.detail != null) ...[
                // ignore: prefer_const_constructors
                SizedBox(width: 10),
                Text(
                  widget.detail!,
                  style: TextStyle(
                    fontSize: LcbType.labelSmall,
                    color: LcbColors.quietLabel,
                  ),
                ),
              ],
              if (widget.selected) ...[
                const SizedBox(width: 6),
                Icon(Icons.check, size: 15, color: LcbColors.primary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 抽屉里的圆角选项卡片（剧集 / 线路 / 画质 / 声音共用）。
///
/// 高 38、圆角 [LcbRadius.sm]，选中时主题紫底与右侧勾；未选时深灰底，
/// 鼠标悬停略亮。与剧集行同款，避免线路页签显得过素。
class PlayerChoiceCard extends StatefulWidget {
  const PlayerChoiceCard({
    super.key,
    required this.label,
    required this.selected,
    this.detail,
    this.onTap,
  });

  final String label;
  final String? detail;
  final bool selected;
  final VoidCallback? onTap;

  @override
  State<PlayerChoiceCard> createState() => _PlayerChoiceCardState();
}

class _PlayerChoiceCardState extends State<PlayerChoiceCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final bg = widget.selected
        ? const Color(0x33C8B6FF)
        : _hover
        ? const Color(0x2EFFFFFF)
        : const Color(0x14FFFFFF);
    return MouseRegion(
      cursor:
          widget.selected ? SystemMouseCursors.basic : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: ClickGestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 38,
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(LcbRadius.sm),
            border: widget.selected
                ? Border.all(color: const Color(0xFFC8B6FF))
                : null,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: LcbType.body,
                    fontWeight:
                        widget.selected ? FontWeight.w600 : FontWeight.w400,
                    color: Colors.white,
                  ),
                ),
              ),
              if (widget.detail != null) ...[
                const SizedBox(width: 8),
                Text(
                  widget.detail!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: LcbType.labelSmall,
                    color: Color(0xFFB8B8BE),
                  ),
                ),
              ],
              if (widget.selected) ...[
                const SizedBox(width: 6),
                const Icon(Icons.check, size: 15, color: Color(0xFFC8B6FF)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 面板底部的一行说明文字。
class PanelNote extends StatelessWidget {
  const PanelNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      // ignore: prefer_const_constructors
      padding: EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: Text(
        text,
        style: TextStyle(
          fontSize: LcbType.labelSmall,
          height: 1.5,
          color: LcbColors.quietLabel,
        ),
      ),
    );
  }
}
