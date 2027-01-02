import 'package:flutter_test/flutter_test.dart';
import 'package:lai_cui_ba/models/models.dart';
import 'package:lai_cui_ba/services/ai/title_clean_display.dart';

/// 集名与标题净化：是否用 AI 只看大模型配置（旧 `titleCleanUseAi` 不再读取）；
/// 自动整理受总开关与作用面控制；关闭后手动点 ⊕ 切「整理后」只用本地规则。
void main() {
  const raw = '生活%大 炸1季12';
  const local = '生活大炸 S01E12';
  const aiItems = ['AI 整理 S01E12'];

  AppSettings settings({
    bool enabled = true,
    bool detail = true,
    bool search = true,
    String apiKey = '',
    Map<String, dynamic> extra = const {},
  }) => AppSettings(
    titleCleanEnabled: enabled,
    titleCleanDetail: detail,
    titleCleanSearch: search,
    aiApiKey: apiKey,
    extra: extra,
  );

  group('自动整理', () {
    test('总开关或详情页净化关闭时原样显示，不整理', () {
      expect(
        TitleCleanDisplay.episode(settings(enabled: false), raw, index: 0),
        raw,
      );
      expect(
        TitleCleanDisplay.episode(settings(detail: false), raw, index: 0),
        raw,
      );
    });

    test('配置了大模型就走 AI 结果，不再看旧的 titleCleanUseAi', () {
      final s = settings(apiKey: 'sk-demo');
      expect(s.titleCleanUseAi, isFalse);
      expect(TitleCleanDisplay.aiConfigured(s), isTrue);
      expect(
        TitleCleanDisplay.episode(
          s,
          raw,
          index: 0,
          aiItems: aiItems,
        ),
        aiItems.first,
      );
    });

    test('没配置或没 AI 结果时用本地规则', () {
      expect(TitleCleanDisplay.aiConfigured(settings()), isFalse);
      expect(
        TitleCleanDisplay.episode(settings(), raw, index: 0),
        local,
      );
    });

    test('primeEpisodes 在未配置、总开关关或详情页净化关时不触发', () async {
      expect(
        await TitleCleanDisplay.primeEpisodes(
          seed: 'demo|title',
          raw: const [raw],
          s: settings(apiKey: ''),
        ),
        isFalse,
      );
      expect(
        await TitleCleanDisplay.primeEpisodes(
          seed: 'demo|title',
          raw: const [raw],
          s: settings(enabled: false, apiKey: 'sk-demo'),
        ),
        isFalse,
      );
      expect(
        await TitleCleanDisplay.primeEpisodes(
          seed: 'demo|title',
          raw: const [raw],
          s: settings(detail: false, apiKey: 'sk-demo'),
        ),
        isFalse,
      );
    });
  });

  group('手动切到整理后', () {
    test('总开关关闭时手动仍按本地规则整理', () {
      expect(
        TitleCleanDisplay.episode(
          settings(enabled: false),
          raw,
          index: 0,
          manual: true,
        ),
        local,
      );
    });

    test('详情页集名净化关闭时手动也能本地整理', () {
      expect(
        TitleCleanDisplay.episode(
          settings(detail: false),
          raw,
          index: 0,
          manual: true,
        ),
        local,
      );
    });

    test('手动整理只用本地规则，不采用 AI 结果', () {
      final s = settings(apiKey: 'sk-demo');
      expect(
        TitleCleanDisplay.episode(
          s,
          raw,
          index: 0,
          aiItems: aiItems,
          manual: true,
        ),
        local,
      );
    });

    test('episodeForGrid 把手动标记透传下去', () {
      final s = settings(enabled: false);
      expect(
        TitleCleanDisplay.episodeForGrid(
          s,
          raw,
          index: 0,
          episodeCount: 2,
          originalNames: false,
          manual: true,
        ),
        local,
      );
      // 原集名态始终返回源串。
      expect(
        TitleCleanDisplay.episodeForGrid(
          s,
          raw,
          index: 0,
          episodeCount: 2,
          originalNames: true,
          manual: false,
        ),
        raw,
      );
    });
  });

  group('整理后名称两态', () {
    const raw =
        'Liao.Zhai.2026.S01E01.2160p.WEB-DL.60fps.H.265.HDR.Vivid.AV3A5.1.4 [2.02GB]';

    test('网盘文件名只留 SxxExx + 保留大小，不带剧名', () {
      expect(
        TitleCleanDisplay.episode(settings(), raw, index: 0),
        'S01E01 [2.02GB]',
      );
    });

    test('关掉保留资源大小时不附体积', () {
      final s = settings(extra: {TitleCleanDisplay.keepSizeExtraKey: false});
      expect(
        TitleCleanDisplay.episode(s, raw, index: 0),
        'S01E01',
      );
    });

    test('原集名态返回源文件名，整理后态精简为集号 + 大小', () {
      final s = settings(enabled: false);
      expect(
        TitleCleanDisplay.episodeForGrid(
          s,
          raw,
          index: 0,
          episodeCount: 2,
          originalNames: true,
        ),
        raw,
      );
      expect(
        TitleCleanDisplay.episodeForGrid(
          s,
          raw,
          index: 0,
          episodeCount: 2,
          originalNames: false,
          manual: true,
        ),
        'S01E01 [2.02GB]',
      );
    });
  });

  group('搜索结果标题', () {
    test('只受总开关与搜索结果开关控制，走本地规则', () {
      const title = '某某电影 1080P 蓝光 中字';
      expect(
        TitleCleanDisplay.searchTitle(settings(enabled: false), title),
        title,
      );
      expect(
        TitleCleanDisplay.searchTitle(settings(search: false), title),
        title,
      );
      expect(
        TitleCleanDisplay.searchTitle(
          settings(apiKey: 'sk-demo', enabled: true),
          title,
        ),
        '某某电影',
      );
    });

    test('搜索结果返回片名与更新状态备注', () {
      const raw = '扫码【更新至第111集】某示例剧';
      final off = TitleCleanDisplay.search(settings(enabled: false), raw);
      expect(off.title, raw);
      expect(off.hasNote, isFalse);

      final on = TitleCleanDisplay.search(settings(), raw);
      expect(on.title, '某示例剧');
      expect(on.note, '更新至第111集');
      expect(on.hasNote, isTrue);
    });
  });
}
