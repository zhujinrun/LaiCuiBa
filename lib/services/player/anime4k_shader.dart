import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;

import '../../core/assets.dart';
import '../local_script_store.dart' show appDataDirectory;

/// 把内置的 Anime4K 着色器落成磁盘文件，供 mpv 的 `glsl-shaders` 使用。
///
/// 着色器随包放在 `assets/shaders/` 里，但 mpv 只认文件系统路径；第一次开启
/// 「Anime4K 增强」时把它写到 `<appData>/shaders/`，之后直接复用。写不进去
/// （目录没权限等）返回 null，由播放页如实提示并未启用，不假装已经开上。
class Anime4kShaderStore {
  Anime4kShaderStore._();

  static const fileName = 'Anime4K_Upscale_CNN_x2_S.glsl';

  /// 测试用：覆盖落盘目录，避免写进真实应用数据目录。
  static Directory? directoryOverride;

  static File _file() {
    final dir = directoryOverride ??
        Directory('${appDataDirectory().path}${Platform.pathSeparator}shaders');
    return File('${dir.path}${Platform.pathSeparator}$fileName');
  }

  /// 确保着色器已落盘，返回绝对路径；失败返回 null。
  static Future<String?> ensureFile() async {
    try {
      final bytes = (await rootBundle.load(LcbAssets.anime4k)).buffer.asUint8List();
      final file = _file();
      if (!await file.exists() || await file.length() != bytes.length) {
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes, flush: true);
      }
      return file.path;
    } catch (_) {
      return null;
    }
  }
}
