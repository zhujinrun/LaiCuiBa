import 'package:flutter/services.dart' show DeviceOrientation;

/// 播放页「屏幕方向」档位，对齐原版 BieCuiLe 1.1.9。
///
/// 短码存进 [AppSettings]（`playerOrientation`，默认 `auto`，与原版一致）：
/// - 自动：按视频画面方向决定横/竖屏（宽度 ≥ 高度 → 横屏）；
/// - 横屏 / 竖屏：立即切换并锁定；
/// - 跟随手机：放开方向锁，屏幕跟着手机转（系统开了方向锁定时不转）。
enum PlayerOrientationMode {
  auto('auto', '自动'),
  landscape('landscape', '横屏'),
  portrait('portrait', '竖屏'),
  followPhone('followPhone', '跟随手机');

  const PlayerOrientationMode(this.slug, this.label);

  final String slug;
  final String label;

  /// 从短码还原；认不出退回自动。兼容常见别名。
  static PlayerOrientationMode parse(String? slug) {
    final value = slug?.trim() ?? '';
    if (value == 'follow' ||
        value == 'phone' ||
        value == 'follow_phone' ||
        value == 'followSystem') {
      return PlayerOrientationMode.followPhone;
    }
    for (final mode in values) {
      if (mode.slug == value) return mode;
    }
    return PlayerOrientationMode.auto;
  }
}

const _landscapeOrientations = [
  DeviceOrientation.landscapeLeft,
  DeviceOrientation.landscapeRight,
];
const _portraitOrientations = [DeviceOrientation.portraitUp];

/// 某档方向要下发给系统的方向偏好。
///
/// 返回 null 表示这一档暂时无法决定（自动档还不知道视频尺寸），调用方应
/// 保持现状、等拿到视频尺寸后再调一次；返回空列表表示放开方向锁、交给系统
/// 跟随手机旋转（受系统方向锁定约束）。
List<DeviceOrientation>? playerOrientationsFor(
  PlayerOrientationMode mode, {
  int? width,
  int? height,
}) {
  switch (mode) {
    case PlayerOrientationMode.landscape:
      return _landscapeOrientations;
    case PlayerOrientationMode.portrait:
      return _portraitOrientations;
    case PlayerOrientationMode.followPhone:
      return const <DeviceOrientation>[];
    case PlayerOrientationMode.auto:
      if (width == null || height == null || width <= 0 || height <= 0) {
        return null;
      }
      return width >= height
          ? _landscapeOrientations
          : _portraitOrientations;
  }
}

/// 把 [mode] 对应的方向偏好下发给 [apply]；桌面端不做任何旋转锁。
Future<void> applyPlayerOrientationMode({
  required bool desktop,
  required PlayerOrientationMode mode,
  int? width,
  int? height,
  required Future<void> Function(List<DeviceOrientation>) apply,
}) {
  if (desktop) return Future.value();
  final next = playerOrientationsFor(mode, width: width, height: height);
  if (next == null) return Future.value();
  return apply(next);
}

/// 屏幕方向区下方的说明行（对齐原版文案）：
/// - 自动：`检测为横屏视频（3840×1608）；选横屏 / 竖屏会立即切换并锁定`
/// - 横屏 / 竖屏：`切换为横屏` / `切换为竖屏`
/// - 跟随手机：`手机转到哪画面就转到哪（系统开了方向锁定时不转）`
String playerOrientationHint(
  PlayerOrientationMode mode, {
  int? width,
  int? height,
}) {
  switch (mode) {
    case PlayerOrientationMode.landscape:
      return '切换为横屏';
    case PlayerOrientationMode.portrait:
      return '切换为竖屏';
    case PlayerOrientationMode.followPhone:
      return '手机转到哪画面就转到哪（系统开了方向锁定时不转）';
    case PlayerOrientationMode.auto:
      if (width == null || height == null || width <= 0 || height <= 0) {
        return '检测到视频方向后自动切换横竖屏';
      }
      final direction = width >= height ? '横屏' : '竖屏';
      return '检测为$direction视频（$width×$height）；选横屏 / 竖屏会立即切换并锁定';
  }
}
