import 'package:flutter_test/flutter_test.dart';
import 'package:lai_cui_ba/services/ai/title_cleaner.dart';

void main() {
  group('TitleCleaner.parse', () {
    test('去掉插进中文的符号与空格，认出季集号（原版示例）', () {
      final r = TitleCleaner.parse('生活%大 炸1季12');
      expect(r.name, '生活大炸');
      expect(r.season, 1);
      expect(r.episode, 12);
      expect(r.display, '生活大炸 S01E12');
    });

    test('SxxExx 格式', () {
      final r = TitleCleaner.parse('The Last of Us S02E05 1080p WEB-DL');
      expect(r.name, 'The Last of Us');
      expect(r.season, 2);
      expect(r.episode, 5);
      expect(r.display, 'The Last of Us S02E05');
    });

    test('第N季第M集中文格式', () {
      final r = TitleCleaner.parse('某某剧 第3季第12集 HDR 中字');
      expect(r.name, '某某剧');
      expect(r.season, 3);
      expect(r.episode, 12);
    });

    test('只要集号，没有季', () {
      final r = TitleCleaner.parse('第7集 4K');
      expect(r.season, isNull);
      expect(r.episode, 7);
      expect(r.name, isEmpty);
    });

    test('英文片名里的连字符与空格保留', () {
      final r = TitleCleaner.parse('Spider-Man: No Way Home');
      expect(r.name, 'Spider-Man: No Way Home');
      expect(r.episode, isNull);
    });

    test('空字符串', () {
      final r = TitleCleaner.parse('   ');
      expect(r.name, isEmpty);
      expect(r.display, isEmpty);
      expect(r.hasEpisode, isFalse);
    });
  });

  group('TitleCleaner.cleanEpisode', () {
    test('认出集号时按原样规范输出', () {
      expect(
        TitleCleaner.cleanEpisode('第12集', index: 0),
        '第12集',
      );
      expect(
        TitleCleaner.cleanEpisode('S01E03', index: 9),
        'S01E03',
      );
    });

    test('只要集数模式去掉片名', () {
      expect(
        TitleCleaner.cleanEpisode('生活大爆炸 S01E12', index: 0, onlyEpisodeNumber: true),
        '第12集',
      );
    });

    test('集名没有集号时按列表顺序对应', () {
      expect(TitleCleaner.cleanEpisode('无标题', index: 0), '无标题 第1集');
      expect(
        TitleCleaner.cleanEpisode('无标题', index: 4, onlyEpisodeNumber: true),
        '第5集',
      );
    });

    test('空集名按列表顺序', () {
      expect(TitleCleaner.cleanEpisode('', index: 2), '第3集');
    });
  });

  group('TitleCleaner.cleanSearch', () {
    test('扫码/更新至标题整理成片名 + 更新状态', () {
      final r = TitleCleaner.cleanSearch('扫码【更新至第111集】某示例剧');
      expect(r.title, '某示例剧');
      expect(r.note, '更新至第111集');
    });

    test('全集团提取为状态，推广词与标签被剔除', () {
      final r = TitleCleaner.cleanSearch('某示例剧 全40集 夸克 1080P 蓝光');
      expect(r.title, '某示例剧');
      expect(r.note, '全40集');
    });

    test('去掉汉字间插入的符号', () {
      final r = TitleCleaner.cleanSearch('生%活*大 爆*炸 更新至12集');
      expect(r.title, '生活大爆炸');
      expect(r.note, '更新至第12集');
    });

    test('季号保留在片名里，集号被去掉', () {
      final r = TitleCleaner.cleanSearch('某示例剧 第2季 第12集 中字');
      expect(r.title, '某示例剧 第2季');
      expect(r.note, isEmpty);
    });

    test('年份、链接、扩展名与括号被去掉', () {
      final r = TitleCleaner.cleanSearch(
        '某示例剧 (2025) https://example.com/demo.mp4 完结',
      );
      expect(r.title, '某示例剧');
      expect(r.note, isEmpty);
    });

    test('没有状态信息时 note 为空', () {
      final r = TitleCleaner.cleanSearch('某示例电影 1080P 中字');
      expect(r.title, '某示例电影');
      expect(r.note, isEmpty);
    });

    test('全部清洗后为空时保留原标题', () {
      final r = TitleCleaner.cleanSearch('更新至12集');
      expect(r.title, '更新至12集');
      expect(r.note, '更新至第12集');
    });
  });

  group('TitleCleaner.cleanTitle', () {
    test('搜索结果标题去掉码率标签', () {
      expect(
        TitleCleaner.cleanTitle('某某电影 1080P 蓝光 中字'),
        '某某电影',
      );
    });
  });
}
