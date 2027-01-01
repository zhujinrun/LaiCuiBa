import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../services/skip_rule.dart';
import 'glass_surface.dart';
import 'player_panel_chrome.dart' show playerPanelInkOverlay;
import 'remote_focusable.dart';

/// 播放页弹出的「本剧片头片尾」面板。
///
/// 为什么放在播放页而不是只放设置页：片头长短是**一部剧一部剧**的事，而设置页
/// 里没有"当前在看的这部剧"这个上下文。真正能判断"这部动画片头 90 秒、那部国产
/// 剧 15 秒"的时刻，就是正在看的时候。
///
/// 语义分两层，参数只有一个生效值：
///
/// * 全局默认（[global]）——设置页那一组秒数，没单独设过的字段用它；设置页
///   开关关掉时它是空的，只代表"默认不跳"，不拦截本剧覆盖；
/// * 本剧覆盖（[own]）——按字段存：null = 跟随全局，0 = 本剧不跳，N 秒 = 用 N；
/// * 实际生效（[effective]）——上面两者逐字段合并的结果。
///
/// 每行是「− / 秒数输入框 / +」步进器（步长 [stepSeconds] 秒，也可直接键入），
/// 右边的「跟随全局」高亮表示这个字段还没有本剧覆盖。顶部一行写完当前最终生效
/// 值（「当前生效：片头 不跳 · 片尾 5 秒」）；底部「清除本剧设置」的高度始终
/// 预留，出现/消失时面板不会跳。
class SkipPanel extends StatelessWidget {
  const SkipPanel({
    super.key,
    required this.global,
    required this.own,
    required this.effective,
    this.live = false,
    required this.onPicked,
  });

  /// 全局默认：设置页那一组秒数。开关关闭或没设时是 [SkipRule.none]。
  final SkipRule global;

  /// 这部作品自己设的覆盖。空表示全跟随全局。
  ///
  /// 字段名叫 `own` 而不是 `override`：后者是 Dart 的注解关键字，叫这个名字
  /// 会让同一个类里的 `@override` 解析不到。
  final SkipOverride own;

  /// 合并之后真正在执行的值。
  final SkipRule effective;

  /// 直播没有可用的片头片尾，整块只读并说明原因。
  final bool live;

  final ValueChanged<SkipOverride> onPicked;

  /// 步进器每次加减的秒数。
  static const int stepSeconds = 5;

  /// 输入上限，和设置页数字弹框的 900 秒对齐。
  static const int maxSeconds = 900;

  @override
  Widget build(BuildContext context) {
    final editable = !live;
    // 320 够一行「− [秒数] + 秒 … 跟随全局」；窄屏（竖屏手机）按屏宽收窄。
    final fitWidth = MediaQuery.sizeOf(context).width - 24;
    final width = fitWidth < 320 ? fitWidth : 320.0;
    return LcbGlassSurface(
      color: const Color(0xF21C1C1E),
      borderRadius: BorderRadius.circular(LcbRadius.card),
      child: Container(
        key: const Key('skip_panel_root'),
        width: width,
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0x1FFFFFFF)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x66000000),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 12, 14, 6),
              child: Text(
                '本剧片头片尾',
                style: TextStyle(
                  fontSize: LcbType.bodyLarge,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
              child: Text(
                _statusLine(),
                style: TextStyle(
                  fontSize: LcbType.label,
                  height: 1.35,
                  color: live
                      ? const Color(0xFFE0A0A0)
                      : const Color(0xFF9A9AA2),
                ),
              ),
            ),
            _StepRow(
              prefix: 'intro',
              label: '片头',
              ownMs: own.introMs,
              effectiveSeconds: effective.intro.inSeconds,
              enabled: editable,
              onPick: (ms) => onPicked(own.withIntro(ms)),
            ),
            const SizedBox(height: 6),
            _StepRow(
              prefix: 'outro',
              label: '片尾',
              ownMs: own.outroMs,
              effectiveSeconds: effective.outro.inSeconds,
              enabled: editable,
              onPick: (ms) => onPicked(own.withOutro(ms)),
            ),
            // 高度始终预留：设了/清掉本剧覆盖时只切换显隐，面板整体高度不变，
            // 不会因为这一行出现或消失而上下跳动。
            SizedBox(
              key: const Key('skip_clear_row'),
              height: 46,
              child: Visibility(
                visible: own.isNotEmpty,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                // 悬停/按压底色缩成一条带圆角的内缩条，上方与输入框留 8px、下方
                // 与卡片底留 10px，既不贴住上一行，也不顶着卡片收尾。
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
                  child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(LcbRadius.sm),
                      onTap: editable ? () => onPicked(SkipOverride.none) : null,
                      overlayColor: playerPanelInkOverlay,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.settings_backup_restore,
                                size: 14,
                                color: editable
                                    ? const Color(0xFF9A9AA2)
                                    : const Color(0xFF6A6A70),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '清除本剧设置',
                                style: TextStyle(
                                  fontSize: LcbType.caption,
                                  color: editable
                                      ? const Color(0xFF9A9AA2)
                                      : const Color(0xFF6A6A70),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 顶部只留一行：`当前生效：片头 不跳 · 片尾 5 秒`。
  String _statusLine() {
    if (live) return '直播不支持跳过片头片尾';
    return '当前生效：片头 ${_amount(effective.intro)} · '
        '片尾 ${_amount(effective.outro)}';
  }

  String _amount(Duration value) =>
      value <= Duration.zero ? '不跳' : '${value.inSeconds} 秒';
}

/// 一个字段：`− [ 秒数 ] + 秒 … 跟随全局`。既能步进也能直接键入。
class _StepRow extends StatefulWidget {
  const _StepRow({
    required this.prefix,
    required this.label,
    required this.ownMs,
    required this.effectiveSeconds,
    required this.enabled,
    required this.onPick,
  });

  /// 用作控件 key 前缀（`skip_intro_*` / `skip_outro_*`），测试靠它定位。
  final String prefix;
  final String label;

  /// 本剧覆盖的毫秒数；null = 跟随全局。
  final int? ownMs;

  /// 合并后实际生效的秒数（ownMs 为 null 时显示的就是它，即全局默认）。
  final int effectiveSeconds;

  final bool enabled;

  /// null 表示恢复跟随全局；毫秒数表示本剧设成这么多。
  final ValueChanged<int?> onPick;

  @override
  State<_StepRow> createState() => _StepRowState();
}

class _StepRowState extends State<_StepRow> {
  late final TextEditingController _controller;
  final FocusNode _focus = FocusNode();

  /// 输入框是否聚焦 / 鼠标悬停：用来画我们自己的边框和底色。
  ///
  /// 不用 `InputDecoration(filled: true)`：全局 `ThemeData.hoverColor` 在浅色
  /// 主题下接近纯白，InputDecorator 会把 hoverColor 混进填充色，鼠标一移上去
  /// 深色浮层里的输入框就整块变白、白字看不见。改由外层 Container 定高 28 与
  /// ± 按钮同高，TextField 自己透明无边框。
  bool _focused = false;
  bool _hovered = false;

  /// 本剧覆盖的整秒数；null 表示跟随全局。
  int? get _ownSeconds =>
      widget.ownMs == null ? null : (widget.ownMs! / 1000).round();

  /// 输入框里该显示的秒数：本剧设过就显示本剧值，否则显示当前生效（全局）值。
  int get _shownSeconds => _ownSeconds ?? widget.effectiveSeconds;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '$_shownSeconds');
    _focus.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(_StepRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focus.hasFocus) _syncText();
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChanged);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (!mounted) return;
    setState(() => _focused = _focus.hasFocus);
    if (!_focus.hasFocus) _commit();
  }

  /// 把输入框文字拉回当前该显示的值。
  void _syncText() {
    final text = '$_shownSeconds';
    if (_controller.text == text) return;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _step(int delta) {
    if (!widget.enabled) return;
    final base = _shownSeconds;
    final next = (base + delta).clamp(0, SkipPanel.maxSeconds).toInt();
    if (next == base) {
      _syncText();
      return;
    }
    widget.onPick(next * 1000);
    // 上层可能因越界拒收；下一帧按真实状态把输入框校准回来。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncText();
    });
  }

  /// 提交输入框里的秒数。空/非数字恢复原值；没变化不写覆盖。
  void _commit() {
    if (!mounted) return;
    if (!widget.enabled) {
      _syncText();
      return;
    }
    final raw = _controller.text.trim();
    final parsed = int.tryParse(raw);
    if (parsed == null) {
      _syncText();
      return;
    }
    final seconds = parsed.clamp(0, SkipPanel.maxSeconds).toInt();
    final currentOwn = _ownSeconds;
    final unchanged = currentOwn == null
        ? seconds == widget.effectiveSeconds
        : seconds == currentOwn;
    if (unchanged) {
      _syncText();
      return;
    }
    widget.onPick(seconds * 1000);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncText();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ownSeconds = _ownSeconds;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              widget.label,
              style: const TextStyle(
                fontSize: LcbType.caption,
                color: Color(0xFFB8B8BE),
              ),
            ),
          ),
          const SizedBox(width: 4),
          _StepButton(
            key: Key('skip_${widget.prefix}_minus'),
            icon: Icons.remove,
            tooltip: '减 ${SkipPanel.stepSeconds} 秒',
            onTap: widget.enabled
                ? () => _step(-SkipPanel.stepSeconds)
                : null,
          ),
          const SizedBox(width: 4),
          MouseRegion(
            onEnter: (_) {
              if (widget.enabled && !_hovered) setState(() => _hovered = true);
            },
            onExit: (_) {
              if (_hovered) setState(() => _hovered = false);
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.enabled ? () => _focus.requestFocus() : null,
              child: Container(
                key: Key('skip_${widget.prefix}_field_box'),
                width: 58,
                height: 28,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: widget.enabled && _hovered
                      ? const Color(0x1FFFFFFF)
                      : const Color(0x14FFFFFF),
                  borderRadius: BorderRadius.circular(LcbRadius.field),
                  border: Border.all(
                    color: _focused ? LcbColors.primary : Colors.transparent,
                  ),
                ),
                child: TextField(
                  key: Key('skip_${widget.prefix}_field'),
                  controller: _controller,
                  focusNode: _focus,
                  enabled: widget.enabled,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  textAlign: TextAlign.center,
                  inputFormatters: [
                    LengthLimitingTextInputFormatter(3),
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  style: TextStyle(
                    fontSize: LcbType.body,
                    height: 1.2,
                    color: widget.enabled
                        ? Colors.white
                        : const Color(0xFF6A6A70),
                  ),
                  cursorColor: LcbColors.primary,
                  decoration: const InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                  onSubmitted: (_) => _commit(),
                ),
              ),
            ),
          ),
          const SizedBox(width: 2),
          const Text(
            '秒',
            style: TextStyle(
              fontSize: LcbType.label,
              color: Color(0xFF9A9AA2),
            ),
          ),
          const SizedBox(width: 4),
          _StepButton(
            key: Key('skip_${widget.prefix}_plus'),
            icon: Icons.add,
            tooltip: '加 ${SkipPanel.stepSeconds} 秒',
            onTap: widget.enabled
                ? () => _step(SkipPanel.stepSeconds)
                : null,
          ),
          const Spacer(),
          _Chip(
            key: Key('skip_${widget.prefix}_follow'),
            label: '跟随全局',
            selected: ownSeconds == null,
            onTap: widget.enabled && ownSeconds != null
                ? () => widget.onPick(null)
                : null,
          ),
        ],
      ),
    );
  }
}

/// 步进器的减/加按钮。
class _StepButton extends StatelessWidget {
  const _StepButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dim = onTap == null;
    return MouseRegion(
      cursor: dim ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: Tooltip(
        message: tooltip,
        waitDuration: const Duration(milliseconds: 500),
        child: ClickGestureDetector(
          onTap: onTap,
          child: Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0x14FFFFFF),
              borderRadius: BorderRadius.circular(LcbRadius.field),
            ),
            child: Icon(
              icon,
              size: 16,
              color: dim ? const Color(0xFF6A6A70) : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

/// 小圆角标签按钮（「跟随全局」）。
class _Chip extends StatelessWidget {
  const _Chip({
    super.key,
    required this.label,
    required this.selected,
    this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dim = onTap == null;
    return MouseRegion(
      cursor: dim ? SystemMouseCursors.basic : SystemMouseCursors.click,
      child: ClickGestureDetector(
        onTap: onTap,
        child: Container(
          height: 26,
          constraints: const BoxConstraints(minWidth: 28),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: selected
                ? LcbColors.primary.withValues(alpha: 0.2)
                : const Color(0x14FFFFFF),
            borderRadius: BorderRadius.circular(LcbRadius.field),
            border: Border.all(
              color: selected ? LcbColors.primary : Colors.transparent,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: LcbType.label,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              color: selected
                  ? LcbColors.primary
                  : (dim ? const Color(0xFF6A6A70) : Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}
