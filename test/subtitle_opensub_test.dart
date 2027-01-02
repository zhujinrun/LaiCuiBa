import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/services/subtitle/sites.dart';

/// 本地假 OpenSubtitles 服务器：官方 API 形状（/api/v1/subtitles 与
/// /api/v1/download），鉴权走 Api-Key 请求头。
void main() {
  late HttpServer server;
  late String base;
  late Directory dir;
  String? apiKeyHeader;
  String? downloadBody;
  int searchStatus = 200;
  int downloadStatus = 200;

  setUp(() async {
    HttpOverrides.global = null;
    dir = Directory.systemTemp.createTempSync('lcb_opensub_');
    SubtitleSiteService.directoryOverride = dir;
    apiKeyHeader = null;
    downloadBody = null;
    searchStatus = 200;
    downloadStatus = 200;
    server = await HttpServer.bind('127.0.0.1', 0);
    base = 'http://127.0.0.1:${server.port}';
    OpenSubtitlesService.baseUrlOverride = base;
    server.listen((request) async {
      apiKeyHeader = request.headers.value('Api-Key');
      if (request.uri.path == '/api/v1/subtitles') {
        request.response.statusCode = searchStatus;
        if (searchStatus != 200) {
          request.response.write(jsonEncode({'status': 401}));
        } else {
          request.response.write(
            jsonEncode({
              'data': [
                {
                  'id': 'demo-sub-1',
                  'attributes': {
                    'release': 'Demo.Show.S01E01.1080p.WEB-DL',
                    'language': 'zht',
                    'feature_details': {
                      'title': '示例剧集',
                      'season_number': 1,
                      'episode_number': 1,
                    },
                    'files': [
                      {'file_id': 111, 'file_name': 'demo.show.s01e01.cht.srt'},
                      {'file_id': 222, 'file_name': 'demo.show.s01e01.chs.srt'},
                    ],
                  },
                },
                {
                  'id': 'demo-sub-2',
                  'attributes': {
                    'release': '',
                    'language': 'chs',
                    'feature_details': {'title': '没有文件条目'},
                    'files': <Object>[],
                  },
                },
              ],
            }),
          );
        }
      } else if (request.uri.path == '/api/v1/download') {
        downloadBody = await utf8.decoder.bind(request).join();
        request.response.statusCode = downloadStatus;
        if (downloadStatus == 200) {
          request.response.write(
            jsonEncode({
              'link': '$base/dl/demo.zip?sig=one-time',
              'file_name': '示例字幕包.zip',
              'remaining': 18,
            }),
          );
        } else {
          request.response.write(jsonEncode({'status': downloadStatus}));
        }
      } else if (request.uri.path.startsWith('/dl/')) {
        request.response.headers.contentType = ContentType.binary;
        request.response.add([0x50, 0x4b, 0x03, 0x04, 1, 1, 2, 3]);
      } else {
        request.response.statusCode = 404;
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close();
    OpenSubtitlesService.baseUrlOverride = null;
    SubtitleSiteService.directoryOverride = null;
    dir.deleteSync(recursive: true);
  });

  test('搜索带 Api-Key 与 query/season/episode，按 files 逐个映射命中', () async {
    final hits = await OpenSubtitlesService.search(
      apiKey: 'demo-key',
      query: '示例剧集',
      season: 1,
      episode: 1,
    );
    expect(apiKeyHeader, 'demo-key');
    expect(hits.length, 2, reason: '没有 files 的条目不产出命中');
    expect(hits[0].opensubFileId, 111);
    expect(hits[0].title, 'Demo.Show.S01E01.1080p.WEB-DL · demo.show.s01e01.cht.srt');
    expect(hits[0].language, 'zht');
    expect(hits[0].format, 'srt');
    expect(hits[1].opensubFileId, 222);
    expect(hits[1].format, 'srt');
  });

  test('下载用 file_id 换 link，再取文件按返回文件名落盘', () async {
    final hits = await OpenSubtitlesService.search(
      apiKey: 'demo-key',
      query: '示例剧集',
      season: 1,
      episode: 1,
    );
    final file = await OpenSubtitlesService.download(hits[0], apiKey: 'demo-key');
    expect(jsonDecode(downloadBody!), {'file_id': 111});
    expect(file.existsSync(), isTrue);
    expect(file.path.endsWith('.zip'), isTrue);
    expect(await file.readAsBytes(), [0x50, 0x4b, 0x03, 0x04, 1, 1, 2, 3]);
  });

  test('Api-Key 无效（401）映射成重新复制的提示', () async {
    searchStatus = 401;
    await expectLater(
      OpenSubtitlesService.search(
        apiKey: 'bad-key',
        query: '示例剧集',
        season: 1,
        episode: 1,
      ),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('Api-Key 无效'),
        ),
      ),
    );
  });

  test('下载配额用完（406）映射成等待提示', () async {
    downloadStatus = 406;
    const hit = SubtitleHit(title: 'x', url: '', opensubFileId: 111);
    await expectLater(
      OpenSubtitlesService.download(hit, apiKey: 'demo-key'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('配额已用完'),
        ),
      ),
    );
  });

  test('限流（429）映射成稍后再试', () async {
    downloadStatus = 429;
    const hit = SubtitleHit(title: 'x', url: '', opensubFileId: 111);
    await expectLater(
      OpenSubtitlesService.download(hit, apiKey: 'demo-key'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('稍后再试'),
        ),
      ),
    );
  });

  test('不是 OpenSubtitles 的条目直接拒绝', () async {
    const hit = SubtitleHit(title: 'x', url: 'https://a.example/x.srt');
    await expectLater(
      OpenSubtitlesService.download(hit, apiKey: 'demo-key'),
      throwsA(isA<FormatException>()),
    );
    expect(downloadBody, isNull);
  });

  test('空 Api-Key 或空关键词不发起搜索', () async {
    expect(
      await OpenSubtitlesService.search(
        apiKey: '',
        query: '示例剧集',
        season: 1,
        episode: 1,
      ),
      isEmpty,
    );
    expect(
      await OpenSubtitlesService.search(
        apiKey: 'demo-key',
        query: '  ',
        season: 1,
        episode: 1,
      ),
      isEmpty,
    );
    expect(apiKeyHeader, isNull, reason: '不应发起任何请求');
  });
}
