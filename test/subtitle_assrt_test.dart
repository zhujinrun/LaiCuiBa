import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:lai_cui_ba/services/subtitle/sites.dart';

void main() {
  // 本地假 ASSRT 服务器：实现 /v1/sub/search、/v1/sub/detail 与文件下载，
  // 响应形状与官方文档（assrt.net/api/doc）的示例保持一致。
  late HttpServer server;
  late String base;
  late Directory dir;
  Uri? lastSearchUri;
  Uri? lastDetailUri;

  setUp(() async {
    HttpOverrides.global = null;
    dir = Directory.systemTemp.createTempSync('lcb_assrt_');
    SubtitleSiteService.directoryOverride = dir;
    lastSearchUri = null;
    lastDetailUri = null;
    server = await HttpServer.bind('127.0.0.1', 0);
    base = 'http://127.0.0.1:${server.port}';
    AssrtSubtitleService.baseUrlOverride = base;
    server.listen((request) async {
      final token = request.uri.queryParameters['token'];
      if (request.uri.path == '/v1/sub/search') {
        lastSearchUri = request.uri;
        if (token != 'tok123') {
          request.response.write(
            jsonEncode({'status': 20001, 'error': 'invalid token'}),
          );
        } else {
          final q = request.uri.queryParameters['q'] ?? '';
          if (q.length < 3) {
            request.response.write(jsonEncode({'status': 101}));
          } else {
            request.response.write(
              jsonEncode({
                'status': 0,
                'sub': {
                  'result': 'succeed',
                  'action': 'search',
                  'subs': [
                    {
                      'id': 594897,
                      'native_name': '老大哥/Big Brother US S17E26',
                      'subtype': 'VobSub',
                      'lang': {'desc': '简 双语'},
                    },
                    {
                      'id': 594867,
                      'native_name': '老大哥/Big Brother US S17E24',
                      'subtype': 'Subrip(srt)',
                      'lang': {'desc': '韩 双语'},
                    },
                  ],
                },
              }),
            );
          }
        }
      } else if (request.uri.path == '/v1/sub/detail') {
        lastDetailUri = request.uri;
        if (token != 'tok123') {
          request.response.write(jsonEncode({'status': 20001}));
        } else {
          final id = request.uri.queryParameters['id'];
          request.response.write(
            jsonEncode({
              'status': 0,
              'sub': {
                'subs': [
                  {
                    'id': id,
                    'filename': '测试字幕.Big.Brother.S17E24.zip',
                    'url': '$base/file/$id/archive.zip?sig=one-time',
                  },
                ],
              },
            }),
          );
        }
      } else if (request.uri.path.startsWith('/file/')) {
        request.response.headers.contentType = ContentType.binary;
        request.response.add([0x50, 0x4b, 0x03, 0x04, 1, 2, 3, 4]);
      } else {
        request.response.statusCode = 404;
      }
      await request.response.close();
    });
  });

  tearDown(() async {
    await server.close();
    AssrtSubtitleService.baseUrlOverride = null;
    SubtitleSiteService.directoryOverride = null;
    dir.deleteSync(recursive: true);
  });

  test('搜索带上 token 与 q 参数，按官方 subs 结构映射各字段', () async {
    final hits = await AssrtSubtitleService.search(
      token: 'tok123',
      query: 'Big Brother S17E26',
    );
    expect(lastSearchUri?.queryParameters['token'], 'tok123');
    expect(lastSearchUri?.queryParameters['q'], 'Big Brother S17E26');
    expect(hits.length, 2);
    expect(hits[0].title, '老大哥/Big Brother US S17E26');
    expect(hits[0].language, '简 双语');
    expect(hits[0].format, 'sub');
    expect(hits[0].assrtId, 594897);
    expect(hits[0].url, '$base/sub/594897.html');
    expect(hits[1].format, 'srt');
    expect(hits[1].assrtId, 594867);
  });

  test('无效 token 的错误码映射成可行动的提示', () async {
    await expectLater(
      AssrtSubtitleService.search(token: 'bad', query: 'Big Brother'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('Token 无效'),
        ),
      ),
    );
  });

  test('关键词太短按官方 101 错误提示', () async {
    await expectLater(
      AssrtSubtitleService.search(token: 'tok123', query: 'ab'),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('至少 3 个字符'),
        ),
      ),
    );
  });

  test('下载走 detail 现取一次性地址，文件按详情文件名落盘', () async {
    final hits = await AssrtSubtitleService.search(
      token: 'tok123',
      query: 'Big Brother S17E24',
    );
    expect(lastDetailUri, isNull, reason: '搜索阶段不应消耗 detail 配额');
    final file = await AssrtSubtitleService.download(
      hits[1],
      token: 'tok123',
    );
    expect(lastDetailUri?.queryParameters['id'], '594867');
    expect(lastDetailUri?.queryParameters['token'], 'tok123');
    expect(file.existsSync(), isTrue);
    expect(file.path.endsWith('.zip'), isTrue, reason: '扩展名取自详情的 filename');
    expect(await file.readAsBytes(), [0x50, 0x4b, 0x03, 0x04, 1, 2, 3, 4]);
  });

  test('不是射手网的条目直接拒绝，不消耗 detail 配额', () async {
    const hit = SubtitleHit(title: 'x', url: 'https://a.example/x.srt');
    await expectLater(
      AssrtSubtitleService.download(hit, token: 'tok123'),
      throwsA(isA<FormatException>()),
    );
    expect(lastDetailUri, isNull);
  });
}
