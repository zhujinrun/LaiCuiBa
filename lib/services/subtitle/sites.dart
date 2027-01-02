import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../source_import.dart' show appDataDirectory;

/// 一个用户自己配的字幕网站。URL 模板支持 `{query}` 占位符；不写占位符时
/// 关键词作为 `q` 查询参数附上。`headers` 可给自建 / 代理 JSON 接口带认证头。
/// 配置只保存在本机。
class SubtitleSite {
  const SubtitleSite({
    required this.id,
    required this.name,
    required this.urlTemplate,
    this.headers = const {},
  });

  final String id;
  final String name;
  final String urlTemplate;
  final Map<String, String> headers;

  Uri uriFor(String query) {
    final encoded = Uri.encodeComponent(query);
    final raw = urlTemplate.contains('{query}')
        ? urlTemplate.replaceAll('{query}', encoded)
        : '$urlTemplate${urlTemplate.contains('?') ? '&' : '?'}q=$encoded';
    return Uri.parse(raw);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'urlTemplate': urlTemplate,
    'headers': headers,
  };

  factory SubtitleSite.fromJson(Map<String, dynamic> json) => SubtitleSite(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    urlTemplate: json['urlTemplate'] as String? ?? '',
    headers: (json['headers'] as Map?)?.map(
          (key, value) => MapEntry('$key', '$value'),
        ) ??
        const {},
  );
}

class SubtitleHit {
  const SubtitleHit({
    required this.title,
    required this.url,
    this.language = '',
    this.format = 'srt',
    this.assrtId,
    this.subhdId,
    this.opensubFileId,
  });

  final String title;
  final String url;
  final String language;
  final String format;

  /// 射手网（ASSRT）的字幕 id；非空表示这条命中走 [AssrtSubtitleService]
  /// 的下载链路（下载地址要现取，一次性有效），而不是通用 GET。
  final int? assrtId;

  /// SubHD 的字幕包代号（详情页 /a/{code} 的 code，字母数字，不是纯数字）。
  /// 非空表示走 [SubhdService] 的下载链路（prepare → down 页 → api/sub/down）。
  final String? subhdId;

  /// OpenSubtitles 的 file_id。非空表示走 [OpenSubtitlesService] 的下载链路
  /// （POST /api/v1/download 换取一次性 link）。
  final int? opensubFileId;
}

/// 字幕网站搜索与下载。响应认两种常见形状：顶层数组，或 `{results:[...]}` /
/// `{subtitles:[...]}` / `{data:[...]}`；字段按原版常见命名做兼容。
class SubtitleSiteService {
  SubtitleSiteService._();

  static Directory? directoryOverride;

  static Directory directory() {
    final dir = Directory(
      p.join((directoryOverride ?? appDataDirectory()).path, 'subtitles'),
    );
    if (!dir.existsSync()) dir.createSync(recursive: true);
    return dir;
  }

  static Future<List<SubtitleHit>> search(
    SubtitleSite site,
    String query,
  ) async {
    if (query.trim().isEmpty) return const [];
    final bytes = await _get(
      site.uriFor(query),
      maxBytes: 4 * 1024 * 1024,
      headers: site.headers,
    );
    Object decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } on Object {
      throw const FormatException('字幕网站返回的不是可识别的 JSON');
    }
    final list = decoded is List
        ? decoded
        : decoded is Map
            ? decoded['results'] ?? decoded['subtitles'] ?? decoded['data']
            : null;
    if (list is! List) return const [];
    final hits = <SubtitleHit>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final url = '${raw['url'] ?? raw['link'] ?? raw['download'] ?? ''}';
      if (!url.startsWith('http://') && !url.startsWith('https://')) continue;
      hits.add(
        SubtitleHit(
          title: '${raw['title'] ?? raw['name'] ?? raw['fileName'] ?? '未命名字幕'}',
          url: url,
          language: '${raw['language'] ?? raw['lang'] ?? ''}',
          format: _formatOf('${raw['format'] ?? raw['ext'] ?? ''}', url),
        ),
      );
    }
    return hits;
  }

  static Future<File> download(
    SubtitleHit hit, {
    Map<String, String>? headers,
  }) async {
    final bytes = await _get(
      Uri.parse(hit.url),
      maxBytes: 5 * 1024 * 1024,
      headers: headers,
    );
    final name = '${md5.convert(bytes).toString()}.${hit.format}';
    final file = File(p.join(directory().path, name));
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// HttpClient 自行管理的逐跳头不允许手工设置。
  static const _forbiddenHeaders = {
    'host',
    'content-length',
    'transfer-encoding',
    'connection',
  };

  static Future<List<int>> _get(
    Uri uri, {
    required int maxBytes,
    Map<String, String>? headers,
  }) async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.getUrl(uri);
      request.headers.set('accept', 'application/json, text/plain, */*');
      if (headers != null) {
        for (final entry in headers.entries) {
          final key = entry.key.trim();
          if (key.isEmpty || _forbiddenHeaders.contains(key.toLowerCase())) {
            continue;
          }
          try {
            request.headers.set(key, entry.value);
          } on Object {
            // 忽略非法头名/头值，不让一条错误配置阻断整个搜索。
          }
        }
      }
      final response = await request.close().timeout(const Duration(seconds: 20));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw FormatException('字幕网站返回 HTTP ${response.statusCode}');
      }
      final bytes = <int>[];
      await for (final chunk in response) {
        bytes.addAll(chunk);
        if (bytes.length > maxBytes) throw const FormatException('字幕文件过大');
      }
      return bytes;
    } on FormatException {
      rethrow;
    } on Object catch (error) {
      throw FormatException('字幕网站打不开：$error');
    } finally {
      client.close();
    }
  }

  static String _formatOf(String declared, String url) {
    final fromDeclared = declared.toLowerCase().replaceAll('.', '');
    if (fromDeclared == 'srt' ||
        fromDeclared == 'ass' ||
        fromDeclared == 'vtt') {
      return fromDeclared;
    }
    final ext = p.extension(Uri.parse(url).path).toLowerCase().replaceAll('.', '');
    return ext == 'ass' || ext == 'vtt' ? ext : 'srt';
  }

  /// 供 [AssrtSubtitleService] 复用的取字节的入口（_get 是私有的）。
  static Future<List<int>> getBytes(
    Uri uri, {
    int maxBytes = 4 * 1024 * 1024,
    Map<String, String>? headers,
  }) => _get(uri, maxBytes: maxBytes, headers: headers);
}

/// 射手网（伪）assrt.net 的官方 API 适配器。
///
/// 个人使用免费，配额 20 次/分钟（按 token+IP 共享）；Token 在
/// 设置 > 账号管理 > 字幕网站 里填写。搜索与下载各消耗一次配额；下载地址
/// 由 /v1/sub/detail 现取——官方声明一次性有效，因此绝不缓存。
abstract final class AssrtSubtitleService {
  AssrtSubtitleService._();

  /// 测试可指向本地假服务器；生产为 null。
  static String? baseUrlOverride;

  static String get _base => baseUrlOverride ?? 'https://api.assrt.net';

  /// /v1/sub/search：返回结果不含下载地址，只有字幕 id；下载要再调
  /// /v1/sub/detail。命中按官方 subs 结构映射：native_name → 标题、
  /// lang.desc → 语言、subtype → 格式。
  static Future<List<SubtitleHit>> search({
    required String token,
    required String query,
  }) async {
    final uri = Uri.parse(
      '$_base/v1/sub/search?token=${Uri.encodeComponent(token)}'
      '&q=${Uri.encodeComponent(query)}&cnt=15',
    );
    final bytes = await SubtitleSiteService.getBytes(uri);
    Object decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } on Object {
      throw const FormatException('射手网返回的不是可识别的 JSON');
    }
    if (decoded is! Map) {
      throw const FormatException('射手网返回的不是可识别的 JSON');
    }
    final status = decoded['status'];
    if (status is int && status != 0) {
      throw FormatException(_statusMessage(status));
    }
    final sub = decoded['sub'];
    final list = sub is Map ? sub['subs'] : null;
    if (list is! List) return const [];
    final hits = <SubtitleHit>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final id = raw['id'] is int
          ? raw['id'] as int
          : int.tryParse('${raw['id']}');
      if (id == null) continue;
      final lang = raw['lang'];
      hits.add(
        SubtitleHit(
          title: '${raw['native_name'] ?? raw['videoname'] ?? '未命名字幕'}',
          url: '$_base/sub/$id.html',
          language: lang is Map ? '${lang['desc'] ?? ''}' : '',
          format: _formatOfSubtype('${raw['subtype'] ?? ''}'),
          assrtId: id,
        ),
      );
    }
    return hits;
  }

  /// /v1/sub/detail 换取一次性下载地址，再取文件落盘。文件名来自详情
  /// （可能是 zip/rar 压缩包，上层字幕挂载已支持解包），不是通用命中
  /// 那样按声明的字幕格式命名。
  static Future<File> download(SubtitleHit hit, {required String token}) async {
    final id = hit.assrtId;
    if (id == null) {
      throw const FormatException('不是射手网的字幕条目');
    }
    final detailUri = Uri.parse(
      '$_base/v1/sub/detail?token=${Uri.encodeComponent(token)}&id=$id',
    );
    final bytes = await SubtitleSiteService.getBytes(detailUri);
    Object decoded;
    try {
      decoded = jsonDecode(utf8.decode(bytes));
    } on Object {
      throw const FormatException('射手网返回的不是可识别的 JSON');
    }
    final sub = decoded is Map ? decoded['sub'] : null;
    final list = sub is Map ? sub['subs'] : null;
    final entry = list is List && list.isNotEmpty ? list.first : null;
    final url = entry is Map ? '${entry['url'] ?? ''}' : '';
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      throw const FormatException('射手网没有返回可用的下载地址');
    }
    final filename = entry is Map ? '${entry['filename'] ?? ''}' : '';
    final fileBytes = await SubtitleSiteService.getBytes(
      Uri.parse(url),
      maxBytes: 64 * 1024 * 1024,
    );
    final name =
        '${md5.convert(fileBytes).toString()}'
        '${p.extension(filename).isEmpty ? '.${hit.format}' : p.extension(filename)}';
    final file = File(p.join(SubtitleSiteService.directory().path, name));
    await file.writeAsBytes(fileBytes, flush: true);
    return file;
  }

  /// 官方文档列出的错误码逐个映射成用户能行动的提示；未列出的给原样码。
  static String _statusMessage(int status) {
    switch (status) {
      case 1:
        return '射手网账号不存在';
      case 101:
        return '搜索关键词至少 3 个字符';
      case 20001:
        return '射手网 Token 无效，到 设置 > 账号管理 > 字幕网站 重新复制';
      case 20900:
        return '射手网没有这个字幕';
      case 30900:
        return '射手网 API 配额超限（20 次/分钟），稍后再试';
      case 30000:
      case 30001:
      case 30002:
      case 30300:
        return '射手网服务器暂时不可用，稍后再试';
      default:
        return '射手网返回错误码 $status';
    }
  }

  /// subtype 是「Subrip(srt)」「VobSub」这类官方命名。
  static String _formatOfSubtype(String subtype) {
    final text = subtype.toLowerCase();
    if (text.contains('srt') || text.contains('subrip')) return 'srt';
    if (text.contains('ass')) return 'ass';
    if (text.contains('ssa')) return 'ssa';
    if (text.contains('vobsub') || text.contains('sub/idx')) return 'sub';
    if (text.contains('sup') || text.contains('pgs')) return 'sup';
    if (text.contains('vtt')) return 'vtt';
    return 'srt';
  }
}

/// SubHD（subhd.tv）站内接口适配器，对齐原版 SubHdProvider 的链路。
///
/// SubHD 没有官方 API，原版走的就是站内接口：
/// 搜索是抓 `/search/{词}` 的结果页，下载是
/// `POST /api/sub/prepare-download` → `GET /down/{code}` →
/// `POST /api/sub/down` 换取文件地址。整条链需要同一组会话 Cookie，
/// 所以这里自带一个只活在一次下载里的简易 Cookie 罐。
///
/// 站点有风控（Cloudflare、公众号验证、人机验证、每日限额），命中时按
/// 服务端返回如实转述，不让"没弹幕"式的沉默掩盖真实原因。
abstract final class SubhdService {
  SubhdService._();

  /// 测试可指向本地假服务器；生产为 null。
  static String? baseUrlOverride;

  static String get _base => baseUrlOverride ?? 'https://subhd.tv';

  static const _ua =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36';

  /// 搜索：抓结果页 HTML，解析每个字幕包卡片。
  /// 查询只用片名（季/集在 SubHD 是标题的一部分，硬拼会搜偏）。
  static Future<List<SubtitleHit>> search(String query) async {
    if (query.trim().isEmpty) return const [];
    final uri = Uri.parse('$_base/search/${Uri.encodeComponent(query)}');
    final String html;
    try {
      html = utf8.decode(
        await SubtitleSiteService.getBytes(uri, headers: {'user-agent': _ua}),
      );
    } on FormatException catch (error) {
      throw FormatException('SubHD 搜索失败：${error.message}');
    }
    final hits = _parseSearch(html);
    // 结果页被 Cloudflare 质询页顶掉时，解析自然是 0 条；只说「没有找到」
    // 会掩盖真实原因，这里照下载侧的做法把风控如实说出来。
    if (hits.isEmpty && _looksLikeChallenge(html)) {
      throw const FormatException(
        'SubHD 要求人机验证：在浏览器打开 subhd.tv 过一次验证后再试，'
        '或改用其他字幕站',
      );
    }
    return hits;
  }

  /// 搜索页每个字幕包是一张 `bg-white shadow-sm rounded-3 mb-4` 卡片，
  /// 卡内有指向详情页 `/a/{code}` 的链接、`view-text` 里的完整标题、
  /// 语言徽章（`p-1 fw-bold`）与格式徽章（`p-1 text-secondary`）。
  /// 侧栏（热门影片）不用 /a/ 链接，不会混进卡片分块。
  static List<SubtitleHit> _parseSearch(String html) {
    const cardMarker = '<div class="bg-white shadow-sm rounded-3 mb-4">';
    final chunks = html.split(cardMarker);
    final hits = <SubtitleHit>[];
    for (var i = 1; i < chunks.length; i++) {
      final chunk = chunks[i];
      final code = RegExp(r'''href=['"]/a/([A-Za-z0-9]+)['"]''')
          .firstMatch(chunk)
          ?.group(1);
      if (code == null) continue;
      var title =
          RegExp(r'view-text[^>]*>\s*<a[^>]*>([\s\S]*?)</a>')
              .firstMatch(chunk)
              ?.group(1);
      title = title == null ? null : _stripTags(title).trim();
      if (title == null || title.isEmpty) title = 'SubHD 字幕包 $code';
      final languages = RegExp(r'class="p-1 fw-bold">([^<]{1,12})<')
          .allMatches(chunk)
          .map((m) => m.group(1)!.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      final format = RegExp(r'class="p-1 text-secondary">([A-Za-z]{2,5})<')
              .firstMatch(chunk)
              ?.group(1) ??
          '';
      hits.add(
        SubtitleHit(
          title: title,
          url: '$_base/a/$code',
          language: languages.join(' '),
          format: _formatOfExt(format),
          subhdId: code,
        ),
      );
    }
    return hits;
  }

  /// 下载：走完站点的完整链路。
  ///
  /// 1. `GET /a/{code}` 建立会话（风控认这组 Cookie）；
  /// 2. `POST /api/sub/prepare-download`（JSON `{sid}`）；
  /// 3. `GET /down/{code}`（站点在此校验会话，页面里的 JS 才是真正取文件的一步）；
  /// 4. `POST /api/sub/down`（JSON `{sid, turnstileToken, timeZone}`），
  ///    `success+pass` 时拿 `url` 去取文件。
  static Future<File> download(SubtitleHit hit) async {
    final code = hit.subhdId;
    if (code == null || code.isEmpty) {
      throw const FormatException('不是 SubHD 的字幕条目');
    }
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    final cookies = <String, String>{};
    try {
      await _send(
        client,
        'GET',
        Uri.parse('$_base/a/$code'),
        cookies: cookies,
        maxBytes: 4 * 1024 * 1024,
      );
      final prepared = _decodeJson(
        await _send(
          client,
          'POST',
          Uri.parse('$_base/api/sub/prepare-download'),
          cookies: cookies,
          referer: '$_base/a/$code',
          body: '{"sid":"$code"}',
          maxBytes: 1024 * 1024,
        ),
      );
      if (prepared['success'] != true) {
        throw FormatException(
          'SubHD 拒绝了下载准备：${_msgOf(prepared) ?? '请稍后再试'}',
        );
      }
      // /down/{code} 页面本身拿回来只为保持会话状态；取文件靠下一步的 API。
      await _send(
        client,
        'GET',
        Uri.parse('$_base/down/$code'),
        cookies: cookies,
        referer: '$_base/a/$code',
        maxBytes: 4 * 1024 * 1024,
      );
      final result = _decodeJson(
        await _send(
          client,
          'POST',
          Uri.parse('$_base/api/sub/down'),
          cookies: cookies,
          referer: '$_base/down/$code',
          body:
              '{"sid":"$code","turnstileToken":"","timeZone":"Asia/Shanghai"}',
          maxBytes: 1024 * 1024,
        ),
      );
      if (result['dailyLimitReached'] == true) {
        throw FormatException(
          'SubHD 今日下载次数已用完：${_msgOf(result) ?? '明天再试'}',
        );
      }
      if (result['wechatRequired'] == true) {
        throw const FormatException(
          'SubHD 要求先到它的公众号发送页面上的数字完成验证：去 subhd.tv '
          '网页端完成一次验证后再试，或改用其他字幕站',
        );
      }
      if (result['turnstileRequired'] == true) {
        throw const FormatException(
          'SubHD 要求人机验证后才能下载：在网页端过一次验证再试，'
          '或改用其他字幕站',
        );
      }
      if (result['success'] != true) {
        throw FormatException('SubHD 拒绝了下载：${_msgOf(result) ?? '请稍后再试'}');
      }
      var fileUrl = '${result['url'] ?? ''}'.trim();
      if (fileUrl.isEmpty) {
        throw const FormatException('SubHD 没有返回可用的下载地址');
      }
      if (fileUrl.startsWith('/')) fileUrl = '$_base$fileUrl';
      final fileBytes = await SubtitleSiteService.getBytes(
        Uri.parse(fileUrl),
        maxBytes: 64 * 1024 * 1024,
      );
      if (_looksLikeHtml(fileBytes)) {
        throw const FormatException('网站返回的是网页而不是字幕，可能需要验证，稍后再试');
      }
      final name =
          '${md5.convert(fileBytes).toString()}${_extOf(fileUrl, fallback: 'zip')}';
      final file = File(p.join(SubtitleSiteService.directory().path, name));
      await file.writeAsBytes(fileBytes, flush: true);
      return file;
    } on FormatException {
      rethrow;
    } on Object catch (error) {
      throw FormatException('SubHD 打不开：$error');
    } finally {
      client.close();
    }
  }

  /// 一条请求共用的小助手：带 UA、Accept-Language、Referer 与 Cookie 罐，
  /// 响应的 Set-Cookie 回写进罐里，非 2xx 抛出带状态码的 FormatException。
  static Future<List<int>> _send(
    HttpClient client,
    String method,
    Uri uri, {
    required Map<String, String> cookies,
    String? body,
    String? referer,
    required int maxBytes,
  }) async {
    final request = await client.openUrl(method, uri).timeout(
          const Duration(seconds: 15),
        );
    request.headers.set(HttpHeaders.userAgentHeader, _ua);
    request.headers.set(HttpHeaders.acceptLanguageHeader, 'zh-CN,zh;q=0.9');
    if (referer != null) request.headers.set(HttpHeaders.refererHeader, referer);
    if (cookies.isNotEmpty) {
      request.headers.set(
        HttpHeaders.cookieHeader,
        cookies.entries.map((e) => '${e.key}=${e.value}').join('; '),
      );
    }
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(body);
    }
    final response = await request.close().timeout(
          const Duration(seconds: 25),
        );
    for (final cookie in response.cookies) {
      final value = cookie.value;
      if (cookie.name.isNotEmpty && value.isNotEmpty) {
        cookies[cookie.name] = value;
      }
    }
    final bytes = await _readCapped(response, maxBytes);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final extra = response.statusCode == 403
          ? '（可能被人机验证拦截，稍后再试）'
          : '';
      throw FormatException('SubHD 返回 HTTP ${response.statusCode}$extra');
    }
    return bytes;
  }

  static Map<dynamic, dynamic> _decodeJson(List<int> bytes) {
    try {
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is Map) return decoded;
    } on FormatException {
      rethrow;
    } on Object {
      // 落到下面的统一报错。
    }
    throw const FormatException('SubHD 返回的不是可识别的 JSON');
  }

  static String? _msgOf(Object? json) =>
      json is Map && json['msg'] is String ? json['msg'] as String : null;

  static Future<List<int>> _readCapped(HttpClientResponse response, int max) async {
    final bytes = <int>[];
    await for (final chunk in response) {
      bytes.addAll(chunk);
      if (bytes.length > max) throw const FormatException('响应内容过大');
    }
    return bytes;
  }

  static bool _looksLikeHtml(List<int> bytes) {
    final head = utf8
        .decode(bytes.take(64).toList(), allowMalformed: true)
        .trimLeft()
        .toLowerCase();
    return head.startsWith('<!doctype') || head.startsWith('<html');
  }

  /// Cloudflare 质询页的几个稳定标记（标题「Just a moment…」与脚本路径）。
  static bool _looksLikeChallenge(String html) =>
      html.contains('Just a moment') ||
      html.contains('challenge-platform') ||
      html.contains('cf-chl');

  static String _stripTags(String html) =>
      html.replaceAll(RegExp(r'<[^>]+>'), ' ').trim();

  /// 只认常见的字幕/压缩包扩展名；其余一律当 zip 包。
  static String _formatOfExt(String ext) {
    final lower = ext.toLowerCase();
    const known = {'srt', 'ass', 'ssa', 'vtt', 'sub', 'sup', 'zip', 'rar'};
    return known.contains(lower) ? lower : 'zip';
  }

  static String _extOf(String url, {required String fallback}) {
    final path = Uri.tryParse(url)?.path ?? url;
    final ext = p.extension(path).toLowerCase().replaceAll('.', '');
    return ext.isEmpty ? '.$fallback' : '.$ext';
  }
}

/// 从片名猜季号，搜字幕时用：OpenSubtitles 的 season 参数与「词拼 S/E」都
/// 吃这个值。标题里写明季的就取那个季，写不出就按 1（电影和第一季 alike）。
/// 认「第N季」（含中文数字）、「Season N」、「S01」三种写法；连播/电影
/// 标题里没有季字样，返回 1 不影响结果。
int guessSeason(String title) {
  final text = title.trim();
  if (text.isEmpty) return 1;
  final cn = RegExp(r'第\s*([0-9一二三四五六七八九十]+)\s*季').firstMatch(text);
  if (cn != null) {
    final n = _chineseNumber(cn.group(1)!);
    if (n != null && n > 0) return n;
  }
  final en = RegExp(
    r'Season\s*0*(\d{1,2})(?![A-Za-z0-9])',
    caseSensitive: false,
  ).firstMatch(text);
  if (en != null) {
    final n = int.tryParse(en.group(1)!);
    if (n != null && n > 0) return n;
  }
  // S01 / S2：S 前不能是字母数字（避开「S.H.I.E.L.D」这类缩写），S 后
  // 紧跟数字才算。
  final s = RegExp(
    r'(?:^|[^A-Za-z0-9])S0*(\d{1,2})(?![A-Za-z0-9])',
    caseSensitive: false,
  ).firstMatch(text);
  if (s != null) {
    final n = int.tryParse(s.group(1)!);
    if (n != null && n > 0) return n;
  }
  return 1;
}

/// 「二」「十二」「二十三」这类中文数字；阿拉伯数字直接 parse。
int? _chineseNumber(String raw) {
  final n = int.tryParse(raw);
  if (n != null) return n;
  const digits = <String, int>{
    '一': 1, '二': 2, '三': 3, '四': 4, '五': 5,
    '六': 6, '七': 7, '八': 8, '九': 9,
  };
  if (raw == '十') return 10;
  final shi = raw.indexOf('十');
  if (shi < 0) return digits[raw];
  final head = shi == 0 ? 1 : digits[raw.substring(0, shi)];
  final tail = shi == raw.length - 1 ? 0 : digits[raw.substring(shi + 1)];
  if (head == null || tail == null) return null;
  return head * 10 + tail;
}

/// OpenSubtitles.com 官方 API 适配器，对齐原版 OpenSubtitlesProvider。
///
/// 搜索与下载都只需 `Api-Key`（opensubtitles.com 个人资料 → API Consumers
/// 生成），`/login` 换用户令牌的链路没接：搜索/下载不是用户专属操作，凭据
/// 里保留的账号密码暂时用不上。免费账号每 24 小时约 20 次下载配额，超出时
/// 服务端回 406/429，映射成人话。
abstract final class OpenSubtitlesService {
  OpenSubtitlesService._();

  /// 测试可指向本地假服务器；生产为 null。
  static String? baseUrlOverride;

  static String get _base => baseUrlOverride ?? 'https://api.opensubtitles.com';

  static const _ua = 'LaiCuiBa (subtitle search client)';

  /// 搜索：`GET /api/v1/subtitles`。query 只放片名，季/集用独立参数传，
  /// 比把「S1 E2」拼进关键词更容易命中剧集。
  static Future<List<SubtitleHit>> search({
    required String apiKey,
    required String query,
    int? season,
    int? episode,
  }) async {
    if (query.trim().isEmpty || apiKey.trim().isEmpty) return const [];
    final uri = Uri.parse('$_base/api/v1/subtitles').replace(
      queryParameters: {
        'query': query,
        if (season != null && season > 0) 'season': '$season',
        if (episode != null && episode > 0) 'episode': '$episode',
      },
    );
    final bytes = await _send(uri, apiKey, maxBytes: 8 * 1024 * 1024);
    final decoded = _decodeJson(bytes);
    final list = decoded is Map ? decoded['data'] : null;
    if (list is! List) return const [];
    final hits = <SubtitleHit>[];
    for (final raw in list) {
      if (raw is! Map) continue;
      final attributes = raw['attributes'];
      if (attributes is! Map) continue;
      final files = attributes['files'];
      if (files is! List || files.isEmpty) continue;
      final feature = attributes['feature_details'];
      final baseTitle = '${attributes['release'] ?? ''}'.trim().isNotEmpty
          ? '${attributes['release']}'
          : feature is Map
              ? '${feature['title'] ?? '未命名字幕'}'
              : '未命名字幕';
      final language = '${attributes['language'] ?? ''}';
      for (final file in files) {
        if (file is! Map) continue;
        final fileId = file['file_id'] is int
            ? file['file_id'] as int
            : int.tryParse('${file['file_id']}');
        if (fileId == null) continue;
        final fileName = '${file['file_name'] ?? ''}';
        final title = files.length > 1
            ? '$baseTitle · ${fileName.isEmpty ? fileId : fileName}'
            : baseTitle;
        hits.add(
          SubtitleHit(
            title: title,
            url: '${attributes['url'] ?? _base}',
            language: language,
            format: _formatOfExt(
              p.extension(fileName).toLowerCase().replaceAll('.', ''),
            ),
            opensubFileId: fileId,
          ),
        );
      }
    }
    return hits;
  }

  /// 下载：`POST /api/v1/download` 用 file_id 换取一次性 link，再取文件落盘。
  static Future<File> download(SubtitleHit hit, {required String apiKey}) async {
    final fileId = hit.opensubFileId;
    if (fileId == null) {
      throw const FormatException('不是 OpenSubtitles 的字幕条目');
    }
    final bytes = await _send(
      Uri.parse('$_base/api/v1/download'),
      apiKey,
      body: jsonEncode({'file_id': fileId}),
      maxBytes: 1024 * 1024,
    );
    final decoded = _decodeJson(bytes);
    if (decoded is! Map) {
      throw const FormatException('OpenSubtitles 返回的不是可识别的 JSON');
    }
    final link = '${decoded['link'] ?? ''}'.trim();
    if (!link.startsWith('http://') && !link.startsWith('https://')) {
      throw const FormatException('OpenSubtitles 没有返回可用的下载地址');
    }
    final fileName = '${decoded['file_name'] ?? ''}';
    final fileBytes = await SubtitleSiteService.getBytes(
      Uri.parse(link),
      maxBytes: 64 * 1024 * 1024,
    );
    var ext = p.extension(fileName).toLowerCase().replaceAll('.', '');
    if (ext.isEmpty) {
      final pathExt = p.extension(Uri.parse(link).path).toLowerCase();
      ext = pathExt.replaceAll('.', '');
    }
    final name =
        '${md5.convert(fileBytes).toString()}${ext.isEmpty ? '.zip' : '.$ext'}';
    final file = File(p.join(SubtitleSiteService.directory().path, name));
    await file.writeAsBytes(fileBytes, flush: true);
    return file;
  }

  static Object _decodeJson(List<int> bytes) {
    try {
      return jsonDecode(utf8.decode(bytes));
    } on Object {
      throw const FormatException('OpenSubtitles 返回的不是可识别的 JSON');
    }
  }

  static Future<List<int>> _send(
    Uri uri,
    String apiKey, {
    String? body,
    required int maxBytes,
  }) async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.openUrl(body == null ? 'GET' : 'POST', uri)
          .timeout(const Duration(seconds: 20));
      request.headers.set(HttpHeaders.userAgentHeader, _ua);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set('Api-Key', apiKey);
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(body);
      }
      final response = await request.close().timeout(
            const Duration(seconds: 25),
          );
      final bytes = <int>[];
      await for (final chunk in response) {
        bytes.addAll(chunk);
        if (bytes.length > maxBytes) throw const FormatException('响应内容过大');
      }
      final status = response.statusCode;
      if (status == 401 || status == 403) {
        throw const FormatException(
          'OpenSubtitles 的 Api-Key 无效：到 设置 > 账号管理 > 字幕网站 重新复制',
        );
      }
      if (status == 406) {
        throw const FormatException(
          'OpenSubtitles 下载配额已用完（免费账号每 24 小时约 20 次）：明天再试或升级账号',
        );
      }
      if (status == 429) {
        throw const FormatException('OpenSubtitles 请求太频繁被限流：稍后再试');
      }
      if (status < 200 || status >= 300) {
        throw FormatException('OpenSubtitles 返回 HTTP $status');
      }
      return bytes;
    } on FormatException {
      rethrow;
    } on Object catch (error) {
      throw FormatException('OpenSubtitles 打不开：$error');
    } finally {
      client.close();
    }
  }

  /// 只认常见的字幕/压缩包扩展名；其余一律当 zip 包。
  static String _formatOfExt(String ext) {
    final lower = ext.toLowerCase();
    const known = {'srt', 'ass', 'ssa', 'vtt', 'sub', 'sup', 'zip', 'rar'};
    return known.contains(lower) ? lower : 'zip';
  }
}
