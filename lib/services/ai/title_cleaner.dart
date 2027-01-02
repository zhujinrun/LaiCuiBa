/// 集名与标题净化（对齐 BieCuiLe 1.1.9 的 `title_cleaner` / `episode_cleaner`）。
///
/// 网盘资源常把标题写乱来躲审核（在字间插符号、堆清晰度标签、季集号写进片名）。
/// 这里只做**本地规则**：去掉插进去的符号、清晰度编码标签，认出季集号；
/// 没配置大模型或 AI 出错时用这一层，配置了大模型由 [AiTitleCleaner] 再补。
///
/// 纯函数、无副作用、不依赖平台：改显示，不影响播放和续播。
library;

/// 净化后的结构结果。
class CleanedTitle {
  const CleanedTitle({
    required this.original,
    required this.name,
    required this.display,
    this.season,
    this.episode,
  });

  final String original;
  /// 去掉季集号与标签后的片名。
  final String name;
  /// 展示用文本（片名 + 规范季集号）。
  final String display;
  final int? season;
  final int? episode;

  bool get hasEpisode => episode != null;
}

/// 搜索结果净化后的结构结果：片名 + 更新状态备注。
class CleanedSearchTitle {
  const CleanedSearchTitle({required this.title, required this.note});

  /// 干净片名（季号如「第2季」保留在片名里）。
  final String title;
  /// 更新状态短备注（「更新至第111集」「全40集」），没有则为空串。
  final String note;

  bool get hasNote => note.isNotEmpty;
}

class TitleCleaner {
  TitleCleaner._();

  /// 清晰度、编码、来源、语言标记等噪声标签。
  /// 只在独立 token 或成对括号里匹配，避免误伤片名里的字。
  static final RegExp _qualityTag = RegExp(
    r'(?:'
    r'2160p|1080p|720p|480p|4k|8k|hdr10\+?|hdr|dv|dolby[ -]?vision|'
    r'web-?dl|web-?rip|bluray|bdrip|brrip|hdtv|remux|ts|tc|'
    r'x264|x265|h\.?264|h\.?265|hevc|av1|10bit|'
    r'ddp?5\.1|dts|aac|ac3|truehd|atmos|全景声|杜比|'
    r'国语|粤语|中字|双语|简繁|无删减|未删减|高清|超清|蓝光|修复版?|独家|'
    r'ma10p|ma5p'
    r')',
    caseSensitive: false,
  );

  /// S01E12 / s1e12 / S01EP12。
  static final RegExp _sxxexx = RegExp(
    r'\bS(\d{1,3})\s*E(?:P)?\s*(\d{1,4})\b',
    caseSensitive: false,
  );
  /// 第1季第12集 / 第1季12集 / 1季12集 / 1季12。
  static final RegExp _cnSeasonEpisode = RegExp(
    r'(?:第\s*)?(\d{1,3})\s*季\s*(?:第\s*)?(\d{1,4})\s*集?',
  );
  /// 第12集 / 12集 / EP12 / E12。
  /// 中文「集」后不能用 \b（中文不是 word 字符），改用负向前瞻挡住「集数」类词。
  static final RegExp _episodeOnly = RegExp(
    r'(?:第\s*)?(\d{1,4})\s*集(?!数)|\bE(?:P)?\s*(\d{1,4})\b',
    caseSensitive: false,
  );
  /// 单独季号：第2季 / S2。
  static final RegExp _seasonOnly = RegExp(
    r'(?:第\s*)?(\d{1,3})\s*季\b|\bS(\d{1,3})\b',
    caseSensitive: false,
  );

  /// 净化片名/搜索结果标题：去符号、去标签、去季集号，只留片名。
  static String cleanTitle(String raw) => parse(raw).name;

  /// 搜索结果标题净化（纯本地规则，对齐原版）：盘搜等「扫码【更新至第111集】xxx」
  /// 整理成「片名 + 更新状态」两部分。
  static final RegExp _searchUpdating = RegExp(
    r'(?:更新至|更新到|更至|连载至|更新)\s*第?\s*(\d+)\s*([集话話期])?',
  );
  static final RegExp _searchFullSet = RegExp(
    r'全\s*(\d+)\s*([集话話期])',
  );
  /// 网盘推广词、括号、符号、清晰度前缀、链接、扩展名整串剔除。
  static final RegExp _searchNoise = RegExp(
    r'[【】\[\]（）()《》{}|#@*%~★☆●◆✦▶►💥🔥]|'
    r'扫码|更新至|更新到|更至|连载至|完结|全\s*\d+\s*[集话話期]|'
    r'夸克|阿里|百度|网盘|迅雷|天翼|移动云|合集|'
    r'https?://\S+|\.(?:mkv|mp4|avi|mov|ts)\b|'
    r'\b(?:UC|115|4K|8K|HDR10?\+?|DV|1080P?|2160P?)\b',
    caseSensitive: false,
  );
  /// 括号里或独立写出的年份，如「(2025)」。
  static final RegExp _searchYear = RegExp(
    r'[（(]\s*(?:19|20)\d{2}\s*[)）]|\s+(?:19|20)\d{2}\s*$',
  );
  /// 中文字符之间插入的符号与空格，如「生%活*大 爆*炸」。
  static final RegExp _searchCjkFiller = RegExp(
    r'([\u4e00-\u9fff])[ \t%*#@^~|+=._\-]+(?=[\u4e00-\u9fff])',
  );

  /// 搜索结果标题净化：返回干净片名与提取出的更新状态。
  static CleanedSearchTitle cleanSearch(String raw) {
    final original = raw.trim();
    if (original.isEmpty) {
      return const CleanedSearchTitle(title: '', note: '');
    }

    var text = original;
    String note = '';

    final upd = _searchUpdating.firstMatch(text);
    if (upd != null) {
      final unit = upd.group(2) ?? '集';
      note = '更新至第${upd.group(1)}$unit';
      text = text.replaceFirst(_searchUpdating, ' ');
    } else {
      final full = _searchFullSet.firstMatch(text);
      if (full != null) {
        final unit = full.group(2) ?? '集';
        note = '全${full.group(1)}$unit';
        text = text.replaceFirst(_searchFullSet, ' ');
      }
    }

    // 去掉噪声词、清晰度标签、残留集号（SxxExx 整段去掉，第N季保留）。
    text = text
        .replaceAll(_searchYear, ' ')
        .replaceAll(_searchNoise, ' ')
        .replaceAll(_qualityTag, ' ')
        .replaceAll(_sxxexx, ' ')
        .replaceAllMapped(_cnSeasonEpisode, (m) => ' \u0000第${m.group(1)}季\u0000 ')
        .replaceAll(_episodeOnly, ' ');
    // 汉字间插入的符号/空格反复剥到稳定（相邻字符会互相重叠）。
    for (var i = 0; i < 3; i++) {
      final next = text.replaceAllMapped(_searchCjkFiller, (m) => m.group(1)!);
      if (next == text) break;
      text = next;
    }
    final cleaned = _collapse(text.replaceAll('\u0000', '')).replaceAll(
      RegExp(r'^[\s\-·,，。:：]+|[\s\-·,，。:：]+$'),
      '',
    );
    return CleanedSearchTitle(
      title: cleaned.isEmpty ? original : cleaned,
      note: note,
    );
  }

  /// 解析标题，给出片名、季集号与规范展示文本。
  static CleanedTitle parse(String raw) {
    final original = raw.trim();
    if (original.isEmpty) {
      return const CleanedTitle(original: '', name: '', display: '');
    }

    int? season;
    int? episode;

    final sxx = _sxxexx.firstMatch(original);
    if (sxx != null) {
      season = int.tryParse(sxx.group(1)!);
      episode = int.tryParse(sxx.group(2)!);
    } else {
      final cse = _cnSeasonEpisode.firstMatch(original);
      if (cse != null) {
        season = int.tryParse(cse.group(1)!);
        episode = int.tryParse(cse.group(2)!);
      } else {
        final ep = _episodeOnly.firstMatch(original);
        if (ep != null) {
          episode = int.tryParse(ep.group(1) ?? ep.group(2) ?? '');
        }
        final sn = _seasonOnly.firstMatch(original);
        if (sn != null) season = int.tryParse(sn.group(1) ?? sn.group(2) ?? '');
      }
    }

    // 去掉季集号片段，再去掉清晰度标签，最后去掉插进中文之间的符号。
    var text = original
        .replaceAll(_sxxexx, ' ')
        .replaceAll(_cnSeasonEpisode, ' ')
        .replaceAll(_episodeOnly, ' ')
        .replaceAll(_seasonOnly, ' ')
        .replaceAll(_qualityTag, ' ');
    text = _stripInsertedSymbols(text);
    final name = _collapse(text);

    return CleanedTitle(
      original: original,
      name: name,
      display: _compose(name, season, episode),
      season: season,
      episode: episode,
    );
  }

  /// 资源大小 token，如 `[2.02GB]` / `1.57 GB`。
  static final RegExp _sizeToken = RegExp(
    r'[\[【（(]?\s*(\d+(?:\.\d+)?)\s*(GB|MB|KB)\s*[\]】）)]?',
    caseSensitive: false,
  );

  /// 从原始文件名取出资源大小，规范成 `2.02GB`；没有则返回 null。
  static String? extractSize(String raw) {
    final m = _sizeToken.firstMatch(raw);
    if (m == null) return null;
    return '${m.group(1)}${m.group(2)!.toUpperCase()}';
  }

  static final RegExp _fileNameExt = RegExp(
    r'\.(?:mp4|mkv|avi|mov|ts|rmvb|flv|wmv|m4v)\b',
    caseSensitive: false,
  );
  static final RegExp _hasCjk = RegExp(r'[\u4e00-\u9fff]');
  static final RegExp _hasLatin = RegExp(r'[A-Za-z]');

  /// 原始集名是否网盘文件名式：带 SxxExx / 体积 / 扩展名，或纯拉丁串。
  /// 这类名字里的「片名」只是拼音缩写或噪声，整理后要用详情页标题替换。
  static bool looksLikeFileName(String raw) {
    if (_sizeToken.hasMatch(raw)) return true;
    if (_sxxexx.hasMatch(raw)) return true;
    if (_fileNameExt.hasMatch(raw)) return true;
    return !_hasCjk.hasMatch(raw) && _hasLatin.allMatches(raw).length >= 6;
  }

  /// 集名净化：认出季集号并按 [onlyEpisodeNumber] 决定展示形态。
  /// 认不出集号时按 [index]（从 0 起）顺序对应，输出「第 N 集」。
  ///
  /// [raw] 是网盘文件名时（如 `Liao.Zhai.2026.S01E01... [2.02GB]`），片名只是
  /// 拼音/噪声，详情页标题已有剧名，整理后只留规范季集号；[keepSize] 为真时
  /// 再把源文件名里的体积附在末尾（`S01E01 [2.02GB]`）。
  static String cleanEpisode(
    String raw, {
    required int index,
    bool onlyEpisodeNumber = false,
    bool keepSize = false,
  }) {
    final parsed = parse(raw);
    final ep = parsed.episode ?? index + 1;
    if (onlyEpisodeNumber) return '第$ep集';
    if (looksLikeFileName(raw)) {
      final tail = parsed.episode == null
          ? '第$ep集'
          : _compose('', parsed.season, ep);
      final size = keepSize ? extractSize(raw) : null;
      return size == null ? tail : '$tail [$size]';
    }
    if (parsed.episode == null) {
      // 原标题没有集号：去掉噪声后按列表顺序补一个集号。
      final name = parsed.name;
      return name.isEmpty ? '第$ep集' : '$name 第$ep集';
    }
    // 认出集号：保留规范季集号形态（S01E03），片名为空时 _compose 会只留季集号。
    return _compose(parsed.name, parsed.season, ep);
  }

  /// 拼回片名 + 规范季集号。无季号时用中文「第N集」，有季号时用 SxxExx。
  static String _compose(
    String name,
    int? season,
    int? episode, {
    String fallback = '',
  }) {
    if (episode == null) return name;
    final tail = season == null
        ? '第$episode集'
        : 'S${season.toString().padLeft(2, '0')}E${episode.toString().padLeft(2, '0')}';
    if (name.isEmpty) return fallback.isNotEmpty ? fallback : tail;
    return '$name $tail';
  }

  /// 去掉被插进中文之间的孤立符号与空格。
  /// 保留片名中真实存在的英文/数字/词间空格（如 "The Last of Us"）与连字符。
  static String _stripInsertedSymbols(String text) {
    // 明确的噪声符号一律去掉；连字符/点/下划线在英文里合法，不动。
    var out = text.replaceAll(RegExp(r'[%*#|^~·•◆◇★☆\\/]'), '');
    const cjk = '[\\u4e00-\\u9fff]';
    // 中文之间的插入空格（躲审核常写成「生 活 大 爆 炸」）。
    out = out.replaceAll(RegExp('(?<=$cjk)\\s+(?=$cjk)'), '');
    // 中文与数字之间的插入空格。
    out = out.replaceAll(RegExp('(?<=$cjk)\\s+(?=\\d)'), '');
    out = out.replaceAll(RegExp('(?<=\\d)\\s+(?=$cjk)'), '');
    return out;
  }

  static String _collapse(String text) =>
      text.replaceAll(RegExp(r'\s+'), ' ').trim();
}
