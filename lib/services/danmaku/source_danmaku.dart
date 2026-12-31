import 'dart:async';

import '../widgets/widget_runtime.dart';
import 'danmaku_api.dart';
import 'danmaku_plugin.dart';

/// 一集的弹幕，连同它是从哪个源、哪一集匹配来的。
class DanmakuEpisode {
  const DanmakuEpisode({
    required this.source,
    required this.match,
    required this.comments,
  });

  final DanmakuSource source;
  final DanmakuMatch match;
  final List<DanmakuComment> comments;

  int get count => comments.length;
}

/// 一次取弹幕的结果：要么拿到内容，要么拿到一句能读懂的原因。
///
/// 空结果也用 [message] 说明白（"没有匹配到"、"源要求 AppId"），播放页原样显示——
/// 不把"没弹幕"和"没接上"混成同一个沉默。
class DanmakuOutcome {
  const DanmakuOutcome._(this.episode, this.message);

  const DanmakuOutcome.ready(DanmakuEpisode episode) : this._(episode, '');

  const DanmakuOutcome.empty(String message) : this._(null, message);

  final DanmakuEpisode? episode;
  final String message;

  bool get hasContent => episode != null && episode!.count > 0;
}

/// 可以直接发请求的源：启用，且不需要凭据或已填凭据（内置没凭据的被跳过）。
///
/// 自动匹配与「选择弹幕」的手动搜索都用它判断该问谁。
List<DanmakuSource> askableDanmakuSources(Iterable<DanmakuSource> sources) =>
    sources
        .where((s) => s.enabled && (!s.needsCredentials || s.hasCredentials))
        .toList();

/// 按「片名 + 集数」去弹幕源里找这一集。
///
/// 顺序与原版一致：先按片名和集数搜（播放页本来就知道这两样），搜不到再拿拼出来
/// 的文件名去 `/match`。一个源通了就不再问下一个；全部落空时把最有用的一句错误
/// 带上去（凭据问题比"没匹配到"更值得说）。
///
/// 需要凭据却还没填的源（默认的内置弹弹play）直接跳过：发出去只会得到 401，
/// 既白等一次请求，它的提示还会盖过后面源的真实结果。
/// 每类源的请求超时。
///
/// 官方接口通常几百毫秒就回，10 秒足够判断失败；自建 / 本机 LogVar 服务
/// 第一次按片名检索要现抓，实测 20 秒上下（之后有缓存），沿用 10 秒会把
/// 第一次请求固定判成超时，所以给 30 秒。
Duration danmakuTimeoutFor(
  DanmakuSource source, {
  Duration official = const Duration(seconds: 10),
  Duration selfHosted = const Duration(seconds: 30),
}) =>
    source.needsCredentials ? official : selfHosted;

class DanmakuService {
  DanmakuService({
    DanmakuApi Function(DanmakuSource source)? apiFor,
    Duration timeout = const Duration(seconds: 10),
    Duration selfHostedTimeout = const Duration(seconds: 30),
    this.widgets,
  })  : timeout = timeout,
        selfHostedTimeout = selfHostedTimeout,
        _apiFor = apiFor ??
            ((source) => DanmakuApi(
                  source,
                  timeout: danmakuTimeoutFor(
                    source,
                    official: timeout,
                    selfHosted: selfHostedTimeout,
                  ),
                ));

  final DanmakuApi Function(DanmakuSource source) _apiFor;
  final Duration timeout;
  final Duration selfHostedTimeout;

  /// 组件运行环境（本机 JS 弹幕插件用）。测试或未启动时可以是 null。
  final WidgetRuntimeApi? Function()? widgets;

  /// 同一个「片名|集数|源」只问一次。换集自然换 key，不做过期策略——
  /// 一集的弹幕在一场播放里不会变。
  final Map<String, DanmakuEpisode> _cache = {};

  /// 源按「内置在前的用户配置」顺序试，`enabled == false` 的直接跳过。
  Future<DanmakuOutcome> load({
    required String title,
    required String episode,
    required List<DanmakuSource> sources,
    String? fileHash,
    int? fileSize,
    int? durationMs,
  }) async {
    final usable = sources.where((s) => s.enabled).toList();
    if (usable.isEmpty) {
      return const DanmakuOutcome.empty('还没有可用的弹幕源，去 设置 → 弹幕 里加一个');
    }
    final askable = askableDanmakuSources(usable);
    if (askable.isEmpty) {
      return const DanmakuOutcome.empty(
        '弹弹play 需要 AppId/AppSecret：到 设置 → 弹幕源 里填写，或者添加一个自建弹幕服务器',
      );
    }
    final number = episodeNumber(episode);
    final fileName = _fileName(title, episode);
    String? firstError;

    for (final source in askable) {
      final key = '$title|${number ?? episode}|${source.id}';
      final cached = _cache[key];
      if (cached != null) return DanmakuOutcome.ready(cached);

      if (source.isPlugin) {
        try {
          final client = DanmakuPluginClient(source, widgets?.call());
          final matches = await client.searchEpisodes(title, episode);
          final match = matches.isEmpty ? null : matches.first;
          if (match == null) continue;
          final comments = await client.comments(
            match.episodeId,
            title: title,
            episode: number,
          );
          if (comments.isEmpty) continue;
          final hit = DanmakuEpisode(
            source: source,
            match: match,
            comments: comments,
          );
          _cache[key] = hit;
          return DanmakuOutcome.ready(hit);
        } on DanmakuException catch (e) {
          firstError ??= e.message;
        } on TimeoutException {
          firstError ??= '「${source.name}」超时了';
        } catch (e) {
          firstError ??= '「${source.name}」出错了：$e';
        }
        continue;
      }

      final api = _apiFor(source);
      try {
        final match = await _match(api, title, episode, number, fileName,
            fileHash: fileHash, fileSize: fileSize, durationMs: durationMs);
        if (match == null) continue;
        final comments = await api.comments(match.episodeId);
        if (comments.isEmpty) continue;
        final hit = DanmakuEpisode(
          source: source,
          match: match,
          comments: comments,
        );
        _cache[key] = hit;
        return DanmakuOutcome.ready(hit);
      } on DanmakuException catch (e) {
        firstError ??= e.message;
      } on TimeoutException {
        firstError ??= '「${source.name}」超时了';
      } catch (e) {
        firstError ??= '「${source.name}」出错了：$e';
      } finally {
        api.close();
      }
    }
    return DanmakuOutcome.empty(
      firstError ?? '没有匹配到弹幕，可以换个片名再试，或在这集手动选一个',
    );
  }

  /// 换片名重试时把旧的否定结果一起丢掉。
  void clearCache() => _cache.clear();

  /// 按关键词搜资源（播放页「选择弹幕」页用）。错误交给调用方转成界面文案。
  Future<List<DanmakuAnime>> searchAnimes(
    DanmakuSource source,
    String keyword,
  ) async {
    if (source.isPlugin) {
      return DanmakuPluginClient(source, widgets?.call()).searchAnime(keyword);
    }
    final api = _apiFor(source);
    try {
      return await api.searchAnime(keyword);
    } finally {
      api.close();
    }
  }

  /// 手动选中的某一集：直接取这一集弹幕，不再重新匹配。
  Future<DanmakuOutcome> loadSelected({
    required DanmakuSource source,
    required DanmakuMatch match,
  }) async {
    if (source.isPlugin) {
      try {
        final client = DanmakuPluginClient(source, widgets?.call());
        final comments = await client.comments(match.episodeId);
        if (comments.isEmpty) {
          return DanmakuOutcome.empty('这一集没有弹幕（${match.label}）');
        }
        return DanmakuOutcome.ready(
          DanmakuEpisode(source: source, match: match, comments: comments),
        );
      } on DanmakuException catch (e) {
        return DanmakuOutcome.empty(e.message);
      } on TimeoutException {
        return DanmakuOutcome.empty('「${source.name}」超时了');
      } catch (e) {
        return DanmakuOutcome.empty('「${source.name}」出错了：$e');
      }
    }
    final api = _apiFor(source);
    try {
      final comments = await api.comments(match.episodeId);
      if (comments.isEmpty) {
        return DanmakuOutcome.empty('这一集没有弹幕（${match.label}）');
      }
      return DanmakuOutcome.ready(
        DanmakuEpisode(source: source, match: match, comments: comments),
      );
    } on DanmakuException catch (e) {
      return DanmakuOutcome.empty(e.message);
    } on TimeoutException {
      return DanmakuOutcome.empty('「${source.name}」超时了');
    } catch (e) {
      return DanmakuOutcome.empty('「${source.name}」出错了：$e');
    } finally {
      api.close();
    }
  }

  Future<DanmakuMatch?> _match(
    DanmakuApi api,
    String title,
    String episode,
    int? number,
    String fileName, {
    String? fileHash,
    int? fileSize,
    int? durationMs,
  }) async {
    if (number != null) {
      final found = await api.searchEpisodes(title, '$number');
      if (found.isNotEmpty) return found.first;
    }
    final matched = await api.matchFile(
      fileName: fileName,
      fileHash: fileHash,
      fileSize: fileSize,
      durationMs: durationMs,
    );
    return matched.isEmpty ? null : matched.first;
  }

  /// 拼一个"像文件名"的字符串给 `/match`：`[LaiCuiBa] 三体 - 第01集.mp4`。
  /// 服务器只认文件名里的片名与集数，扩展名随便给一个常见的即可。
  static String _fileName(String title, String episode) {
    final n = episodeNumber(episode);
    final ep = n == null ? episode : '第${n.toString().padLeft(2, '0')}集';
    return '[LaiCuiBa] $title - $ep.mp4';
  }
}
