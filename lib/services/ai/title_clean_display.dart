import 'package:flutter/material.dart';

import '../../models/models.dart';
import 'ai_title_cleaner.dart';
import 'title_cleaner.dart';

/// 选集区按内容类型排版，三类宽度策略不同：
/// - [film]：版本名长短不一，按文字实测宽度，不能被等宽截断；
/// - [series]：集号短标签，手机上固定等宽、一排多个更整齐；
/// - [live]：线路名短标签（线路1/2），同剧集走等宽。
enum EpisodeKind { film, series, live }

/// 搜索结果一行要显示的两段文字：片名与更新状态备注。
/// [note] 为空表示没从标题里提取到状态，调用方继续显示源站 remarks。
class SearchTitle {
  const SearchTitle({required this.title, required this.note});

  final String title;
  final String note;

  bool get hasNote => note.isNotEmpty;
}

/// 根据设置决定「显示层」的集名/标题净化。只改显示，不影响播放与续播。
/// 本地规则同步生效（原版「本机整理」）；开了 AI 且配置就绪时，
/// 由详情页调用 [primeEpisodes] 异步整理一次并写入内存缓存，整理完刷新显示。
class TitleCleanDisplay {
  TitleCleanDisplay._();

  /// 内存缓存：key 为稳定标识（siteKey+title），value 为整理后的集名表。
  /// 不持久化——AI 结果随配置/模型变化，下次打开重新整理（对齐原版「下次重新整理」）。
  static final Map<String, List<String>> _episodeCache = {};

  /// 设置页「清除 AI 整理缓存」：丢掉内存里的整理结果，下次打开重新整理。
  static void clearCache() => _episodeCache.clear();

  static bool episodeEnabled(AppSettings s) =>
      s.titleCleanEnabled && s.titleCleanDetail;

  /// 已填好大模型接口地址与 API Key。
  ///
  /// 是否走 AI 不由单独开关决定：配置了就自动用 AI 整理，没配置就走本地规则；
  /// AI 出错时也退回本地。旧的 `titleCleanUseAi` 字段只保留持久化兼容，不再读取。
  static bool aiConfigured(AppSettings s) =>
      s.aiBaseUrl.trim().isNotEmpty && s.aiApiKey.trim().isNotEmpty;

  static bool searchEnabled(AppSettings s) =>
      s.titleCleanEnabled && s.titleCleanSearch;

  static String _cacheKey(String seed) => seed.trim();

  /// 该片是否已有 AI 整理结果。
  static List<String>? cachedEpisodes(String seed) => _episodeCache[_cacheKey(seed)];

  /// 详情页异步预整理（仅自动整理）。返回是否发生了内容变化（供调用方决定是否 setState）。
  ///
  /// 出不出 AI 只看总开关 + 详情页作用面 + 是否配置了大模型；手动点 ⊕
  /// 切到「整理后」只用本地规则，不在这里请求。
  static Future<bool> primeEpisodes({
    required String seed,
    required List<String> raw,
    required AppSettings s,
  }) async {
    if (!episodeEnabled(s) || !aiConfigured(s) || raw.isEmpty) return false;
    final config = AiTitleConfig(
      baseUrl: s.aiBaseUrl,
      model: s.aiModel,
      apiKey: s.aiApiKey,
    );
    final result = await AiTitleCleaner.cleanEpisodes(
      raw,
      config,
      onlyEpisodeNumber: s.titleCleanOnlyNumber,
    );
    if (result.usedFallback) return false;
    final key = _cacheKey(seed);
    final before = _episodeCache[key];
    final changed = before == null ||
        before.length != result.items.length ||
        !_same(before, result.items);
    _episodeCache[key] = result.items;
    return changed;
  }

  static bool _same(List<String> a, List<String> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// 单集片源（电影）的集名。
  ///
  /// TVBox/网盘源常把整串文件名当唯一一集的集名（如
  /// `[1.54GB]（2026）美国 Holy.Father.2026.1080p`），按钮和选集格都塞不下，
  /// 加省略号也只是截断难看的字符串。单集统一显示「正片」——没丢信息：
  /// 片名/年份/地区已在详情头部，集号对电影本就没有意义。
  static const filmLabel = '正片';

  /// 只有一集时返回 [filmLabel]；多集返回空串，调用方继续走原净化逻辑。
  static String filmOrEmpty(int episodeCount) =>
      episodeCount == 1 ? filmLabel : '';

  /// 设置项「保留资源大小」的 extra 键（真实存盘位置，与旧设置页一致）。
  static const keepSizeExtraKey = 'titleCleanKeepSize';

  /// 整理后集名/标题末尾是否附上源文件体积（默认开）。
  static bool keepSize(AppSettings s) =>
      s.extra[keepSizeExtraKey] as bool? ?? true;

  /// 详情页选集列表的显示文案。
  /// [manual] 为 true 表示用户手动点 ⊕ 切到「整理后」：即使总开关或
  /// 「详情页集名净化」关着，也允许整理，但只走本地规则、不采用 AI 结果。
  static String episode(
    AppSettings s,
    String raw, {
    required int index,
    List<String>? aiItems,
    bool manual = false,
  }) {
    if (!manual && !episodeEnabled(s)) return raw;
    if (!manual && aiItems != null && index < aiItems.length) {
      return aiItems[index];
    }
    return TitleCleaner.cleanEpisode(
      raw,
      index: index,
      onlyEpisodeNumber: s.titleCleanOnlyNumber,
      keepSize: keepSize(s),
    );
  }

  /// 电影的多个播放版本（`BD国英双语双字` / `原声版` / `国语`）常被源当作多「集」
  /// 塞进 episodes。它们没有集号 token，也不带网盘文件名噪声，属于版本名而非剧集，
  /// 必须显示真实名字——洗成「第1集 / 第2集」正是详情页 long-standing 的错。
  ///
  /// 判成版本列表要同时满足：至少两条、每条都短（chip 92px 装得下）、不含集号
  /// token、不含体积/扩展名等文件噪声。这样剧集（有集号）和整部无分集的网盘文件
  /// （长文件名）都不会被误判，仍走原来的兜底逻辑。
  static final RegExp _fileNoise = RegExp(
    r'(?:\[\s*\d|\d+\s*(?:GB|MB)|\.(?:mp4|mkv|avi|mov|ts)\b)',
    caseSensitive: false,
  );

  static bool looksLikeVersionList(List<String> labels) {
    if (labels.length < 2) return false;
    for (final label in labels) {
      final s = label.trim();
      if (s.isEmpty || s.length > 12) return false;
      if (_rawEpisodeToken(s) != null) return false;
      if (TitleCleaner.parse(s).hasEpisode) return false;
      if (_fileNoise.hasMatch(s)) return false;
    }
    return true;
  }

  /// 纯数字短标签（`1` / `2` / `3`）是源站最常见的集号写法；它们没有
  /// `第N集` / `S01E01` 这类集号 token，会通过 [looksLikeVersionList] 的
  /// 判定，但排版上应按剧集走等宽 4 列，而不是电影的自适应宽度
  /// （自适应最小 92px，手机一行只能排 3 个）。
  static final RegExp _bareEpisodeNumber = RegExp(r'^\d{1,4}$');

  static bool _allBareNumbers(List<String> labels) =>
      labels.isNotEmpty &&
      labels.every((label) => _bareEpisodeNumber.hasMatch(label.trim()));

  /// 选集区的排版类型，决定 chip 宽度策略（等宽 vs 自适应）。
  ///
  /// 直播优先（线路名短且点击直接播放）；电影覆盖单集正片与多版本列表
  /// （版本名长短不一，等宽会把 `BD国英双语双字` 截成 `BD国英…`）；
  /// 其余为剧集，集号短标签适合等宽一排多个。纯数字列表虽命中版本列表
  /// 规则，但属于集号，仍判为剧集；显示层 [looksLikeVersionList] 不受影响，
  /// 短数字标签原样展示。
  static EpisodeKind kindOf(List<String> labels, {required bool? live}) {
    if (live == true) return EpisodeKind.live;
    if (labels.length == 1) return EpisodeKind.film;
    if (looksLikeVersionList(labels) && !_allBareNumbers(labels)) {
      return EpisodeKind.film;
    }
    return EpisodeKind.series;
  }

  /// 详情页选集格文案，含「原集名 / 整理后」切换。
  ///
  /// 这里是**完整文案**，只进长按 Tooltip；格子上显示的是 [episodeBadge]。
  /// 单集电影的「整理后」用 [filmLabel] 保持简洁（长串网盘文件名塞不下），
  /// 但「原集名」必须返回真实集名——否则切换按钮两边一模一样、失去意义。
  /// 多集的「原集名」同样返回源站真实集名，不再合成 `片名 S01E序号`：
  /// 合成名五集前缀全同，在窄 chip 里截断后变成一模一样的串。
  static String episodeForGrid(
    AppSettings s,
    String raw, {
    required int index,
    required int episodeCount,
    required bool originalNames,
    List<String>? aiItems,
    bool manual = false,
  }) {
    if (episodeCount == 1) {
      return originalNames ? raw : filmLabel;
    }
    if (originalNames) return raw;
    return episode(
      s,
      raw,
      index: index,
      aiItems: aiItems,
      manual: manual,
    );
  }

  /// 从源站原名里取出原样的集号 token（S01E01 / 第1集 / E01 等）。
  /// 只取集号本身，不带片名与体积标签。
  static final RegExp _episodeToken = RegExp(
    r'S\d{1,3}\s*E(?:P)?\s*\d{1,4}|第\s*\d{1,4}\s*集|\bE(?:P)?\s*\d{1,4}\b',
    caseSensitive: false,
  );

  static String? _rawEpisodeToken(String raw) =>
      _episodeToken.firstMatch(raw)?.group(0)?.replaceAll(RegExp(r'\s'), '');

  /// 详情页选集 chip 上的短集号——手机上 chip 只有约 92px，装不下网盘源的
  /// 超长文件名（`[2.65GB]云初令.S01E01.4K.国语中字.mp4`），必须只显示能一眼
  /// 辨认的集号。完整名字由 [episodeForGrid] 放进长按 Tooltip。
  ///
  /// 两个状态用不同写法保留切换意义：
  /// - 「原集名」取源站原名的集号原文（S01E01 / 第1集 / E01），取不到按序号兜底；
  /// - 「整理后」走 [TitleCleaner] 的规范集号（有季 SxxExx，无季 第N集）。
  static String episodeBadge(
    AppSettings s,
    String raw, {
    required int index,
    required int episodeCount,
    required bool originalNames,
    List<String>? aiItems,
  }) {
    if (episodeCount == 1) return originalNames ? '原片' : filmLabel;
    if (originalNames) {
      final token = _rawEpisodeToken(raw);
      return token ?? '第${index + 1}集';
    }
    final parsed = TitleCleaner.parse(raw);
    final ep = parsed.episode ?? index + 1;
    if (parsed.season != null) {
      return 'S${parsed.season.toString().padLeft(2, '0')}E'
          '${ep.toString().padLeft(2, '0')}';
    }
    return '第$ep集';
  }

  /// 搜索结果标题（只取片名）。
  static String searchTitle(AppSettings s, String raw) => search(s, raw).title;

  /// 搜索结果展示：片名 + 更新状态备注（只在开启搜索结果标题净化时整理；
  /// 纯本地规则，不请求大模型）。
  static SearchTitle search(AppSettings s, String raw) {
    if (!searchEnabled(s)) return SearchTitle(title: raw, note: '');
    final cleaned = TitleCleaner.cleanSearch(raw);
    return SearchTitle(title: cleaned.title, note: cleaned.note);
  }

  /// 按字符数中间省略，用于宽度固定、不便做像素测量的行内文本。
  /// 超过 [maxChars] 时保留头尾、中间插省略号（头多留一位）。
  static String ellipsizeMiddleChars(String text, int maxChars) {
    if (text.length <= maxChars || maxChars < 2) return text;
    const ellipsis = '…';
    final keep = maxChars - 1;
    final head = (keep / 2).ceil();
    final tail = keep - head;
    return '${text.substring(0, head)}$ellipsis'
        '${tail > 0 ? text.substring(text.length - tail) : ''}';
  }

  /// 中间省略：文字超过 [maxWidth] 时保留头部与尾部，中间插省略号，
  /// 比 `TextOverflow.ellipsis` 只砍尾部保留更多可辨认信息
  /// （如 `[2.65GB]云初令.完整版.mp4` → `[2.65GB]…完整版.mp4`）。
  /// 按实测宽度贪心分配头尾字符（头部优先多留一点），放得下就原样返回。
  static String ellipsizeMiddle(
    String text, {
    required double maxWidth,
    required TextStyle style,
    required TextDirection direction,
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    double measure(String s) {
      final painter = TextPainter(
        text: TextSpan(text: s, style: style),
        maxLines: 1,
        textDirection: direction,
        textScaler: textScaler,
      )..layout();
      final w = painter.width;
      painter.dispose();
      return w;
    }

    if (measure(text) <= maxWidth) return text;
    const ellipsis = '…';
    // 从「只差一个字符」开始往下试：保留 n 个字符，头多留、尾少留。
    // 中文是 BMP 单 code unit，substring 按 length 切是安全的。
    for (var keep = text.length - 1; keep >= 0; keep--) {
      final head = (keep / 2).ceil();
      final tail = keep - head;
      final candidate = '${text.substring(0, head)}$ellipsis'
          '${tail > 0 ? text.substring(text.length - tail) : ''}';
      if (measure(candidate) <= maxWidth) return candidate;
    }
    return ellipsis;
  }
}
