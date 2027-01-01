import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/services/subtitle/sites.dart';

/// 本地假 SubHD 服务器：按真实站点的结构回放搜索页 HTML 与下载三跳
/// （prepare-download → /down 页 → /api/sub/down），再给一个文件端点。
void main() {
  late HttpServer server;
  late String base;
  late Directory dir;
  final cookiesSent = <String, String?>{};
  String? prepareBody;
  String? downBody;
  String downApiResponse = '{"success":true,"pass":true,"url":"__BASE__/pkg/demo.zip"}';
  int prepareStatus = 200;
  int fileStatus = 200;
  List<int> fileBytes = [0x50, 0x4b, 0x03, 0x04, 9, 8, 7];
  bool searchChallenge = false;

  String searchPage() => '''
<html><body><div class="container">
<div class="bg-white shadow-sm rounded-3 mb-4">
  <div class="row"><div class="col-lg-10">
    <div class="view-text text-secondary">
      <a href='/a/DemoCd01' class='link-dark' target="_blank">示例剧集[全12集]Demo Show S01 (2025) 简繁字幕 - Demo组</a>
    </div>
    <div class="text-truncate py-2 f11">
      <span class="rounded p-1 me-1 text-white" style="background-color:#00a3ff!important">官方字幕</span>
      <span class="p-1 fw-bold">简体</span><span class="p-1 fw-bold">繁体</span>
      <span class="p-1 text-secondary">SRT</span>
    </div>
  </div></div>
</div>
<div class="bg-white shadow-sm rounded-3 mb-4">
  <div class="row"><div class="col-lg-10">
    <div class="view-text text-secondary">
      <a href='/a/DemoCd02' class='link-dark' target="_blank">示例电影 Demo Movie (2024) 双语字幕</a>
    </div>
    <div class="text-truncate py-2 f11">
      <span class="p-1 fw-bold">双语</span>
      <span class="p-1 text-secondary">ASS</span>
    </div>
  </div></div>
</div>
</div></body></html>
''';

  setUp(() async {
    HttpOverrides.global = null;
    dir = Directory.systemTemp.createTempSync('lcb_subhd_');
    SubtitleSiteService.directoryOverride = dir;
    cookiesSent.clear();
    prepareBody = null;
    downBody = null;
    prepareStatus = 200;
    fileStatus = 200;
    fileBytes = [0x50, 0x4b, 0x03, 0x04, 9, 8, 7];
    searchChallenge = false;
    downApiResponse =
        '{"success":true,"pass":true,"url":"__BASE__/pkg/demo.zip"}';
    server = await HttpServer.bind('127.0.0.1', 0);
    base = 'http://127.0.0.1:${server.port}';
    SubhdService.baseUrlOverride = base;
    server.listen((request) async {
      final cookie = request.headers.value(HttpHeaders.cookieHeader);
      if (request.uri.path.startsWith('/search/')) {
        if (cookie != null) cookiesSent['search'] = cookie;
        request.response.headers.contentType = ContentType.html;
        request.response.write(
          searchChallenge
              ? '<html><head><title>Just a moment...</title></head>'
                  '<body><script src="/cdn-cgi/challenge-platform/h/b/orchestrate"></script></body></html>'
              : searchPage(),
        );
      } else if (request.uri.path.startsWith('/a/')) {
        request.response.headers.set('set-cookie', 'session=demo-session; Path=/');
        request.response.headers.contentType = ContentType.html;
        request.response.write('<html><body>detail</body></html>');
      } else if (request.uri.path == '/api/sub/prepare-download') {
        prepareBody = await utf8.decoder.bind(request).join();
        cookiesSent['prepare'] = cookie;
        request.response.statusCode = prepareStatus;
        request.response.write(
          jsonEncode({
            'success': prepareStatus == 200,
            'url': '/down/${jsonDecode(prepareBody!)['sid']}',
          }),
        );
      } else if (request.uri.path.startsWith('/down/')) {
        cookiesSent['downPage'] = cookie;
        request.response.headers.contentType = ContentType.html;
        request.response.write('<html><body>down page</body></html>');
      } else if (request.uri.path == '/api/sub/down') {
        downBody = await utf8.decoder.bind(request).join();
        request.response.write(
          downApiResponse.replaceAll('__BASE__', base),
        );
      } else if (request.uri.path.startsWith('/pkg/')) {
        request.response.statusCode = fileStatus;
        request.response.headers.contentType = ContentType.binary;
        request.response.add(fileBytes);
      } else if (request.uri.path.startsWith('/fake/')) {
        request.response.headers.contentType = ContentType.html;
        request.response.write('<html><body>not a subtitle</body></html>');
      } else {
        request.response.statusCode = 404;
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close();
    SubhdService.baseUrlOverride = null;
    SubtitleSiteService.directoryOverride = null;
    dir.deleteSync(recursive: true);
  });

  test('搜索抓结果页，按卡片映射字幕包代号、标题、语言与格式', () async {
    final hits = await SubhdService.search('示例剧集');
    expect(hits.length, 2);
    expect(hits[0].subhdId, 'DemoCd01');
    expect(hits[0].title, contains('Demo Show S01'));
    expect(hits[0].language, '简体 繁体');
    expect(hits[0].format, 'srt');
    expect(hits[0].url, '$base/a/DemoCd01');
    expect(hits[1].subhdId, 'DemoCd02');
    expect(hits[1].language, '双语');
    expect(hits[1].format, 'ass');
  });

  test('下载走完整三跳并带上会话 Cookie，文件按下载地址扩展名落盘', () async {
    final hits = await SubhdService.search('示例剧集');
    final file = await SubhdService.download(hits[0]);
    expect(jsonDecode(prepareBody!), {'sid': 'DemoCd01'});
    expect(jsonDecode(downBody!), {
      'sid': 'DemoCd01',
      'turnstileToken': '',
      'timeZone': 'Asia/Shanghai',
    });
    expect(cookiesSent['prepare'], contains('session=demo-session'),
        reason: '详情页拿到的 Cookie 要带到后续接口');
    expect(file.existsSync(), isTrue);
    expect(file.path.endsWith('.zip'), isTrue);
    expect(await file.readAsBytes(), fileBytes);
  });

  test('公众号验证被拦时报人话', () async {
    downApiResponse =
        '{"success":false,"pass":false,"url":null,"wechatRequired":true,'
        '"msg":"请先在公众号发送页面上的数字"}';
    final hits = await SubhdService.search('示例剧集');
    await expectLater(
      SubhdService.download(hits[0]),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('公众号'),
        ),
      ),
    );
  });

  test('人机验证被拦时报人话', () async {
    downApiResponse =
        '{"success":false,"pass":false,"url":null,"turnstileRequired":true}';
    final hits = await SubhdService.search('示例剧集');
    await expectLater(
      SubhdService.download(hits[0]),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('人机验证'),
        ),
      ),
    );
  });

  test('每日限额被拦时报人话', () async {
    downApiResponse =
        '{"dailyLimitReached":true,"msg":"今日下载次数已达上限","success":false}';
    final hits = await SubhdService.search('示例剧集');
    await expectLater(
      SubhdService.download(hits[0]),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('今日下载次数'),
        ),
      ),
    );
  });

  test('文件地址返回网页时按原版文案提示可能需要验证', () async {
    downApiResponse =
        '{"success":true,"pass":true,"url":"__BASE__/fake/page.html"}'
        .replaceAll('__BASE__', base);
    final hits = await SubhdService.search('示例剧集');
    await expectLater(
      SubhdService.download(hits[0]),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('网站返回的是网页而不是字幕'),
        ),
      ),
    );
  });

  test('prepare 被风控拒（403）时把状态码带进提示', () async {
    prepareStatus = 403;
    final hits = await SubhdService.search('示例剧集');
    await expectLater(
      SubhdService.download(hits[0]),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('403'),
        ),
      ),
    );
  });

  test('不是 SubHD 的条目直接拒绝，不发起任何请求', () async {
    const hit = SubtitleHit(title: 'x', url: 'https://a.example/x.srt');
    await expectLater(SubhdService.download(hit), throwsA(isA<FormatException>()));
    expect(prepareBody, isNull);
  });

  test('空关键词不发起搜索请求', () async {
    final hits = await SubhdService.search('   ');
    expect(hits, isEmpty);
  });

  test('搜索被 Cloudflare 质询页顶掉时报风控提示，而不是「没有找到」', () async {
    searchChallenge = true;
    await expectLater(
      SubhdService.search('示例剧集'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('人机验证'),
        ),
      ),
    );
  });

  group('guessSeason 从片名猜季号', () {
    test('认「第N季」含中文数字', () {
      expect(guessSeason('示例剧集 第二季'), 2);
      expect(guessSeason('示例剧集 第12季'), 12);
      expect(guessSeason('示例剧集 第二十三季'), 23);
    });
    test('认 Season N 与 S01，大小写不敏感', () {
      expect(guessSeason('Demo Show Season 3'), 3);
      expect(guessSeason('Demo Show season 03'), 3);
      expect(guessSeason('Demo Show S01 (2025)'), 1);
      expect(guessSeason('Demo Show s2'), 2);
    });
    test('不带季的标题（电影/第一季/连播）返回 1', () {
      expect(guessSeason('示例电影'), 1);
      expect(guessSeason(''), 1);
      expect(guessSeason('Demo Show (2025)'), 1);
    });
    test('避开 S.H.I.E.L.D 这类字母缩写误伤', () {
      expect(guessSeason('示例特工队 S.H.I.E.L.D'), 1);
      expect(guessSeason('4K SDR 示例'), 1);
    });
  });
}
