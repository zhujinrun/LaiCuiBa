import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:lai_cui_ba/models/models.dart';
import 'package:lai_cui_ba/services/danmaku/danmaku_api.dart';
import 'package:lai_cui_ba/services/danmaku/danmaku_plugin.dart';
import 'package:lai_cui_ba/services/danmaku/source_danmaku.dart';
import 'package:lai_cui_ba/services/local_script_store.dart'
    show appDataDirectoryOverride;
import 'package:lai_cui_ba/services/widgets/widget_models.dart';
import 'package:lai_cui_ba/services/widgets/widget_runtime.dart';

/// 假组件运行时：按函数名返回预置结果，并记下收到的调用参数。
class _FakePluginRuntime implements WidgetRuntimeApi {
  _FakePluginRuntime({
    this.metaResult = const WidgetMeta(
      id: 'forward.auto.danmu',
      title: '自动链接弹幕测试版',
      version: '9.9.9',
      modules: [
        WidgetModuleMeta(
          id: 'searchDanmu',
          title: '搜索弹幕',
          functionName: 'searchDanmu',
          type: 'danmu',
        ),
        WidgetModuleMeta(
          id: 'getDetail',
          title: '获取详情',
          functionName: 'getDetailById',
          type: 'danmu',
        ),
        WidgetModuleMeta(
          id: 'getComments',
          title: '获取弹幕',
          functionName: 'getCommentsById',
          type: 'danmu',
        ),
      ],
    ),
    Map<String, Object? Function(Map<String, dynamic> params)>? handlers,
  }) : handlers = handlers ?? const {};

  final WidgetMeta metaResult;
  final Map<String, Object? Function(Map<String, dynamic> params)> handlers;
  final List<String> calls = [];

  @override
  Future<WidgetMeta> meta(String scriptPath) async => metaResult;

  @override
  Future<Object?> invoke(
    String scriptPath,
    String functionName,
    Map<String, dynamic> params,
  ) async {
    calls.add(functionName);
    final handler = handlers[functionName];
    if (handler == null) return null;
    return handler(params);
  }

  @override
  Future<WidgetLoadResult> load(
    String scriptPath,
    String functionName,
    Map<String, dynamic> params,
  ) async =>
      const WidgetLoadResult(items: [], logs: []);

  @override
  Future<WidgetDetail?> detail(String scriptPath, String link) async =>
      null;

  @override
  Future<void> applyProxy(WidgetProxy proxy) async {}

  @override
  String get recentLog => '';

  @override
  Future<void> dispose() async {}
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('插件弹幕源保留脚本路径与版本，且不要求 AppId/AppSecret', () {
    const source = DanmakuSource(
      id: 'plugin-forward.auto.danmu',
      name: '自动链接弹幕v2',
      baseUrl: 'https://example.com/danmu.js',
      pluginPath: r'C:\data\danmaku_plugins\abcdef.js',
      pluginVersion: '1.22.5',
    );
    final restored = DanmakuSource.fromJson(source.toJson())!;
    expect(restored.isPlugin, isTrue);
    expect(restored.pluginPath, source.pluginPath);
    expect(restored.pluginVersion, '1.22.5');
    expect(restored.needsCredentials, isFalse);
    expect(
      askableDanmakuSources([source]).map((s) => s.id),
      contains('plugin-forward.auto.danmu'),
    );
    // 普通源不受影响。
    expect(const DanmakuSource(id: 'x', name: 'X').isPlugin, isFalse);
  });

  test('设置落盘再读回时保留插件源的脚本路径与版本', () {
    const source = DanmakuSource(
      id: 'plugin-forward.auto.danmu',
      name: '自动链接弹幕v2',
      baseUrl: 'https://example.com/danmu.js',
      pluginPath: r'C:\data\danmaku_plugins\abcdef.js',
      pluginVersion: '1.22.5',
    );
    final json =
        jsonDecode(jsonEncode({
              'danmakuSources': [source.toJson()],
            }))
            as Map<String, dynamic>;
    final restored = AppSettings.fromJson(json).danmakuSources.single;
    expect(restored['pluginPath'], source.pluginPath);
    expect(restored['pluginVersion'], '1.22.5');
    expect(restored['name'], '自动链接弹幕v2');
  });

  test('GitHub raw 地址推导 jsDelivr 镜像，其它地址不改写', () {
    expect(
      pluginMirrorUrl(
        'https://raw.githubusercontent.com/huangxd-/ForwardWidgets/refs/heads/main/widgets/danmu_auto.js',
      ),
      'https://cdn.jsdelivr.net/gh/huangxd-/ForwardWidgets@main/widgets/danmu_auto.js',
    );
    expect(
      pluginMirrorUrl('https://raw.githubusercontent.com/a/b/v1/x/y.js'),
      'https://cdn.jsdelivr.net/gh/a/b@v1/x/y.js',
    );
    expect(pluginMirrorUrl('https://example.com/a/b.js'), isNull);
    expect(pluginMirrorUrl(r'C:\plugins\a.js'), isNull);
  });

  test('从文件导入插件：按内容落盘、读出标题与版本', () async {
    final temp = Directory.systemTemp.createTempSync('lcb-danmu-plugin-');
    addTearDown(() {
      appDataDirectoryOverride = null;
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });
    appDataDirectoryOverride = temp;
    final script = File('${temp.path}${Platform.pathSeparator}danmu.source.js')
      ..writeAsStringSync('var WidgetMetadata = { id: "forward.auto.danmu" };');
    final runtime = _FakePluginRuntime();

    final source = await installDanmakuPluginFromFile(runtime, script.path);
    expect(source.id, 'plugin-forward.auto.danmu');
    expect(source.name, '自动链接弹幕测试版');
    expect(source.pluginVersion, '9.9.9');
    expect(source.isPlugin, isTrue);
    expect(source.baseUrl, script.path);
    expect(File(source.pluginPath).existsSync(), isTrue);

    // 同一份文件再导一次：同一路径、不新增副本。
    final again = await installDanmakuPluginFromFile(runtime, script.path);
    expect(again.pluginPath, source.pluginPath);
  });

  test('没有弹幕模块的脚本拒绝登记为弹幕插件', () async {
    final temp = Directory.systemTemp.createTempSync('lcb-danmu-plugin-');
    addTearDown(() {
      appDataDirectoryOverride = null;
      if (temp.existsSync()) temp.deleteSync(recursive: true);
    });
    appDataDirectoryOverride = temp;
    final script = File('${temp.path}${Platform.pathSeparator}plain.js')
      ..writeAsStringSync('var WidgetMetadata = {};');
    final runtime = _FakePluginRuntime(
      metaResult: const WidgetMeta(
        id: 'plain',
        title: '普通组件',
        modules: [
          WidgetModuleMeta(
            id: 'list',
            title: '列表',
            functionName: 'getList',
            type: 'media_list',
          ),
        ],
      ),
    );
    await expectLater(
      installDanmakuPluginFromFile(runtime, script.path),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('不是弹幕插件'),
        ),
      ),
    );
  });

  test('插件搜索 → 取分集 → 取弹幕走完整链路', () async {
    final runtime = _FakePluginRuntime(
      handlers: {
        'searchDanmu': (params) => {
              'animes': [
                {'animeId': 7, 'animeTitle': '测试剧'},
              ],
            },
        'getDetailById': (params) => [
              {'episodeId': 71, 'episodeNumber': '1', 'episodeTitle': '第 1 集'},
              {'episodeId': 72, 'episodeNumber': '2', 'episodeTitle': '第 2 集'},
            ],
        'getCommentsById': (params) => params['commentId'] == 72
            ? {
                'comments': [
                  {'p': '3,1,16777215,abc', 'm': '第二条'},
                  {'p': '1.5,5,16711680,abc', 'm': '第一条'},
                ],
              }
            : {'comments': []},
      },
    );
    const source = DanmakuSource(
      id: 'plugin-test',
      name: '测试插件',
      pluginPath: r'C:\tmp\danmu.js',
      pluginVersion: '1.0.0',
    );
    final client = DanmakuPluginClient(source, runtime);
    final matches = await client.searchEpisodes('测试剧', '第 2 集');
    expect(matches.first.episodeId, 72);
    expect(matches.first.episodeTitle, '第 2 集');

    final comments = await client.comments(72);
    expect(comments.map((c) => c.text), ['第一条', '第二条']);
    expect(comments.first.timeMs, 1500);
    expect(comments.first.mode, DanmakuComment.top);

    final animes = await client.searchAnime('测试剧');
    expect(animes.single.title, '测试剧');
    expect(animes.single.episodes.length, 2);
  });

  test('插件返回分片列表时逐个下载并合并弹幕', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((request) async {
      request.response.headers.contentType = ContentType.json;
      if (request.uri.path == '/part1') {
        request.response.write(jsonEncode({
          'comments': [
            {'p': '2,1,16777215,abc', 'm': '后半段'},
          ],
        }));
      } else {
        request.response.write(jsonEncode({
          'comments': [
            {'p': '0.5,1,16777215,abc', 'm': '前半段'},
          ],
        }));
      }
      await request.response.close();
    });
    final base = 'http://127.0.0.1:${server.port}';
    final runtime = _FakePluginRuntime(
      handlers: {
        'searchDanmu': (params) => {
              'animes': [
                {'animeId': 3, 'animeTitle': '分段剧'},
              ],
            },
        'getDetailById': (params) => [
              {'episodeId': 31, 'episodeNumber': '1', 'episodeTitle': '第 1 集'},
            ],
        'getCommentsById': (params) => {
              'comments': {
                'segmentList': [
                  {'segment_start': 0, 'segment_end': 60, 'url': '$base/part1'},
                  {'segment_start': 60, 'segment_end': 120, 'url': '$base/part2'},
                ],
              },
            },
      },
    );
    const source = DanmakuSource(
      id: 'plugin-seg',
      name: '分段插件',
      pluginPath: r'C:\tmp\danmu.js',
    );
    final client = DanmakuPluginClient(source, runtime);
    final comments = await client.comments(31);
    expect(comments.map((c) => c.text), ['前半段', '后半段']);
    expect(comments.first.timeMs, 500);
    expect(comments.last.timeMs, 2000);
  });

  test('DanmakuService 自动匹配走本机插件', () async {
    final runtime = _FakePluginRuntime(
      handlers: {
        'searchDanmu': (params) => {
              'animes': [
                {'animeId': 9, 'animeTitle': '本机剧'},
              ],
            },
        'getDetailById': (params) => [
              {'episodeId': 91, 'episodeNumber': '1', 'episodeTitle': '第 1 集'},
            ],
        'getCommentsById': (params) => {
              'comments': [
                {'p': '1,1,16777215,abc', 'm': '插件弹幕'},
              ],
            },
      },
    );
    const source = DanmakuSource(
      id: 'plugin-forward.auto.danmu',
      name: '本机插件',
      pluginPath: r'C:\tmp\danmu.js',
      enabled: true,
    );
    final service = DanmakuService(widgets: () => runtime);
    final outcome = await service.load(
      title: '本机剧',
      episode: '第 1 集',
      sources: [source],
    );
    expect(outcome.hasContent, isTrue);
    expect(outcome.episode!.comments.single.text, '插件弹幕');
    expect(outcome.episode!.source.id, source.id);
  });
}
