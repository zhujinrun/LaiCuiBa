import 'package:flutter/rendering.dart' show BoxFit;

/// 播放页「画面比例」档位，对齐原版 BieCuiLe 1.1.9 的九档。
///
/// 短码存进 [AppSettings]（`aspectFit`），BoxFit 是渲染值，标签与说明是面板
/// 文案。原版九档原文（app.so UTF-16LE）：
///   自适应 = 保持视频原始比例，完整显示画面
///   裁剪铺满 = 保持原始比例铺满屏幕，边缘可能被裁掉
///   拉伸全屏 = 拉伸到屏幕边缘，不保留原始比例
///   高度拉伸 = 高度铺满，宽度等比放大，超出部分裁掉
///   宽度拉伸 = 宽度铺满，高度等比放大，超出部分裁掉
///   16:9 / 4:3 / 1:1 / 9:16 = 强制使用 X 画面比例（[ratio] 非空）
enum AspectMode {
  fit('fit', '自适应', '保持视频原始比例，完整显示画面', BoxFit.contain, null),
  fill('fill', '裁剪铺满', '保持原始比例铺满屏幕，边缘可能被裁掉', BoxFit.cover, null),
  stretch('stretch', '拉伸全屏', '拉伸到屏幕边缘，不保留原始比例', BoxFit.fill, null),
  fitHeight(
    'fitHeight',
    '高度拉伸',
    '高度铺满，宽度等比放大，超出部分裁掉',
    BoxFit.fitHeight,
    null,
  ),
  fitWidth(
    'fitWidth',
    '宽度拉伸',
    '宽度铺满，高度等比放大，超出部分裁掉',
    BoxFit.fitWidth,
    null,
  ),
  ratio16x9('ratio16x9', '16:9', '强制使用 16:9 画面比例', BoxFit.contain, 16 / 9),
  ratio4x3('ratio4x3', '4:3', '强制使用 4:3 画面比例', BoxFit.contain, 4 / 3),
  ratio1x1('ratio1x1', '1:1', '强制使用 1:1 画面比例', BoxFit.contain, 1),
  ratio9x16('ratio9x16', '9:16', '强制使用 9:16 画面比例', BoxFit.contain, 9 / 16);

  const AspectMode(
    this.slug,
    this.label,
    this.description,
    this.boxFit,
    this.ratio,
  );

  /// 存进设置的短码。
  final String slug;

  final String label;
  final String description;
  final BoxFit boxFit;

  /// 固定比例档位的画面宽高比；非固定比例档为 null。
  final double? ratio;

  /// 从短码还原。认不出退回自适应，写坏一个偏好不该拖垮播放页。
  /// 旧版存过的 `crop` 与 `fill` 同为 BoxFit.cover，按 `fill` 兼容。
  static AspectMode parse(String? slug) {
    final value = slug?.trim() ?? '';
    if (value == 'crop') return AspectMode.fill;
    for (final m in AspectMode.values) {
      if (m.slug == value) return m;
    }
    return AspectMode.fit;
  }
}

/// 一组画面调节预设：名字 + 亮/对/饱/色相/伽马五个量。
///
/// 内置三档对齐原版 BieCuiLe 1.1.9（臻彩 / 自然 / 动漫），只动亮度 / 对比度 /
/// 饱和度，色相与伽马保持原始；「＋ 存为预设」存的是用户当前的一组值，名字
/// 和五量一起记在设置里，长按可删。
class PicturePreset {
  const PicturePreset({
    required this.name,
    required this.adjust,
    this.builtin = false,
  });

  final String name;
  final PictureAdjust adjust;

  /// 内置三档不能删；自定义预设长按可删。
  final bool builtin;

  /// 原版内置三档。
  static const builtIns = <PicturePreset>[
    PicturePreset(
      name: '臻彩',
      adjust: PictureAdjust(brightness: 1, contrast: 12, saturation: 26),
      builtin: true,
    ),
    PicturePreset(
      name: '自然',
      adjust: PictureAdjust(contrast: 2, saturation: 2),
      builtin: true,
    ),
    PicturePreset(
      name: '动漫',
      adjust: PictureAdjust(brightness: 2, contrast: 10, saturation: 24),
      builtin: true,
    ),
  ];

  /// 预设名称清洗：空名退回「未命名」（原版保存时也是这个默认名）。
  static String cleanName(String? raw) {
    final name = (raw ?? '').trim();
    return name.isEmpty ? '未命名' : name;
  }

  Map<String, dynamic> toJson() => {'name': name, ...adjust.toJson()};

  /// 读设置里存的预设列表；缺名字的条目按「未命名」处理，数值仍走 clamp。
  static List<PicturePreset> listFromJson(List<Map<String, dynamic>> raw) => [
    for (final item in raw)
      PicturePreset(
        name: cleanName(item['name'] is String ? item['name'] as String : null),
        adjust: PictureAdjust.fromJson(item),
      ),
  ];

  @override
  bool operator ==(Object other) =>
      other is PicturePreset && other.name == name && other.adjust == adjust;

  @override
  int get hashCode => Object.hash(name, adjust);
}

/// 播放页「画面调节」的五个量：亮度 / 对比度 / 饱和度 / 色相 / 伽马。
///
/// 值域全部是**百分比**，0 = 原始画面（原版文案「0% 是原始画面；这里的亮度
/// 和屏幕亮度分开」）。每个量对应一个 mpv 属性，播放页用 `set <prop> <value>`
/// 下发。
///
/// mpv 属性原生值域：brightness / contrast / saturation / gamma 都是
/// -100..100（0 为原始），hue 也是 -100..100。所以这里直接存 -100..100 的
/// 整数百分比，不额外换算。
class PictureAdjust {
  const PictureAdjust({
    this.brightness = 0,
    this.contrast = 0,
    this.saturation = 0,
    this.hue = 0,
    this.gamma = 0,
  });

  static const none = PictureAdjust();

  final int brightness;
  final int contrast;
  final int saturation;
  final int hue;
  final int gamma;

  /// 全部回到原始画面。
  bool get isNeutral =>
      brightness == 0 &&
      contrast == 0 &&
      saturation == 0 &&
      hue == 0 &&
      gamma == 0;

  PictureAdjust copyWith({
    int? brightness,
    int? contrast,
    int? saturation,
    int? hue,
    int? gamma,
  }) => PictureAdjust(
    brightness: brightness ?? this.brightness,
    contrast: contrast ?? this.contrast,
    saturation: saturation ?? this.saturation,
    hue: hue ?? this.hue,
    gamma: gamma ?? this.gamma,
  );

  /// 每个滑块要下发的一组 mpv 属性：`(属性名, -100..100 的值)`。
  List<(String, int)> get mpvProperties => [
    ('brightness', brightness),
    ('contrast', contrast),
    ('saturation', saturation),
    ('hue', hue),
    ('gamma', gamma),
  ];

  Map<String, int> toJson() => {
    'brightness': brightness,
    'contrast': contrast,
    'saturation': saturation,
    'hue': hue,
    'gamma': gamma,
  };

  factory PictureAdjust.fromJson(Map<String, dynamic>? json) {
    if (json == null) return PictureAdjust.none;
    int at(String k) {
      final v = json[k];
      if (v is int) return v.clamp(-100, 100);
      if (v is num) return v.toInt().clamp(-100, 100);
      return 0;
    }

    return PictureAdjust(
      brightness: at('brightness'),
      contrast: at('contrast'),
      saturation: at('saturation'),
      hue: at('hue'),
      gamma: at('gamma'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PictureAdjust &&
      other.brightness == brightness &&
      other.contrast == contrast &&
      other.saturation == saturation &&
      other.hue == hue &&
      other.gamma == gamma;

  @override
  int get hashCode =>
      Object.hash(brightness, contrast, saturation, hue, gamma);
}
