import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/ai/title_clean_display.dart';
import 'player_panel_chrome.dart';

/// 播放页右侧通栏选集抽屉，沿用字幕抽屉的 [PlayerDrawerShell] 与页签条；
/// 「剧集」与「线路」拆成两个页签，各自的列表、排序与搜索内容保持不变。
/// 开启了「集名净化」时显示整理后的文案，点选仍用原始 index（不影响播放）。
///
/// 线路 / 画质 / 声音（[tracks]）单独放在「线路」页签；没有剧集时（例如播放
/// 失败后切线路）直接展示线路，不再多一层页签。
class EpisodePanel extends StatefulWidget {
  const EpisodePanel({
    super.key,
    required this.episodes,
    required this.currentIndex,
    required this.onPick,
    this.title = '选集',
    this.settings,
    this.tracks,
    this.initialTracksExpanded = false,
    this.onClose,
  });

  final List<String> episodes;
  final int currentIndex;
  final ValueChanged<int> onPick;
  final String title;
  final AppSettings? settings;

  /// 抽屉标题栏圆形关闭钮的回调。
  final VoidCallback? onClose;

  /// 可切换的线路 / 画质 / 声音选项；没有可切的内容时传 null。
  final Widget? tracks;

  /// 进来时是否直接落在「线路」页签。切线路后重开的这一页保持在线路页签，
  /// 用户不用再点一次「线路」；普通打开仍落在「剧集」页签。
  final bool initialTracksExpanded;

  @override
  State<EpisodePanel> createState() => _EpisodePanelState();
}

class _EpisodePanelState extends State<EpisodePanel> {
  static const _tabs = ['剧集', '线路'];

  String _query = '';
  bool _descending = false;
  bool _searching = false;
  late int _tab;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTracksExpanded ? 1 : 0;
  }

  String _labelOf(int index) {
    // 单集电影和详情页保持一致：网盘文件名塞进选集抽屉也是一长串，
    // 统一显示「正片」，点选仍用原始 index。
    final filmLabel = TitleCleanDisplay.filmOrEmpty(widget.episodes.length);
    if (filmLabel.isNotEmpty) return filmLabel;
    final raw = widget.episodes[index].trim();
    final settings = widget.settings;
    final shown = settings == null
        ? raw
        : TitleCleanDisplay.episode(settings, raw, index: index);
    if (shown.isEmpty) return '${index + 1}';
    // 过长时省略中间、保留首尾，比只砍尾部更能辨认是哪一集/哪个版本。
    return TitleCleanDisplay.ellipsizeMiddleChars(shown, 14);
  }

  List<int> _visible() {
    final indices = [
      for (var i = 0; i < widget.episodes.length; i++) i,
    ];
    if (_descending) indices.sort((a, b) => b.compareTo(a));
    if (_query.isEmpty) return indices;
    return indices
        .where((i) => _labelOf(i).contains(_query))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible();
    final hasTracks = widget.tracks != null;
    final hasEpisodes = widget.episodes.isNotEmpty;
    // 两条都有时才摆「剧集 / 线路」页签；没有剧集（例如播放失败时的
    // 「切换线路」）整个抽屉直接展示线路，不再多一次点击。
    final showTabs = hasTracks && hasEpisodes;
    final showTracks = hasTracks && (!showTabs || _tab == 1);
    final showEpisodes = hasEpisodes && (!showTabs || _tab == 0);
    final emptyText = Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: Text(
          '没有匹配的剧集',
          style: TextStyle(
            fontSize: LcbType.body,
            color: LcbColors.textSecondary,
          ),
        ),
      ),
    );
    return PlayerDrawerShell(
      title: hasEpisodes ? widget.title : '切换线路',
      onClose: widget.onClose ?? () {},
      closeKey: const ValueKey('episode-panel-close'),
      // 与字幕抽屉一致：近黑底色、宽边距标题行、20px 关闭钮；
      // 液态玻璃仍跟随设置开关，保留原有行为。
      surfaceColor: const Color(0xF6121213),
      headerPadding: EdgeInsets.fromLTRB(
        22,
        21 + (MediaQuery.maybeOf(context)?.padding.top ?? 0),
        18,
        11,
      ),
      closeIconSize: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showTabs) ...[
            PlayerDrawerTabs(
              labels: _tabs,
              selected: _tab,
              onChanged: (index) => setState(() {
                _tab = index;
                if (index == 1) {
                  _searching = false;
                  _query = '';
                }
              }),
            ),
            const SizedBox(height: 8),
          ],
          if (showEpisodes) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 8, 6),
              child: Row(
                children: [
                  Text(
                    '共 ${widget.episodes.length} 集',
                    style: const TextStyle(
                      fontSize: LcbType.label,
                      color: Color(0x8CFFFFFF),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    key: const ValueKey('episode-sort-toggle'),
                    onPressed: () =>
                        setState(() => _descending = !_descending),
                    icon: const Icon(Icons.swap_vert, size: 16),
                    color: LcbColors.textSecondary,
                    splashRadius: 18,
                    tooltip: _descending ? '倒序（点击改为正序）' : '正序（点击改为倒序）',
                  ),
                  IconButton(
                    onPressed: () => setState(() {
                      _searching = !_searching;
                      if (!_searching) _query = '';
                    }),
                    icon: Icon(
                      _searching ? Icons.search_off : Icons.search,
                      size: 16,
                    ),
                    color: LcbColors.textSecondary,
                    splashRadius: 18,
                    tooltip: '搜索剧集',
                  ),
                ],
              ),
            ),
            if (_searching)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: TextField(
                  autofocus: true,
                  onChanged: (value) =>
                      setState(() => _query = value.trim()),
                  decoration: const InputDecoration(
                    hintText: '搜索剧集',
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
            Expanded(
              child: visible.isEmpty
                  ? emptyText
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      itemCount: visible.length,
                      itemBuilder: (_, position) {
                        final index = visible[position];
                        return PlayerChoiceCard(
                          key: ValueKey('episode-chip-$index'),
                          label: _labelOf(index),
                          selected: index == widget.currentIndex,
                          onTap: index == widget.currentIndex
                              ? null
                              : () => widget.onPick(index),
                        );
                      },
                    ),
            ),
          ],
          if (showTracks)
            Expanded(
              child: SingleChildScrollView(
                // 与剧集列表同样的左右 12 边距，线路卡片不与抽屉贴边。
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: widget.tracks,
              ),
            ),
        ],
      ),
    );
  }
}

