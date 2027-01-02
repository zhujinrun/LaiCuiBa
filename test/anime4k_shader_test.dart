import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/services/player/anime4k_shader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ensureFile extracts the bundled shader into the override directory',
      () async {
    // 落在工程内 .dart_tool 的临时子目录，用完删掉，不碰用户目录。
    final dir = Directory(
      '${Directory.current.path}${Platform.pathSeparator}.dart_tool'
      '${Platform.pathSeparator}anime4k_test_$pid',
    );
    addTearDown(() {
      Anime4kShaderStore.directoryOverride = null;
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    Anime4kShaderStore.directoryOverride = dir;

    final path = await Anime4kShaderStore.ensureFile();
    expect(path, isNotNull);
    final file = File(path!);
    expect(file.existsSync(), isTrue);
    expect(file.lengthSync(), greaterThan(1000));
    expect(file.path, endsWith(Anime4kShaderStore.fileName));

    // 第二次直接复用，路径不变。
    expect(await Anime4kShaderStore.ensureFile(), path);
  });
}
