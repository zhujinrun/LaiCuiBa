import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../services/danmaku/danmaku_api.dart';
import 'player_panel_chrome.dart';

/// 原版播放页右侧的通栏「选择弹幕」抽屉。
///
/// 两层视图：先按片名搜资源（搜索框 + 资源卡片），点一个资源进到它的
/// 分集列表（顶部带「‹ 资源名」返回、下面一堆分集卡片，当前集高亮），
/// 底部固定显示「当前： 集名 · N 条」。没有任何可用弹幕源时只显示原版
/// 空态说明。
class DanmakuPickPanel extends StatefulWidget {
  const DanmakuPickPanel({
    super.key,
    required this.initialQuery,
    required this.onSearch,
    required this.searching,
    required this.error,
    required this.animes,
    required this.expandedTitle,
    required this.onToggleAnime,
    required this.pickingId,
    required this.currentEpisodeId,
    required this.onPickEpisode,
    required this.currentLabel,
    required this.onClose,
    this.hasSource = true,
  });

  /// 第一次打开时搜索框里的词（当前片名）。
  final String initialQuery;

  final ValueChanged<String> onSearch;

  /// 正在向弹幕源搜索 / 正在取某一集弹幕。
  final bool searching;

  final String? error;
  final List<DanmakuAnime> animes;
  final String? expandedTitle;
  final ValueChanged<String> onToggleAnime;

  /// 正在取弹幕的那一集（行尾显示转圈）。
  final int? pickingId;

  /// 当前正在显示的那一集（高亮 + 打勾）。
  final int? currentEpisodeId;

  final void Function(DanmakuAnime anime, DanmakuMatch match) onPickEpisode;

  /// 底部「当前： xxx · N 条」文字，没有当前匹配时为 null。
  final String? currentLabel;

  final VoidCallback onClose;

  /// 是否有可用的弹幕源；没有时只显示原版空态。
  final bool hasSource;

  @override
  State<DanmakuPickPanel> createState() => _DanmakuPickPanelState();
}

class _DanmakuPickPanelState extends State<DanmakuPickPanel> {
  late final TextEditingController _query =
      TextEditingController(text: widget.initialQuery);

  @override
  void didUpdateWidget(covariant DanmakuPickPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialQuery != widget.initialQuery &&
        widget.initialQuery.isNotEmpty &&
        _query.text != widget.initialQuery) {
      _query.text = widget.initialQuery;
    }
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _submit() => widget.onSearch(_query.text.trim());

  DanmakuAnime? _expandedAnime() {
    final title = widget.expandedTitle;
    if (title == null) return null;
    for (final anime in widget.animes) {
      if (anime.title == title) return anime;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final expanded = _expandedAnime();
    return PlayerPanelShell(
      width: 360,
      fillHeight: true,
      scrollable: false,
      framed: false,
      radius: const BorderRadius.horizontal(left: Radius.circular(16)),
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(),
          if (!widget.hasSource)
            Expanded(child: _emptyState())
          else if (expanded != null) ...[
            Expanded(child: _episodesView(expanded)),
            if (widget.currentLabel != null) _currentFooter(),
          ] else ...[
            _searchBox(),
            Expanded(child: _worksView()),
            if (widget.currentLabel != null) _currentFooter(),
          ],
        ],
      ),
    );
  }

  Widget _header() {
    final topInset = MediaQuery.maybeOf(context)?.padding.top ?? 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(18, 16 + topInset, 8, 10),
      child: Row(
      children: [
        const Expanded(
          child: Text(
            '选择弹幕',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
        InkWell(
          key: const Key('danmaku_pick_close'),
          onTap: widget.onClose,
          overlayColor: playerPanelInkOverlay,
          borderRadius: BorderRadius.circular(LcbRadius.sm),
          child: const Padding(
            padding: EdgeInsets.all(8),
            child: Icon(Icons.close, size: 20, color: Colors.white),
          ),
        ),
      ],
    ),
    );
  }

  Widget _emptyState() => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
    child: Text(
      '还没有可用的弹幕源。\n请先到 设置 › 弹幕源 添加弹幕服务器地址。',
      style: TextStyle(
        fontSize: LcbType.body,
        height: 1.6,
        color: LcbColors.quietLabel,
      ),
    ),
  );

  Widget _searchBox() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
    child: Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(LcbRadius.control),
      ),
      child: Row(
        children: [
          Icon(Icons.search, size: 16, color: LcbColors.quietLabel),
          const SizedBox(width: 6),
          Expanded(
            child: TextField(
              key: const Key('danmaku_pick_query'),
              controller: _query,
              onSubmitted: (_) => _submit(),
              textInputAction: TextInputAction.search,
              style: const TextStyle(fontSize: LcbType.body, color: Colors.white),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
                hintText: '搜索弹幕资源',
                hintStyle: TextStyle(
                  fontSize: LcbType.body,
                  color: LcbColors.quietLabel,
                ),
              ),
            ),
          ),
          InkWell(
            key: const Key('danmaku_pick_go'),
            onTap: _submit,
            overlayColor: playerPanelInkOverlay,
            borderRadius: BorderRadius.circular(LcbRadius.sm),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                Icons.arrow_forward,
                size: 16,
                color: LcbColors.quietLabel,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _worksView() {
    if (widget.searching) {
      // 搜索中整块抽屉留白，转圈与提示放在正中（原来靠左贴着抽屉边）。
      return Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white70,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '正在搜索弹幕源…',
              style: TextStyle(fontSize: LcbType.body, color: LcbColors.quietLabel),
            ),
          ],
        ),
      );
    }
    if (widget.error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Text(
          widget.error!,
          style: TextStyle(
            fontSize: LcbType.body,
            height: 1.5,
            color: LcbColors.quietLabel,
          ),
        ),
      );
    }
    if (widget.animes.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Text(
          '没有搜到相关弹幕，换个片名试试。',
          style: TextStyle(fontSize: LcbType.body, color: LcbColors.quietLabel),
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
            child: Text(
              '选择一个资源，再选对应的集数',
              style: TextStyle(
                fontSize: LcbType.labelSmall,
                color: LcbColors.quietLabel,
              ),
            ),
          ),
          for (final anime in widget.animes)
            _PickCard(
              onTap: () => widget.onToggleAnime(anime.title),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      anime.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: LcbType.body,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.chevron_right,
                    size: 18,
                    color: LcbColors.quietLabel,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _episodesView(DanmakuAnime anime) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      InkWell(
        key: const Key('danmaku_pick_back'),
        onTap: () => widget.onToggleAnime(anime.title),
        overlayColor: playerPanelInkOverlay,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
          child: Row(
            children: [
              const Icon(Icons.chevron_left, size: 18, color: Colors.white70),
              const SizedBox(width: 2),
              Expanded(
                child: Text(
                  anime.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: LcbType.body,
                    height: 1.35,
                    color: Colors.white70,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
        child: Text(
          '选择这一集对应的分集',
          style: TextStyle(
            fontSize: LcbType.labelSmall,
            color: LcbColors.quietLabel,
          ),
        ),
      ),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final ep in anime.episodes)
                _PickCard(
                  onTap: () => widget.onPickEpisode(anime, ep),
                  highlighted: widget.currentEpisodeId == ep.episodeId,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          ep.episodeTitle.isEmpty
                              ? '#${ep.episodeId}'
                              : ep.episodeTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: LcbType.body,
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                            color: widget.currentEpisodeId == ep.episodeId
                                ? LcbColors.primary
                                : Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (widget.pickingId == ep.episodeId)
                        const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white70,
                          ),
                        )
                      else
                        Icon(
                          Icons.chevron_right,
                          size: 18,
                          color: widget.currentEpisodeId == ep.episodeId
                              ? LcbColors.primary
                              : LcbColors.quietLabel,
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _currentFooter() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
    child: Text(
      '当前： ${widget.currentLabel}',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: LcbType.labelSmall,
        height: 1.45,
        color: LcbColors.quietLabel,
      ),
    ),
  );
}

/// 抽屉里的一张圆角卡片（资源行 / 分集行）。
class _PickCard extends StatelessWidget {
  const _PickCard({
    required this.child,
    required this.onTap,
    this.highlighted = false,
  });

  final Widget child;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 3, 14, 3),
    child: Material(
      color: highlighted
          ? LcbColors.primary.withValues(alpha: 0.2)
          : const Color(0x14FFFFFF),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        overlayColor: playerPanelInkOverlay,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: child,
        ),
      ),
    ),
  );
}
