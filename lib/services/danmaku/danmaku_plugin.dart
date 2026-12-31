import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../local_script_store.dart' show appDataDirectory;
import '../network_settings.dart';
import '../widgets/widget_runtime.dart';
import 'danmaku_api.dart';

/// 本机 JS 弹幕插件：Forward / CapyPlayer 格式的组件脚本（`WidgetMetadata` +
/// `type: "danmu"` 模块），用现有的组件运行环境（node + widget_host.js）执行。
///
/// 插件文件按内容 md5 落在 `<appData>/danmaku_plugins/<md5>.js`。安装时读一次
/// 元数据确认确实带弹幕模块，标题与版本存进 [DanmakuSource]，弹幕源页就能像
/// 原版那样显示「本机插件 · 自动链接弹幕v2 1.22.5」。
Directory danmakuPluginDirectory() => Directory(
      p.join(appDataDirectory().path, 'danmaku_plugins'),
    );

const int _maxPluginBytes = 8 * 1024 * 1024;

/// 插件脚本接口约定的固定模块 id（见 Forward 弹幕模块文档）。
const List<String> pluginSearchModules = ['searchDanmu'];
const List<String> pluginDetailModules = ['getDetail', 'getDetailById'];
const List<String> pluginCommentsModules = ['getComments', 'getCommentsById'];

/// 从插件地址下载并登记为一条弹幕源。
Future<DanmakuSource> installDanmakuPluginFromUrl(
  WidgetRuntimeApi runtime,
  String address,
) async {
  final url = address.trim();
  final uri = Uri.tryParse(url);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
    throw const FormatException('请输入 http(s) 插件地址');
  }
  final bytes = await _fetchPluginBytes(url);
  return _saveAndRegister(runtime, bytes, address: url);
}

/// 从本地 `.js` 文件导入并登记为一条弹幕源。
Future<DanmakuSource> installDanmakuPluginFromFile(
  WidgetRuntimeApi runtime,
  String filePath,
) async {
  final path = filePath.trim();
  if (path.isEmpty) throw const FormatException('没有选择插件文件');
  final file = File(path);
  if (!file.existsSync()) throw const FormatException('插件文件不存在');
  final bytes = await file.readAsBytes();
  if (bytes.isEmpty) throw const FormatException('插件文件是空的');
  if (bytes.length > _maxPluginBytes) throw const FormatException('插件文件过大');
  return _saveAndRegister(runtime, bytes, address: path);
}

/// GitHub raw 地址在部分网络下直连不通，推导一个 jsDelivr 镜像地址；
/// 其它地址（本地文件、自建地址）返回 null，不做改写。
String? pluginMirrorUrl(String address) {
  final uri = Uri.tryParse(address.trim());
  if (uri == null ||
      uri.host.toLowerCase() != 'raw.githubusercontent.com') {
    return null;
  }
  final segments = [
    for (final s in uri.pathSegments)
      if (s.isNotEmpty) s,
  ];
  if (segments.length < 4) return null;
  final owner = segments[0];
  final repo = segments[1];
  String ref;
  int restStart;
  if (segments[2] == 'refs' &&
      segments.length >= 5 &&
      (segments[3] == 'heads' || segments[3] == 'tags')) {
    ref = segments[4];
    restStart = 5;
  } else {
    ref = segments[2];
    restStart = 3;
  }
  final rest = segments.sublist(restStart).join('/');
  if (rest.isEmpty) return null;
  return 'https://cdn.jsdelivr.net/gh/$owner/$repo@$ref/$rest';
}

/// 先按用户给的地址下；只有 GitHub raw 地址失败时才换镜像再试一次。
Future<List<int>> _fetchPluginBytes(String url) async {
  final mirror = pluginMirrorUrl(url);
  final candidates = <String>[
    url,
    if (mirror != null && mirror != url) mirror,
  ];
  FormatException? primaryError;
  FormatException? lastError;
  for (final candidate in candidates) {
    try {
      return await _fetchPluginOnce(candidate);
    } on FormatException catch (error) {
      primaryError ??= error;
      lastError = error;
    }
  }
  if (primaryError != null && lastError != null && lastError != primaryError) {
    throw FormatException('${primaryError.message}（镜像也不可用：${lastError.message}）');
  }
  throw lastError ?? const FormatException('插件地址打不开');
}

Future<List<int>> _fetchPluginOnce(String url) async {
  final client = NetworkSettings.createHttpClient(
    connectionTimeout: const Duration(seconds: 8),
  );
  try {
    final request = await client.getUrl(Uri.parse(url));
    request.headers.set(HttpHeaders.userAgentHeader, 'LaiCuiBa');
    final response = await request.close().timeout(const Duration(seconds: 30));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw FormatException('插件地址返回 HTTP ${response.statusCode}');
    }
    final builder = BytesBuilder(copy: false);
    await for (final chunk in response.timeout(const Duration(seconds: 30))) {
      builder.add(chunk);
      if (builder.length > _maxPluginBytes) {
        throw const FormatException('插件文件过大');
      }
    }
    return builder.takeBytes();
  } on FormatException {
    rethrow;
  } on Object catch (error) {
    throw FormatException('插件地址打不开：$error');
  } finally {
    client.close();
  }
}

Future<DanmakuSource> _saveAndRegister(
  WidgetRuntimeApi runtime,
  List<int> bytes, {
  required String address,
}) async {
  if (bytes.length > _maxPluginBytes) {
    throw const FormatException('插件文件过大');
  }
  final digest = md5.convert(bytes).toString();
  final dir = danmakuPluginDirectory();
  if (!dir.existsSync()) await dir.create(recursive: true);
  final saved = File(p.join(dir.path, '$digest.js'));
  if (!saved.existsSync() || saved.lengthSync() != bytes.length) {
    await saved.writeAsBytes(bytes, flush: true);
  }

  WidgetMeta meta;
  try {
    meta = await runtime.meta(saved.path);
  } on FormatException catch (error) {
    throw FormatException(error.message);
  } on Object catch (error) {
    final message = '$error';
    if (message.contains('WidgetMetadata not found')) {
      throw const FormatException('不是弹幕插件：没有找到 WidgetMetadata');
    }
    throw FormatException('读取弹幕插件失败：$message');
  }

  final isDanmu = meta.modules.any(
    (module) =>
        module.type == 'danmu' ||
        pluginSearchModules.contains(module.id) ||
        pluginSearchModules.contains(module.functionName) ||
        pluginCommentsModules.contains(module.functionName),
  );
  if (!isDanmu) {
    throw const FormatException('不是弹幕插件：没有找到弹幕模块');
  }

  final title = meta.title.trim();
  final idPart = meta.id.trim();
  return DanmakuSource(
    id: idPart.isEmpty ? 'plugin-$digest' : 'plugin-$idPart',
    name: title.isEmpty ? '本机弹幕插件' : title,
    baseUrl: address,
    pluginPath: saved.path,
    pluginVersion: meta.version.trim(),
  );
}

/// 通过插件脚本搜索、取分集与取弹幕的客户端。
///
/// 只做「调用 + 把返回值归一成既有的 [DanmakuMatch] / [DanmakuComment]」；
/// 重试、排序与缓存仍由 [DanmakuService] 统一处理。
class DanmakuPluginClient {
  DanmakuPluginClient(this.source, this._runtime);

  final DanmakuSource source;
  final WidgetRuntimeApi? _runtime;
  WidgetMeta? _meta;

  /// 分集 id → 该集的播放地址。插件取弹幕时会用它去对应平台抓；
  /// 没有时插件只能靠自己的映射表，容易抓空。
  final Map<int, String> _episodeLinks = {};

  WidgetRuntimeApi get _host {
    final runtime = _runtime;
    if (runtime == null) {
      throw const DanmakuException('当前环境没有组件运行环境，本机弹幕插件不可用');
    }
    return runtime;
  }

  Future<WidgetMeta> _metadata() async {
    final cached = _meta;
    if (cached != null) return cached;
    try {
      return _meta = await _host.meta(source.pluginPath);
    } on DanmakuException {
      rethrow;
    } on Object catch (error) {
      throw DanmakuException('读取弹幕插件失败：$error');
    }
  }

  Future<String> _functionFor(List<String> moduleIds) async {
    final meta = await _metadata();
    for (final id in moduleIds) {
      for (final module in meta.modules) {
        if (module.id == id || module.functionName == id) {
          return module.functionName;
        }
      }
    }
    return moduleIds.first;
  }

  Future<Object?> _call(
    List<String> moduleIds,
    Map<String, dynamic> params,
  ) async {
    final functionName = await _functionFor(moduleIds);
    try {
      return await _host.invoke(source.pluginPath, functionName, params);
    } on DanmakuException {
      rethrow;
    } on Object catch (error) {
      final message = '$error';
      if (message.contains('Data source function not found')) {
        throw DanmakuException('弹幕插件缺少 ${moduleIds.first} 函数');
      }
      throw DanmakuException('「${source.name}」执行失败：$message');
    }
  }

  Map<String, dynamic> _params({
    String? title,
    int? episode,
    int? animeId,
    int? commentId,
  }) {
    final link = commentId == null ? '' : (_episodeLinks[commentId] ?? '');
    return {
      if (title != null && title.isNotEmpty) 'title': title,
      'type': 'tv',
      'season': 1,
      if (episode != null) 'episode': episode,
      if (animeId != null) 'animeId': animeId,
      if (commentId != null) 'commentId': commentId,
      if (link.isNotEmpty) 'link': link,
      if (link.isNotEmpty) 'videoUrl': link,
    };
  }

  /// 按片名 + 集数挑一集：依次问插件搜索、取分集，返回匹配到的那一集在前。
  Future<List<DanmakuMatch>> searchEpisodes(
    String anime,
    String episode,
  ) async {
    final number = episodeNumber(episode) ?? int.tryParse(episode.trim());
    final animes = await _searchAnimes(anime, episode: number);
    for (final raw in animes.take(6)) {
      final animeTitle = _animeTitle(raw);
      var episodes = _matchesFromRawAnime(raw, animeTitle);
      if (episodes.isEmpty) {
        final animeId = _intOf(raw['animeId'] ?? raw['id']);
        if (animeId == null) continue;
        try {
          episodes = await _detailEpisodes(
            animeId,
            title: anime,
            episode: number,
          );
        } on DanmakuException {
          episodes = const [];
        }
      }
      if (episodes.isEmpty) continue;
      final picked = _pickEpisode(episodes, number);
      if (picked == null) continue;
      return [
        picked,
        for (final ep in episodes)
          if (ep.episodeId != picked.episodeId) ep,
      ];
    }
    return const [];
  }

  /// 「选择弹幕」面板用：按关键词搜出资源列表，并补齐每个资源的分集。
  Future<List<DanmakuAnime>> searchAnime(String keyword) async {
    final animes = await _searchAnimes(keyword);
    final out = <DanmakuAnime>[];
    for (final raw in animes.take(8)) {
      final animeTitle = _animeTitle(raw);
      var episodes = _matchesFromRawAnime(raw, animeTitle);
      if (episodes.isEmpty) {
        final animeId = _intOf(raw['animeId'] ?? raw['id']);
        if (animeId == null) continue;
        try {
          episodes = await _detailEpisodes(animeId, title: keyword);
        } on DanmakuException {
          episodes = const [];
        }
      }
      if (episodes.isEmpty) continue;
      out.add(
        DanmakuAnime(
          title: animeTitle.isEmpty ? keyword : animeTitle,
          episodes: episodes,
        ),
      );
    }
    return out;
  }

  /// 取一集弹幕。插件可能直接返回弹幕数组、弹弹play 对象，或分片列表；
  /// 分片时逐个下载再合并。
  Future<List<DanmakuComment>> comments(
    int episodeId, {
    String? title,
    int? episode,
    int? animeId,
  }) async {
    final raw = await _call(
      pluginCommentsModules,
      _params(
        title: title,
        episode: episode,
        animeId: animeId,
        commentId: episodeId,
      ),
    );
    final list = [...await _commentsFrom(raw)];
    list.sort((a, b) => a.timeMs.compareTo(b.timeMs));
    return list;
  }

  // -------------------------------------------------------------------------
  // 搜索结果
  // -------------------------------------------------------------------------

  Future<List<Map<String, dynamic>>> _searchAnimes(
    String keyword, {
    int? episode,
  }) async {
    final raw = await _call(
      pluginSearchModules,
      _params(title: keyword, episode: episode),
    );
    return _animeList(raw);
  }

  List<Map<String, dynamic>> _animeList(Object? raw) {
    if (raw is String) {
      try {
        return _animeList(jsonDecode(raw));
      } on FormatException {
        return const [];
      }
    }
    Object? list;
    if (raw is List) {
      list = raw;
    } else if (raw is Map) {
      list = raw['animes'] ?? raw['data'] ?? raw['list'];
      if (list is Map) list = list['animes'] ?? list['list'];
    }
    if (list is! List) return const [];
    return [
      for (final item in list)
        if (item is Map) Map<String, dynamic>.from(item),
    ];
  }

  String _animeTitle(Map<String, dynamic> raw) =>
      '${raw['animeTitle'] ?? raw['title'] ?? raw['name'] ?? ''}'.trim();

  List<DanmakuMatch> _matchesFromRawAnime(
    Map<String, dynamic> raw,
    String fallbackTitle,
  ) {
    final title = _animeTitle(raw);
    final episodes = raw['episodes'] ??
        (raw['episodeList'] is List ? raw['episodeList'] : null);
    if (episodes is! List) return const [];
    return _matchesFromEpisodes(
      [
        for (final ep in episodes)
          if (ep is Map) Map<String, dynamic>.from(ep),
      ],
      title.isEmpty ? fallbackTitle : title,
    );
  }

  Future<List<DanmakuMatch>> _detailEpisodes(
    int animeId, {
    String? title,
    int? episode,
  }) async {
    final raw = await _call(
      pluginDetailModules,
      _params(title: title, episode: episode, animeId: animeId),
    );
    final episodeList = _episodeList(raw);
    return _matchesFromEpisodes(episodeList, title ?? '');
  }

  List<Map<String, dynamic>> _episodeList(Object? raw) {
    if (raw is String) {
      try {
        return _episodeList(jsonDecode(raw));
      } on FormatException {
        return const [];
      }
    }
    if (raw is List) {
      return [
        for (final item in raw)
          if (item is Map) Map<String, dynamic>.from(item),
      ];
    }
    if (raw is Map) {
      final direct = raw['episodes'] ?? raw['episodeList'];
      if (direct != null) return _episodeList(direct);
      final bangumi = raw['bangumi'];
      if (bangumi is Map) return _episodeList(bangumi);
      final data = raw['data'];
      if (data != null) return _episodeList(data);
    }
    return const [];
  }

  List<DanmakuMatch> _matchesFromEpisodes(
    List<Map<String, dynamic>> episodes,
    String animeTitle,
  ) {
    final out = <DanmakuMatch>[];
    for (final ep in episodes) {
      final id = _intOf(
        ep['episodeId'] ?? ep['episode_id'] ?? ep['commentId'] ?? ep['id'],
      );
      if (id == null) continue;
      final link = '${ep['url'] ?? ep['videoUrl'] ?? ep['video_url'] ?? ''}'
          .trim();
      if (link.isNotEmpty) _episodeLinks[id] = link;
      out.add(
        DanmakuMatch(
          episodeId: id,
          animeTitle: animeTitle,
          episodeTitle:
              '${ep['episodeTitle'] ?? ep['episode_title'] ?? ep['title'] ?? ep['name'] ?? ''}'
                  .trim(),
        ),
      );
    }
    return out;
  }

  DanmakuMatch? _pickEpisode(List<DanmakuMatch> episodes, int? number) {
    if (number == null) return episodes.first;
    for (final ep in episodes) {
      if (episodeNumber(ep.episodeTitle) == number) return ep;
    }
    for (final ep in episodes) {
      final pattern = RegExp('第\\s*$number\\s*[集话話]');
      if (pattern.hasMatch(ep.episodeTitle)) return ep;
    }
    return null;
  }

  // -------------------------------------------------------------------------
  // 弹幕解析
  // -------------------------------------------------------------------------

  Future<List<DanmakuComment>> _commentsFrom(Object? raw) async {
    if (raw == null) return const [];
    if (raw is String) return _commentsFromText(raw);
    if (raw is List) return _commentsFromList(raw);
    if (raw is Map) return _commentsFromMap(raw);
    return const [];
  }

  Future<List<DanmakuComment>> _commentsFromText(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const [];
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      try {
        return _commentsFrom(jsonDecode(trimmed));
      } on FormatException {
        // 不是 JSON，交给 parseDanmaku 按 XML 试一次。
      }
    }
    return parseDanmaku(trimmed);
  }

  Future<List<DanmakuComment>> _commentsFromList(List<dynamic> raw) async {
    if (raw.isEmpty) return const [];
    final maps = [
      for (final item in raw)
        if (item is Map) Map<String, dynamic>.from(item),
    ];
    if (maps.isNotEmpty && maps.every(_isSegment)) {
      return _commentsFromSegments(maps);
    }
    if (maps.isNotEmpty && maps.every(_isDanmakuMap)) {
      return _parseCommentMaps(maps);
    }
    final nested = <DanmakuComment>[];
    for (final item in raw) {
      if (item is Map && (item.containsKey('comments') || item.containsKey('segmentList'))) {
        nested.addAll(await _commentsFrom(item));
      }
    }
    if (nested.isNotEmpty) return nested;
    return parseDanmaku(jsonEncode(raw));
  }

  Future<List<DanmakuComment>> _commentsFromMap(Map<dynamic, dynamic> raw) async {
    final comments = raw['comments'];
    if (comments is List) return _commentsFromList(comments);
    if (comments is Map) {
      if (comments.containsKey('segmentList')) {
        return _commentsFromMap(comments);
      }
      if (comments.containsKey('comments')) return _commentsFromMap(comments);
    }
    final segmentList = raw['segmentList'];
    if (segmentList is List) {
      if (segmentList.isEmpty) return const [];
      final maps = [
        for (final item in segmentList)
          if (item is Map) Map<String, dynamic>.from(item),
      ];
      if (maps.isNotEmpty && maps.every(_isSegment)) {
        return _commentsFromSegments(maps);
      }
    }
    for (final key in const ['data', 'result', 'body']) {
      final nested = raw[key];
      if (nested != null) {
        final found = await _commentsFrom(nested);
        if (found.isNotEmpty) return found;
      }
    }
    return const [];
  }

  bool _isSegment(Map<dynamic, dynamic> raw) {
    final url = raw['url'] ?? raw['segmentUrl'] ?? raw['downloadUrl'];
    return url is String && url.trim().isNotEmpty && !raw.containsKey('p');
  }

  bool _isDanmakuMap(Map<dynamic, dynamic> raw) =>
      (raw['p'] is String && raw['m'] is String) ||
      raw.containsKey('timeMs') ||
      raw.containsKey('time_ms') ||
      (raw.containsKey('text') && (raw.containsKey('time') || raw.containsKey('timeMs')));

  List<DanmakuComment> _parseCommentMaps(List<Map<String, dynamic>> maps) {
    final out = <DanmakuComment>[];
    for (final raw in maps) {
      final p = raw['p'];
      final content = raw['m'];
      if (p is String && content is String) {
        final parsed = parseDanmaku(jsonEncode({'comments': [raw]}));
        out.addAll(parsed);
        continue;
      }
      final text = '${raw['text'] ?? raw['m'] ?? raw['content'] ?? ''}'.trim();
      if (text.isEmpty) continue;
      final timeMs = _intOf(raw['timeMs'] ?? raw['time_ms']);
      final seconds = double.tryParse('${raw['time'] ?? ''}');
      final ms = timeMs ?? (seconds == null ? null : (seconds * 1000).round());
      if (ms == null || ms < 0) continue;
      final mode = _intOf(raw['mode']) ?? DanmakuComment.scroll;
      final color = _intOf(raw['color']) ?? 0xFFFFFF;
      out.add(
        DanmakuComment(
          timeMs: ms,
          text: text,
          mode: mode,
          color: color & 0xFFFFFF,
        ),
      );
    }
    return out;
  }

  Future<List<DanmakuComment>> _commentsFromSegments(
    List<Map<String, dynamic>> segments,
  ) async {
    final out = <DanmakuComment>[];
    for (final segment in segments) {
      final url =
          '${segment['url'] ?? segment['segmentUrl'] ?? segment['downloadUrl'] ?? ''}'
              .trim();
      if (url.isEmpty) continue;
      try {
        final body = await _fetchText(url);
        out.addAll(await _commentsFromText(body));
      } on FormatException catch (error) {
        throw DanmakuException('下载弹幕分片失败：${error.message}');
      } on Object catch (error) {
        throw DanmakuException('下载弹幕分片失败：$error');
      }
    }
    out.sort((a, b) => a.timeMs.compareTo(b.timeMs));
    return out;
  }

  Future<String> _fetchText(String url) async {
    final client = NetworkSettings.createHttpClient(
      connectionTimeout: const Duration(seconds: 15),
    );
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.userAgentHeader, 'LaiCuiBa');
      final response = await request.close().timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw FormatException('HTTP ${response.statusCode}');
      }
      final bytes = await response
          .fold<BytesBuilder>(
            BytesBuilder(copy: false),
            (builder, chunk) => builder..add(chunk),
          )
          .timeout(const Duration(seconds: 30));
      return utf8.decode(bytes.takeBytes(), allowMalformed: true);
    } finally {
      client.close();
    }
  }
}

int? _intOf(Object? raw) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  return int.tryParse('${raw ?? ''}'.trim());
}
