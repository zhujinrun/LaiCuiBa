/// 播放页底栏 CC 按钮弹出的「字幕」抽屉，对齐原版右侧通栏 360 宽布局。
///
/// 顶部四个页签：字幕 / 次字幕 / AI 翻译 / 样式。第一个页签里是关闭字幕、
/// 搜索在线字幕与选择本地字幕文件；「搜索在线字幕」进入抽屉内的搜索子页，
/// 而不是另弹一个白卡弹框。没有内嵌字幕时照原版明说，不摆假轨道。
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/player/subtitle_file.dart';
import '../../services/subtitle/sites.dart';
import '../../services/track_choice.dart';
import 'player_panel_chrome.dart';
import 'remote_focusable.dart';
import 'subtitle_style.dart';
import 'subtitle_style_tab.dart';

const subtitlePanelCloseKey = Key('subtitle_panel_close');

/// 播放页右侧通栏「字幕」抽屉。
class SubtitlePanel extends StatefulWidget {
  const SubtitlePanel({
    super.key,
    required this.choices,
    this.onSubtitle,
    this.externalSubtitleLabel,
    this.onClearSubtitleFile,
    this.onSubtitleFilePicked,
    this.pickerDirectory,
    this.sites = const [],
    this.assrtToken = '',
    this.subhdEnabled = false,
    this.opensubApiKey = '',
    this.title = '',
    this.season = 1,
    this.episode = 1,
    this.aiOn = false,
    this.aiReady = false,
    this.onToggleAi,
    this.secondarySubtitle = 'off',
    this.onSecondarySubtitle,
    this.subtitleSize = LcbSubtitleStyle.standard,
    this.subtitleStyle = const SubtitleStylePref(),
    this.onSubtitleSizeChanged,
    this.onSubtitleStyleChanged,
    this.onOpenSubtitleSites,
    this.onClose,
  });

  final TrackChoices choices;
  final ValueChanged<TrackOption>? onSubtitle;
  final String? externalSubtitleLabel;
  final VoidCallback? onClearSubtitleFile;
  final ValueChanged<SubtitleFile>? onSubtitleFilePicked;

  /// 内置字幕文件浏览器的起始目录；空则取用户主目录。
  final Directory? pickerDirectory;
  final List<SubtitleSite> sites;

  /// 射手网（ASSRT）的 API Token，来自 设置 > 账号管理 > 字幕网站；
  /// 非空时搜索自动带上内置射手网，不要求用户再配自建站点。
  final String assrtToken;

  /// SubHD 是否参与搜索（账号管理里的开关，缺省视为开）。
  final bool subhdEnabled;

  /// OpenSubtitles 的 Api-Key；非空时搜索自动带上官方接口。
  final String opensubApiKey;
  final String title;
  final int season;
  final int episode;
  final bool aiOn;
  final bool aiReady;
  final VoidCallback? onToggleAi;
  final String secondarySubtitle;
  final ValueChanged<String>? onSecondarySubtitle;
  final int subtitleSize;
  final SubtitleStylePref subtitleStyle;
  final ValueChanged<int>? onSubtitleSizeChanged;
  final ValueChanged<SubtitleStylePref>? onSubtitleStyleChanged;
  final VoidCallback? onOpenSubtitleSites;
  final VoidCallback? onClose;

  @override
  State<SubtitlePanel> createState() => _SubtitlePanelState();
}

enum _SubtitleView { tabs, search, filePicker }

class _SubtitlePanelState extends State<SubtitlePanel> {
  int _tab = 0;
  static const _tabs = ['字幕', '次字幕', 'AI 翻译', '样式'];

  @override
  Widget build(BuildContext context) {
    return PlayerDrawerShell(
      title: '字幕',
      onClose: widget.onClose ?? () {},
      closeKey: subtitlePanelCloseKey,
      // 原版字幕抽屉底色近黑、标题与关闭钮留出更宽的边距，只影响本抽屉。
      surfaceColor: const Color(0xF6121213),
      glassEnabled: false,
      headerPadding: EdgeInsets.fromLTRB(
        22,
        21 + (MediaQuery.maybeOf(context)?.padding.top ?? 0),
        18,
        11,
      ),
      closeIconSize: 20,
      // 原版进入「搜索在线字幕」子页后仍保留四页签，页签属于抽屉内容层。
      // IndexedStack 让四个页签常驻，切走再回来时保留搜索输入、结果与子页位置。
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _tabBar(),
          const SizedBox(height: 8),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: [
                _SubtitleMainTab(panel: widget),
                _secondaryTab(),
                _aiTab(),
                _styleTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabBar() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
    child: Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0x13FFFFFF),
        borderRadius: BorderRadius.circular(LcbRadius.control),
      ),
      child: Row(
        children: [
          for (var i = 0; i < _tabs.length; i++)
            Expanded(
              child: _TabChip(
                label: _tabs[i],
                selected: _tab == i,
                onTap: () => setState(() => _tab = i),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _secondaryTab() {
    final tracks = widget.choices.subtitle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SubtitleEntry(
          label: '关闭次字幕',
          selected: widget.secondarySubtitle == 'off',
          onTap: () => widget.onSecondarySubtitle?.call('off'),
        ),
        ..._secondaryEntries(),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
          child: Text(
            tracks.isEmpty
                ? '当前视频没有内嵌字幕，次字幕只能选文件里自带的'
                : '当前视频有内嵌字幕，次字幕可以选内嵌轨道或文件里自带的',
            style: TextStyle(
              fontSize: LcbType.body,
              color: LcbColors.quietLabel,
              height: 1.5,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
          child: Text(
            '次字幕显示在画面上方，可以和主字幕组成双语对照。',
            style: TextStyle(
              fontSize: LcbType.label,
              color: LcbColors.quietLabel,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _aiTab() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
    child: !widget.aiReady
        ? Text(
            '还没有配置大模型：到 设置 > AI 大模型 填好 API Key 再来开启',
            style: TextStyle(
              fontSize: LcbType.body,
              color: LcbColors.quietLabel,
              height: 1.5,
            ),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SubtitleEntry(
                label: widget.aiOn ? 'AI 翻译本集字幕' : '开启 AI 翻译本集字幕',
                selected: widget.aiOn,
                onTap: widget.onToggleAi ?? () {},
              ),
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  '接口和 Key 在 设置 > AI 大模型；Key 只保存在本机。'
                  '图形字幕（PGS、VobSub）是图片，没有文字可翻。',
                  style: TextStyle(
                    fontSize: LcbType.label,
                    color: LcbColors.quietLabel,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
  );

  Widget _styleTab() => SubtitleStyleTab(
        subtitleSize: widget.subtitleSize,
        style: widget.subtitleStyle,
        onSizeChanged: (v) => widget.onSubtitleSizeChanged?.call(v),
        onStyleChanged: (v) => widget.onSubtitleStyleChanged?.call(v),
      );

  List<Widget> _secondaryEntries() {
    final entries = <Widget>[];
    for (final t in widget.choices.subtitle) {
      final slug = _slugOf(t.language);
      if (slug == null) continue;
      entries.add(
        _SubtitleEntry(
          label: '${t.label}（次字幕）',
          selected: widget.secondarySubtitle == slug,
          onTap: () => widget.onSecondarySubtitle?.call(slug),
        ),
      );
    }
    return entries;
  }

  /// 把 mpv 报出来的 ISO 语言码映射到次字幕设置用的 slug。
  static String? _slugOf(String? language) {
    final raw = language?.trim().toLowerCase() ?? '';
    if (raw.isEmpty) return null;
    if (raw.startsWith('zh') ||
        raw.startsWith('chi') ||
        raw.startsWith('zho') ||
        raw.startsWith('cmn')) {
      return 'zh';
    }
    if (raw.startsWith('en')) return 'en';
    if (raw.startsWith('ja') || raw.startsWith('jpn')) return 'ja';
    if (raw.startsWith('ko') || raw.startsWith('kor')) return 'ko';
    return null;
  }
}

/// 「字幕」页签：常驻在 IndexedStack 中，保留搜索 / 本地文件子页与输入状态。
class _SubtitleMainTab extends StatefulWidget {
  const _SubtitleMainTab({required this.panel});

  final SubtitlePanel panel;

  @override
  State<_SubtitleMainTab> createState() => _SubtitleMainTabState();
}

class _SubtitleMainTabState extends State<_SubtitleMainTab> {
  _SubtitleView _view = _SubtitleView.tabs;

  SubtitlePanel get _panel => widget.panel;

  @override
  Widget build(BuildContext context) => switch (_view) {
        _SubtitleView.search => _SubtitleSearchView(
            title: _panel.title,
            season: _panel.season,
            episode: _panel.episode,
            sites: _panel.sites,
            assrtToken: _panel.assrtToken,
            subhdEnabled: _panel.subhdEnabled,
            opensubApiKey: _panel.opensubApiKey,
            onBack: () => setState(() => _view = _SubtitleView.tabs),
            onPicked: _panel.onSubtitleFilePicked,
            onOpenSubtitleSites: _panel.onOpenSubtitleSites,
          ),
        _SubtitleView.filePicker => _SubtitleFilePickerView(
            initialDirectory: _panel.pickerDirectory,
            onBack: () => setState(() => _view = _SubtitleView.tabs),
            onPicked: _panel.onSubtitleFilePicked,
          ),
        _SubtitleView.tabs => SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [_mainTab()],
            ),
          ),
      };

  Widget _mainTab() {
    final tracks = _panel.choices.subtitle;
    final offSelected =
        _panel.choices.subtitleOff && _panel.externalSubtitleLabel == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SubtitleEntry(
          label: '关闭字幕',
          selected: offSelected,
          onTap: () => _panel.onSubtitle?.call(const TrackOption(id: 'no')),
        ),
        for (final t in tracks)
          _SubtitleEntry(
            label: t.label,
            detail: t.detail,
            selected:
                t.id == _panel.choices.subtitleId &&
                _panel.externalSubtitleLabel == null,
            onTap: () => _panel.onSubtitle?.call(t),
          ),
        const SizedBox(height: 10),
        _SubtitleActionCard(
          title: '搜索在线字幕…',
          subtitle:
              'SubHD、射手网（ASSRT）、OpenSubtitles 与已配置的搜索地址都会搜；凭据在 设置 > 账号管理 > 字幕网站 填写',
          onTap: () => setState(() => _view = _SubtitleView.search),
        ),
        const SizedBox(height: 8),
        _SubtitleActionCard(
          title: _panel.externalSubtitleLabel == null
              ? '选择本地字幕文件…'
              : '外挂：${_panel.externalSubtitleLabel}',
          subtitle: '从手机里选 srt / ass / vtt 等字幕文件',
          selected: _panel.externalSubtitleLabel != null,
          onTap: () => setState(() => _view = _SubtitleView.filePicker),
        ),
        if (_panel.externalSubtitleLabel != null &&
            _panel.onClearSubtitleFile != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _SubtitleEntry(
              label: '不再使用外挂字幕',
              onTap: _panel.onClearSubtitleFile!,
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
          child: Text(
            tracks.isEmpty
                ? '这个视频没有内嵌字幕，可以选一个本地字幕文件。'
                : '这个视频有 ${tracks.length} 条内嵌字幕，也可以选一个本地字幕文件。',
            style: TextStyle(
              fontSize: LcbType.label,
              color: LcbColors.quietLabel,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }
}

/// 抽屉内的「搜索在线字幕」子页：返回箭头、搜索框、季/集步进、站点状态与结果。
class _SubtitleSearchView extends StatefulWidget {
  const _SubtitleSearchView({
    required this.title,
    required this.season,
    required this.episode,
    required this.sites,
    required this.onBack,
    this.assrtToken = '',
    this.subhdEnabled = false,
    this.opensubApiKey = '',
    this.onPicked,
    this.onOpenSubtitleSites,
  });

  final String title;
  final int season;
  final int episode;
  final List<SubtitleSite> sites;

  /// 射手网（ASSRT）Token；非空时搜索自动包含内置射手网。
  final String assrtToken;

  /// SubHD 是否参与搜索（账号管理里的开关，缺省视为开）。
  final bool subhdEnabled;

  /// OpenSubtitles 的 Api-Key；非空时搜索自动包含官方接口。
  final String opensubApiKey;
  final VoidCallback onBack;
  final ValueChanged<SubtitleFile>? onPicked;
  final VoidCallback? onOpenSubtitleSites;

  @override
  State<_SubtitleSearchView> createState() => _SubtitleSearchViewState();
}

class _SubtitleSearchViewState extends State<_SubtitleSearchView> {
  static const _noSitesMessage = '没有可用的字幕网站，点这里设置';

  late final TextEditingController _query;

  /// 清除按钮的显隐跟随输入内容：TextField 的编辑不会触发重建，必须靠
  /// controller 监听器补一次 setState，否则按钮要么一直不出现、要么清空
  /// 后仍挂着。
  void _onQueryChanged() {
    if (mounted) setState(() {});
  }

  late int _season = widget.season < 1 ? 1 : widget.season;
  late int _episode = widget.episode < 1 ? 1 : widget.episode;
  bool _busy = false;
  String? _message;
  List<SubtitleHit> _hits = const [];

  @override
  void initState() {
    super.initState();
    _query = TextEditingController(text: widget.title)
      ..addListener(_onQueryChanged);
  }

  @override
  void dispose() {
    _query
      ..removeListener(_onQueryChanged)
      ..dispose();
    super.dispose();
  }

  Future<void> _search() async {
    // 上一轮搜索还没回来时不重复触发，避免并发两轮互相覆盖结果。
    if (_busy) return;
    final keyword = _query.text.trim();
    final assrtToken = widget.assrtToken.trim();
    final opensubApiKey = widget.opensubApiKey.trim();
    final hasSubhd = widget.subhdEnabled;
    if (widget.sites.isEmpty &&
        assrtToken.isEmpty &&
        !hasSubhd &&
        opensubApiKey.isEmpty) {
      setState(() => _message = _noSitesMessage);
      return;
    }
    if (keyword.isEmpty) {
      setState(() => _message = '请输入要搜索的片名');
      return;
    }
    final term = '$keyword S$_season E$_episode';
    setState(() {
      _busy = true;
      _message = null;
      _hits = const [];
    });
    final hits = <SubtitleHit>[];
    String? error;
    // 内置来源的顺序对齐原版文案：SubHD、射手网、OpenSubtitles，自建站点殿后。
    if (hasSubhd) {
      try {
        hits.addAll(await SubhdService.search(keyword));
      } on FormatException catch (e) {
        error ??= e.message;
      }
      if (!mounted) return;
    }
    if (assrtToken.isNotEmpty) {
      try {
        hits.addAll(
          await AssrtSubtitleService.search(token: assrtToken, query: term),
        );
      } on FormatException catch (e) {
        error ??= e.message;
      }
      if (!mounted) return;
    }
    if (opensubApiKey.isNotEmpty) {
      try {
        hits.addAll(
          await OpenSubtitlesService.search(
            apiKey: opensubApiKey,
            query: keyword,
            season: _season,
            episode: _episode,
          ),
        );
      } on FormatException catch (e) {
        error ??= e.message;
      }
      if (!mounted) return;
    }
    for (final site in widget.sites) {
      try {
        hits.addAll(await SubtitleSiteService.search(site, term));
      } on FormatException catch (e) {
        error ??= e.message;
      }
      if (!mounted) return;
    }
    setState(() {
      _busy = false;
      _hits = hits;
      _message = hits.isEmpty ? (error ?? '没有找到字幕') : null;
    });
  }

  Future<void> _download(SubtitleHit hit) async {
    // 下载进行中忽略再次点击；双击同一个条目不该触发两次下载。
    if (_busy) return;
    setState(() => _busy = true);
    try {
      // 三条内置来源的下载地址都要现取（一次性有效），不走通用 GET。
      if (hit.subhdId != null && hit.subhdId!.isNotEmpty) {
        final file = await SubhdService.download(hit);
        if (!mounted) return;
        widget.onPicked?.call(SubtitleFile(path: file.path, label: hit.title));
        return;
      }
      // 射手网命中的下载地址要经 /v1/sub/detail 现取（一次性有效），token
      // 就是搜索用的那把。
      if (hit.assrtId != null) {
        final file = await AssrtSubtitleService.download(
          hit,
          token: widget.assrtToken.trim(),
        );
        if (!mounted) return;
        widget.onPicked?.call(SubtitleFile(path: file.path, label: hit.title));
        return;
      }
      if (hit.opensubFileId != null) {
        final file = await OpenSubtitlesService.download(
          hit,
          apiKey: widget.opensubApiKey.trim(),
        );
        if (!mounted) return;
        widget.onPicked?.call(SubtitleFile(path: file.path, label: hit.title));
        return;
      }
      // 仅在下载域名与配置站点同源时带认证头，避免把凭据发往第三方下载域。
      final hitHost = Uri.tryParse(hit.url)?.host;
      Map<String, String>? headers;
      if (hitHost != null) {
        for (final site in widget.sites) {
          if (Uri.tryParse(site.urlTemplate)?.host == hitHost) {
            headers = site.headers.isEmpty ? null : site.headers;
            break;
          }
        }
      }
      final file = await SubtitleSiteService.download(hit, headers: headers);
      if (!mounted) return;
      widget.onPicked?.call(SubtitleFile(path: file.path, label: hit.title));
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = e.message;
      });
    } on Object catch (error) {
      // 服务层已把网络与解析错误包成 FormatException；能漏到这里的多半是
      // 落盘写文件失败（目录被占、磁盘满）。兜住它，别让 _busy 卡死。
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = '字幕下载失败：$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 14, 8),
          child: Row(
            children: [
              ClickGestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onBack,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 2, vertical: 8),
                  child: Icon(
                    CupertinoIcons.chevron_left,
                    size: 20,
                    color: Colors.white70,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Expanded(
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.fromLTRB(10, 0, 8, 0),
                  decoration: BoxDecoration(
                    color: const Color(0x1DFFFFFF),
                    borderRadius: BorderRadius.circular(LcbRadius.sm),
                  ),
                  child: Row(
                    children: [
                      // 左内距 10 + 图标 16 + 间距 6 = 32，与文字起点一致。
                      const Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: Icon(
                          CupertinoIcons.search,
                          size: 16,
                          color: Colors.white54,
                        ),
                      ),
                      Expanded(
                        // textAlignVertical.center 居中的是行框而非中文墨迹；
                        // 真实中文字体下墨迹比行框中心低约 4px，整体上移 4px
                        // 使文字与清除按钮、搜索按钮落在同一水平中线。
                        child: Transform.translate(
                          offset: const Offset(0, -4),
                          child: TextField(
                            controller: _query,
                            onSubmitted: (_) => _search(),
                            textInputAction: TextInputAction.search,
                            expands: true,
                            maxLines: null,
                            minLines: null,
                            textAlignVertical: TextAlignVertical.center,
                            style: const TextStyle(
                              fontSize: LcbType.body,
                              color: Colors.white,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                              hintText: '搜索在线字幕',
                              hintStyle: TextStyle(
                                fontSize: LcbType.body,
                                color: LcbColors.quietLabel,
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (_query.text.isNotEmpty)
                        ClickGestureDetector(
                          onTap: () => setState(() => _query.clear()),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 6),
                            child: Icon(
                              Icons.close,
                              size: 15,
                              color: Colors.white54,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ClickGestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _search,
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: LcbColors.primary,
                    borderRadius: BorderRadius.circular(LcbRadius.sm),
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    '搜索',
                    style: TextStyle(
                      fontSize: LcbType.body,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Row(
            children: [
              Text(
                '季',
                style: TextStyle(
                  fontSize: LcbType.caption,
                  color: LcbColors.quietLabel,
                ),
              ),
              const SizedBox(width: 6),
              _Stepper(
                value: _season,
                onChanged: (v) => setState(() => _season = v),
              ),
              const SizedBox(width: 14),
              Text(
                '集',
                style: TextStyle(
                  fontSize: LcbType.caption,
                  color: LcbColors.quietLabel,
                ),
              ),
              const SizedBox(width: 6),
              _Stepper(
                value: _episode,
                onChanged: (v) => setState(() => _episode = v),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: _SiteStatusLine(
            sites: widget.sites,
            assrtToken: widget.assrtToken,
            subhdEnabled: widget.subhdEnabled,
            opensubApiKey: widget.opensubApiKey,
            onOpenSubtitleSites: widget.onOpenSubtitleSites,
          ),
        ),
        Expanded(
          child: _hits.isEmpty
              ? Stack(
                  children: [
                    if (_busy)
                      const Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: EdgeInsets.only(top: 40),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      ),
                    Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          14,
                          _message == null ? 96 : 8,
                          14,
                          0,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_message != null) ...[
                              ClickGestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _message == _noSitesMessage
                                    ? widget.onOpenSubtitleSites
                                    : null,
                                child: Text(
                                  _message!,
                                  style: TextStyle(
                                    fontSize: LcbType.caption,
                                    color: LcbColors.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                            ],
                            Text(
                              '字幕来自公开的字幕网站，仅供个人学习使用。下载后记在这一集上，下次播放自动挂上。',
                              style: TextStyle(
                                fontSize: LcbType.label,
                                color: LcbColors.quietLabel,
                                height: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: _hits.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, color: Color(0x1FFFFFFF)),
                  itemBuilder: (_, index) {
                    final hit = _hits[index];
                    return ClickGestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => unawaited(_download(hit)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    hit.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: LcbType.body,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    [
                                      if (hit.language.isNotEmpty) hit.language,
                                      hit.format.toUpperCase(),
                                    ].join(' · '),
                                    style: TextStyle(
                                      fontSize: LcbType.caption,
                                      color: LcbColors.quietLabel,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              CupertinoIcons.download_circle,
                              size: 18,
                              color: LcbColors.primary,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

/// 抽屉内的本地字幕文件浏览器。
///
/// Windows 播放页直接用 `file_selector` 的系统模态文件对话框会阻塞 Flutter
/// 平台线程（窗口显示「未响应」且对话框不出现）；这里用 dart:io 在抽屉内选
/// 文件，和原版手机端「从手机里选字幕文件」的形态一致，也不碰原生模态窗。
class _SubtitleFilePickerView extends StatefulWidget {
  const _SubtitleFilePickerView({
    required this.onBack,
    this.initialDirectory,
    this.onPicked,
  });

  final VoidCallback onBack;
  final Directory? initialDirectory;
  final ValueChanged<SubtitleFile>? onPicked;

  @override
  State<_SubtitleFilePickerView> createState() =>
      _SubtitleFilePickerViewState();
}

class _SubtitleFilePickerViewState extends State<_SubtitleFilePickerView> {
  late Directory _dir = widget.initialDirectory ?? _initialDirectory();
  List<FileSystemEntity> _entries = const [];
  List<SubtitleFile>? _archiveChoices;
  String? _error;
  bool _busy = false;

  static Directory _initialDirectory() {
    final home =
        Platform.environment['USERPROFILE'] ?? Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      final dir = Directory(home);
      if (dir.existsSync()) return dir;
    }
    return Directory.current;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _error = null;
      _archiveChoices = null;
    });
    try {
      final items = _dir.listSync(followLinks: false);
      items.sort((a, b) {
        final aDir = a is Directory;
        final bDir = b is Directory;
        if (aDir != bDir) return aDir ? -1 : 1;
        return p
            .basename(a.path)
            .toLowerCase()
            .compareTo(p.basename(b.path).toLowerCase());
      });
      setState(() {
        _entries = items.where(_isAllowed).toList(growable: false);
      });
    } on Object {
      setState(() {
        _entries = const [];
        _error = '这个目录读不了';
      });
    }
  }

  static bool _isAllowed(FileSystemEntity entity) {
    final name = p.basename(entity.path);
    if (name.startsWith('.')) return false;
    if (entity is Directory) return true;
    if (entity is! File) return false;
    final ext = p.extension(name).toLowerCase();
    return subtitleExtensions.contains(ext) || archiveExtensions.contains(ext);
  }

  Future<void> _open(FileSystemEntity entity) async {
    if (entity is Directory) {
      setState(() => _dir = entity);
      _load();
      return;
    }
    if (entity is! File) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final files = await openSubtitleFiles(entity.path);
      if (!mounted) return;
      if (files.length == 1) {
        setState(() => _busy = false);
        widget.onPicked?.call(files.first);
      } else {
        setState(() {
          _busy = false;
          _archiveChoices = files;
        });
      }
    } on SubtitleFileException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final parent = _dir.parent;
    final canGoUp = parent.path != _dir.path;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 14, 8),
          child: Row(
            children: [
              ClickGestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onBack,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Icon(
                    CupertinoIcons.chevron_left,
                    size: 20,
                    color: Colors.white70,
                  ),
                ),
              ),
              if (canGoUp) ...[
                const SizedBox(width: 4),
                ClickGestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    setState(() => _dir = parent);
                    _load();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Text(
                      '上级',
                      style: TextStyle(
                        fontSize: LcbType.caption,
                        color: LcbColors.primary,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  p.basename(_dir.path),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: LcbType.body,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Text(
              _error!,
              style: TextStyle(
                fontSize: LcbType.caption,
                color: LcbColors.primary,
              ),
            ),
          ),
        Expanded(
          child: _busy
              ? const Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : _archiveChoices != null
              ? _archiveChoices!.isEmpty
                    ? _centerText('压缩包里没有字幕文件')
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: _archiveChoices!.length,
                        separatorBuilder: (_, __) =>
                            const Divider(height: 1, color: Color(0x1FFFFFFF)),
                        itemBuilder: (_, index) {
                          final file = _archiveChoices![index];
                          return ClickGestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => widget.onPicked?.call(file),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Text(
                                file.label,
                                style: const TextStyle(
                                  fontSize: LcbType.body,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          );
                        },
                      )
              : _entries.isEmpty
              ? _centerText('这里没有字幕文件')
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: _entries.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, color: Color(0x1FFFFFFF)),
                  itemBuilder: (_, index) {
                    final entity = _entries[index];
                    final isDir = entity is Directory;
                    return ClickGestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => unawaited(_open(entity)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Row(
                          children: [
                            Icon(
                              isDir
                                  ? Icons.folder_outlined
                                  : CupertinoIcons.doc_text,
                              size: 18,
                              color: isDir
                                  ? LcbColors.quietLabel
                                  : LcbColors.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                p.basename(entity.path),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: LcbType.body,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
          child: Text(
            '支持 srt / ass / ssa / vtt / sub 与 zip 压缩包',
            style: TextStyle(
              fontSize: LcbType.caption,
              color: LcbColors.quietLabel,
            ),
          ),
        ),
      ],
    );
  }

  Widget _centerText(String text) => Center(
    child: Text(
      text,
      style: TextStyle(fontSize: LcbType.body, color: LcbColors.quietLabel),
    ),
  );
}

class _SiteStatusLine extends StatelessWidget {
  const _SiteStatusLine({
    required this.sites,
    this.assrtToken = '',
    this.subhdEnabled = false,
    this.opensubApiKey = '',
    this.onOpenSubtitleSites,
  });

  final List<SubtitleSite> sites;
  final String assrtToken;
  final bool subhdEnabled;
  final String opensubApiKey;
  final VoidCallback? onOpenSubtitleSites;

  Widget _chip(String text) => Text(
        text,
        style: TextStyle(
          fontSize: LcbType.caption,
          color: LcbColors.quietLabel,
        ),
      );

  Widget _dot() => Text(
        ' · ',
        style: TextStyle(
          fontSize: LcbType.caption,
          color: LcbColors.quietLabel,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final hasBuiltin = subhdEnabled ||
        assrtToken.trim().isNotEmpty ||
        opensubApiKey.trim().isNotEmpty;
    final chips = <Widget>[
      if (subhdEnabled) _chip('SubHD'),
      if (assrtToken.trim().isNotEmpty) _chip('射手网 ASSRT'),
      if (opensubApiKey.trim().isNotEmpty) _chip('OpenSubtitles'),
    ];
    return Wrap(
      spacing: 4,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          '搜索：',
          style: TextStyle(
            fontSize: LcbType.caption,
            color: LcbColors.quietLabel,
          ),
        ),
        // 内置来源也是一路结果来源：凭据在账号管理里配置。
        if (chips.isNotEmpty)
          for (var i = 0; i < chips.length; i++) ...[
            if (i > 0) _dot(),
            chips[i],
          ],
        if (sites.isEmpty && !hasBuiltin)
          ClickGestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpenSubtitleSites,
            child: Text(
              '未设置字幕网站（点这里）',
              style: TextStyle(
                fontSize: LcbType.caption,
                color: LcbColors.primary,
              ),
            ),
          )
        else
          for (var i = 0; i < sites.length; i++) ...[
            if (i > 0 || chips.isNotEmpty)
              _dot(),
            _chip(sites[i].name),
          ],
      ],
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    height: 30,
    decoration: BoxDecoration(
      color: const Color(0x1AFFFFFF),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _stepButton(
          Icons.remove,
          value <= 1 ? null : () => onChanged(value - 1),
        ),
        SizedBox(
          width: 30,
          height: 30,
          child: Center(
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: LcbType.body,
                color: Colors.white,
              ),
            ),
          ),
        ),
        _stepButton(Icons.add, () => onChanged(value + 1)),
      ],
    ),
  );

  Widget _stepButton(IconData icon, VoidCallback? onTap) =>
      ClickGestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
          child: Icon(
            icon,
            size: 14,
            color: onTap == null
                ? LcbColors.quietLabel.withValues(alpha: 0.4)
                : Colors.white,
          ),
        ),
      );
}

/// 原版字幕页的高亮行：紫灰底 + 白字 + 右侧选中勾。
class _SubtitleEntry extends StatelessWidget {
  const _SubtitleEntry({
    required this.label,
    this.detail,
    this.selected = false,
    this.onTap,
  });

  final String label;
  final String? detail;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
    child: ClickGestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected
              ? LcbColors.primaryDim.withValues(alpha: 0.32)
              : const Color(0x1FFFFFFF),
          borderRadius: BorderRadius.circular(LcbRadius.panel),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: LcbType.body,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? Colors.white : LcbColors.quietLabel,
                ),
              ),
            ),
            if (detail != null) ...[
              const SizedBox(width: 8),
              Text(
                detail!,
                style: TextStyle(
                  fontSize: LcbType.caption,
                  color: LcbColors.quietLabel,
                ),
              ),
            ],
            if (selected) ...[
              const SizedBox(width: 8),
              Icon(Icons.check, size: 16, color: LcbColors.primary),
            ],
          ],
        ),
      ),
    ),
  );
}

/// 搜索在线字幕 / 选择本地字幕文件这两张带说明的卡片。
class _SubtitleActionCard extends StatelessWidget {
  const _SubtitleActionCard({
    required this.title,
    required this.subtitle,
    this.selected = false,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
    child: ClickGestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: selected
              ? LcbColors.primaryDim.withValues(alpha: 0.32)
              : const Color(0x1FFFFFFF),
          borderRadius: BorderRadius.circular(LcbRadius.panel),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: LcbType.body,
                fontWeight: FontWeight.w600,
                color: selected ? LcbColors.primary : Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: LcbType.caption,
                color: LcbColors.quietLabel,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ClickGestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: selected ? const Color(0x3AFFFFFF) : Colors.transparent,
        borderRadius: BorderRadius.circular(LcbRadius.sm),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: LcbType.body,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? Colors.white : LcbColors.quietLabel,
        ),
      ),
    ),
  );
}
