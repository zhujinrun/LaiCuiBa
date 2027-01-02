import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../services/danmaku/danmaku_api.dart';
import '../../services/danmaku/danmaku_layout.dart';

/// 粗细档位（0 细 / 1 中等 / 2 粗）到字重。
FontWeight danmakuFontWeightFor(int level) => level <= 0
    ? FontWeight.w400
    : level >= 2
        ? FontWeight.w700
        : FontWeight.w500;

/// 炫彩弹幕选中白色弹幕的比例（原版只有一个开关，比例固定在服务端配置的
/// 默认值；面板说明为「把一部分白色弹幕换成彩色和渐变描边」）。
const double danmakuColorfulRatio = 0.3;

/// 炫彩用的配色：[填充色, 描边渐变起色, 描边渐变止色]。
const List<List<Color>> danmakuColorfulPalette = [
  [Color(0xFFFFD54F), Color(0xFFFFF176), Color(0xFFFF8A65)],
  [Color(0xFFFF80AB), Color(0xFFFFB3C1), Color(0xFFCE93D8)],
  [Color(0xFF80DEEA), Color(0xFFB2EBF2), Color(0xFF64B5F6)],
  [Color(0xFFA5D6A7), Color(0xFFC8E6C9), Color(0xFF4DB6AC)],
  [Color(0xFFFFAB91), Color(0xFFFFCCBC), Color(0xFFFF7043)],
  [Color(0xFFB39DDB), Color(0xFFD1C4E9), Color(0xFF9FA8DA)],
];

int _fnv1a(String text, int seed) {
  var hash = 2166136261 ^ seed;
  for (final code in text.codeUnits) {
    hash ^= code;
    hash = (hash * 16777619) & 0xFFFFFFFF;
  }
  return hash & 0xFFFFFFFF;
}

/// 这一条是不是该被炫彩成彩色渐变描边：只换纯白弹幕，按固定比例稳定地挑。
/// 同一条弹幕不管画多少帧、重开多少次，结果都一样。
bool danmakuIsColorful(
  DanmakuComment comment, {
  double ratio = danmakuColorfulRatio,
}) {
  if (comment.color != 0xFFFFFF) return false;
  final clamped = ratio.clamp(0.0, 1.0);
  if (clamped <= 0) return false;
  final hash = _fnv1a(comment.text, comment.timeMs);
  return (hash % 1000) < (clamped * 1000).round();
}

/// 炫彩后的填充色与描边渐变色；不该炫彩（非白色或被比例筛掉）返回 null。
({Color fill, List<Color> stroke})? danmakuColorfulFor(DanmakuComment comment) {
  if (!danmakuIsColorful(comment)) return null;
  final palette = danmakuColorfulPalette[
      _fnv1a(comment.text, comment.timeMs) ~/ 1000 % danmakuColorfulPalette.length];
  return (fill: palette[0], stroke: [palette[1], palette[2]]);
}

/// 视频画面在整屏里的矩形。关掉「覆盖整个屏幕（含黑边）」时弹幕只画在
/// 这块画面里；黑边由 BoxFit 算出，和播放器里 Video 的 fit 用同一个值。
Rect danmakuStageRect({
  required Size screen,
  required Size? video,
  required BoxFit fit,
}) {
  if (screen.isEmpty) return Rect.zero;
  final full = Offset.zero & screen;
  if (video == null || video.isEmpty) return full;
  final fitted = applyBoxFit(fit, video, screen);
  final w = fitted.destination.width;
  final h = fitted.destination.height;
  if (!w.isFinite || !h.isFinite || w <= 0 || h <= 0) return full;
  final rect = Rect.fromLTWH(
    (screen.width - w) / 2,
    (screen.height - h) / 2,
    w,
    h,
  );
  final clipped = rect.intersect(full);
  return clipped.isEmpty ? full : clipped;
}

/// 叠在视频上的弹幕层。
///
/// 播放页只把「当前进度」和「在不在播」丢进来，层内部用 [Ticker] 把两次进度
/// 事件之间的时间补齐——否则弹幕会随着进度流（约每 200ms 一次）一卡一卡地跳。
///
/// 排版（哪条在哪条轨道）和整屏弹幕的文字排版都缓存在 State 里，跨帧复用：
/// 每帧重建的 [CustomPainter] 不能自己持有缓存，否则每帧都会把整张弹幕表重排
/// 一遍、把屏上每条弹幕重新 layout 两次，几千条弹幕时直接卡成幻灯片。
/// `IgnorePointer` 保证点击仍然落到播放页的手势层。
class DanmakuLayer extends StatefulWidget {
  const DanmakuLayer({
    super.key,
    required this.comments,
    required this.position,
    this.playing = true,
    this.blockTop = false,
    this.blockBottom = false,
    this.fontSize = 22,
    this.opacity = 0.92,
    this.fontWeight = FontWeight.w500,
    this.strokeWidth = 2.4,
    this.displayArea = 1.0,
    this.scrollDurationMs,
    this.topInset = 12,
    this.colorful = false,
  });

  final List<DanmakuComment> comments;

  /// 播放器最近一次报上来的位置。层内部从这里开始插值。
  final Duration position;
  final bool playing;
  final bool blockTop;
  final bool blockBottom;
  final double fontSize;
  final double opacity;

  /// 字重（默认中等 w500，对应原版「粗细 中等」）。
  final FontWeight fontWeight;

  /// 描边像素宽度（默认 2.4，对应原版「描边 1.2」的 2 倍像素）。
  final double strokeWidth;

  /// 弹幕纵向占用画面的比例（原版「显示区域 50%」）。
  final double displayArea;

  /// 一条滚动弹幕穿过屏幕的时长；空则用速度常数（老行为）。
  final int? scrollDurationMs;

  /// 弹幕区上沿留出的空白（含状态栏与顶栏），避免压住返回按钮和标题拖动区。
  final double topInset;

  /// 炫彩弹幕：把一部分白色弹幕换成彩色填充 + 渐变描边。
  final bool colorful;

  @override
  State<DanmakuLayer> createState() => _DanmakuLayerState();
}

class _DanmakuLayerState extends State<DanmakuLayer>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;

  /// 从 [_baseMs] 起走过的真实时间。用 Stopwatch 而不是 Ticker 的 elapsed，
  /// 是因为 Ticker 每次 `start()` 都会把 elapsed 归零，频繁重启会抖。
  final Stopwatch _since = Stopwatch();

  /// 当前该画到哪一毫秒。画布只监听这个值，播放页的重建不会带着整页重绘。
  final ValueNotifier<int> _now = ValueNotifier<int>(0);

  /// 跨帧保留排版与文字缓存；每帧新建的 painter 共用这一份。
  final _DanmakuPaintCache _cache = _DanmakuPaintCache();

  int _baseMs = 0;

  @override
  void initState() {
    super.initState();
    _baseMs = widget.position.inMilliseconds;
    _ticker = createTicker(_onTick);
    _syncPlayback();
  }

  @override
  void didUpdateWidget(covariant DanmakuLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.position != widget.position) {
      // 每次拿到真实进度就以它为准：慢了就追上，拖进度条就直接跳过去。
      _baseMs = widget.position.inMilliseconds;
      _since
        ..reset()
        ..start();
      _now.value = _baseMs;
    }
    if (oldWidget.playing != widget.playing ||
        oldWidget.comments.length != widget.comments.length) {
      _syncPlayback();
    }
  }

  void _syncPlayback() {
    final shouldRun = widget.playing && widget.comments.isNotEmpty;
    if (shouldRun && !_ticker.isTicking) {
      _since
        ..reset()
        ..start();
      _ticker.start();
    } else if (!shouldRun && _ticker.isTicking) {
      _ticker.stop();
      _since.stop();
    }
    if (!shouldRun) _now.value = _baseMs;
  }

  void _onTick(Duration _) {
    _now.value = _baseMs + _since.elapsedMilliseconds;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _now.dispose();
    _cache.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.comments.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      // RepaintBoundary 把弹幕每帧的重绘和视频/控制条隔开，只重绘这一层。
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _now,
          child: const SizedBox.expand(),
          builder: (context, child) => CustomPaint(
            painter: _DanmakuPainter(
              cache: _cache,
              comments: widget.comments,
              positionMs: _now.value,
              blockTop: widget.blockTop,
              blockBottom: widget.blockBottom,
              fontSize: widget.fontSize,
              opacity: widget.opacity,
              fontWeight: widget.fontWeight,
              strokeWidth: widget.strokeWidth,
              displayArea: widget.displayArea,
              scrollDurationMs: widget.scrollDurationMs,
              topInset: widget.topInset,
              colorful: widget.colorful,
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// 弹幕绘制缓存，活在 [DanmakuLayer] 的 State 里。
///
/// 布局只随「尺寸 / 弹幕表 / 屏蔽开关 / 区域 / 滚动时长 / 顶距 / 字号」失效；
/// 文字排版只缓存当前在屏的弹幕，离屏即释放，内存不随全片弹幕数增长。
class _DanmakuPaintCache {
  DanmakuLayout? _layout;
  Size _layoutSize = Size.zero;
  int _layoutCount = -1;
  bool _layoutTop = false;
  bool _layoutBottom = false;
  double _layoutArea = 1.0;
  int? _layoutScrollMs;
  double _layoutTopInset = 12;

  double _fontSize = 0;
  FontWeight _fontWeight = FontWeight.w400;
  double _strokeWidth = 0;
  double _opacity = 0;
  bool _colorful = false;

  final Map<DanmakuPlacement, _DanmakuText> _texts = {};

  DanmakuLayout ensureLayout({
    required Size size,
    required List<DanmakuComment> comments,
    required bool blockTop,
    required bool blockBottom,
    required double displayArea,
    required int? scrollDurationMs,
    required double topInset,
    required double fontSize,
    required double Function(DanmakuComment) measure,
  }) {
    final cached = _layout;
    if (cached != null &&
        _layoutSize == size &&
        _layoutCount == comments.length &&
        _layoutTop == blockTop &&
        _layoutBottom == blockBottom &&
        _layoutArea == displayArea &&
        _layoutScrollMs == scrollDurationMs &&
        _layoutTopInset == topInset) {
      return cached;
    }
    final layout = DanmakuLayout.assign(
      comments,
      width: size.width,
      height: size.height,
      laneHeight: fontSize + 10,
      measure: measure,
      blockTop: blockTop,
      blockBottom: blockBottom,
      areaFraction: displayArea,
      scrollDurationMs: scrollDurationMs,
      topInset: topInset,
    );
    _layout = layout;
    _layoutSize = size;
    _layoutCount = comments.length;
    _layoutTop = blockTop;
    _layoutBottom = blockBottom;
    _layoutArea = displayArea;
    _layoutScrollMs = scrollDurationMs;
    _layoutTopInset = topInset;
    _clearTexts();
    return layout;
  }

  _DanmakuText textFor(
    DanmakuPlacement placement, {
    required double fontSize,
    required FontWeight fontWeight,
    required double strokeWidth,
    required double opacity,
    required bool colorful,
  }) {
    if (_fontSize != fontSize ||
        _fontWeight != fontWeight ||
        _strokeWidth != strokeWidth ||
        _opacity != opacity ||
        _colorful != colorful) {
      _clearTexts();
      _fontSize = fontSize;
      _fontWeight = fontWeight;
      _strokeWidth = strokeWidth;
      _opacity = opacity;
      _colorful = colorful;
    }
    final cached = _texts[placement];
    if (cached != null) return cached;

    final style = TextStyle(
      fontSize: fontSize,
      height: 1.1,
      fontWeight: fontWeight,
    );
    final alpha = opacity.clamp(0.0, 1.0);
    final special = colorful ? danmakuColorfulFor(placement.comment) : null;
    final color = special != null
        ? special.fill.withValues(alpha: alpha)
        : Color(0xFF000000 | placement.comment.color)
            .withValues(alpha: alpha);
    final fill = TextPainter(
      text: TextSpan(text: placement.comment.text, style: style.copyWith(color: color)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    if (special != null) {
      strokePaint.shader = LinearGradient(
        colors: [for (final c in special.stroke) c.withValues(alpha: alpha)],
      ).createShader(Rect.fromLTWH(0, 0, fill.width, fill.height));
    } else {
      strokePaint.color = const Color(0xCC000000);
    }
    final stroke = TextPainter(
      text: TextSpan(
        text: placement.comment.text,
        style: style.copyWith(foreground: strokePaint),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final text = _DanmakuText(stroke, fill);
    _texts[placement] = text;
    return text;
  }

  /// 只保留这一帧还在屏上的弹幕文字，离屏的释放掉。
  void retainOnly(List<DanmakuPlacement> active) {
    if (_texts.isEmpty) return;
    final keep = Set<DanmakuPlacement>.identity()..addAll(active);
    _texts.removeWhere((key, value) {
      if (keep.contains(key)) return false;
      value.dispose();
      return true;
    });
  }

  void _clearTexts() {
    for (final text in _texts.values) {
      text.dispose();
    }
    _texts.clear();
  }

  void dispose() => _clearTexts();
}

class _DanmakuText {
  _DanmakuText(this.stroke, this.fill);

  final TextPainter stroke;
  final TextPainter fill;

  void dispose() {
    stroke.dispose();
    fill.dispose();
  }
}

class _DanmakuPainter extends CustomPainter {
  _DanmakuPainter({
    required this.cache,
    required this.comments,
    required this.positionMs,
    required this.blockTop,
    required this.blockBottom,
    required this.fontSize,
    required this.opacity,
    required this.fontWeight,
    required this.strokeWidth,
    required this.displayArea,
    required this.scrollDurationMs,
    required this.topInset,
    required this.colorful,
  });

  final _DanmakuPaintCache cache;
  final List<DanmakuComment> comments;
  final int positionMs;
  final bool blockTop;
  final bool blockBottom;
  final double fontSize;
  final double opacity;
  final FontWeight fontWeight;
  final double strokeWidth;
  final double displayArea;
  final int? scrollDurationMs;
  final double topInset;
  final bool colorful;

  /// 用真实排版宽度，而不是「字数 × 字号」估——中英混排时估算能差 40%。
  double _measure(DanmakuComment c) {
    final painter = TextPainter(
      text: TextSpan(
        text: c.text,
        style: TextStyle(fontSize: fontSize, height: 1.1),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final w = painter.width;
    painter.dispose();
    return w;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final layout = cache.ensureLayout(
      size: size,
      comments: comments,
      blockTop: blockTop,
      blockBottom: blockBottom,
      displayArea: displayArea,
      scrollDurationMs: scrollDurationMs,
      topInset: topInset,
      fontSize: fontSize,
      measure: _measure,
    );
    if (layout.isEmpty) {
      cache.retainOnly(const []);
      return;
    }
    final active = layout.activeAt(positionMs);
    if (active.isEmpty) {
      cache.retainOnly(const []);
      return;
    }
    cache.retainOnly(active);

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    for (final p in active) {
      final text = cache.textFor(
        p,
        fontSize: fontSize,
        fontWeight: fontWeight,
        strokeWidth: strokeWidth,
        opacity: opacity,
        colorful: colorful,
      );
      final x = layout.xOf(p, positionMs);
      final y = layout.yOf(p) - text.fill.height / 2 + layout.laneHeight / 2;
      text.stroke.paint(canvas, Offset(x, y));
      text.fill.paint(canvas, Offset(x, y));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DanmakuPainter old) =>
      old.positionMs != positionMs ||
      old.comments != comments ||
      old.blockTop != blockTop ||
      old.blockBottom != blockBottom ||
      old.fontSize != fontSize ||
      old.opacity != opacity ||
      old.fontWeight != fontWeight ||
      old.strokeWidth != strokeWidth ||
      old.displayArea != displayArea ||
      old.scrollDurationMs != scrollDurationMs ||
      old.topInset != topInset ||
      old.colorful != colorful;
}
