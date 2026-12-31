import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../services/danmaku/danmaku_api.dart';
import 'player_panel_chrome.dart';

/// 「选择弹幕」面板：按片名搜索资源 → 点资源展开分集 → 点一集手动取弹幕。
/// 对应原版播放页右侧的「选择弹幕」抽屉：顶部搜索框、提示「选择一个资源，
/// 再选对应的集数」、底部显示当前匹配到的资源与条数。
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

  /// 当前正在显示的那一集（打勾）。
  final int? currentEpisodeId;

  final void Function(DanmakuAnime anime, DanmakuMatch match) onPickEpisode;

  /// 底部「当前：xxx · N 条」文字，没有当前匹配时为 null。
  final String? currentLabel;

  final VoidCallback onClose;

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

  @override
  Widget build(BuildContext context) {
    return PlayerPanelShell(
      width: 380,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    '选择弹幕',
                    style: TextStyle(
                      fontSize: LcbType.section,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
                InkWell(
                  onTap: widget.onClose,
                  borderRadius: BorderRadius.circular(LcbRadius.sm),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Icon(
                      Icons.close,
                      size: 18,
                      color: LcbColors.quietLabel,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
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
                      style: const TextStyle(
                        fontSize: LcbType.body,
                        color: Colors.white,
                      ),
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
          ),
          if (widget.searching)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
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
                    style: TextStyle(
                      fontSize: LcbType.body,
                      color: LcbColors.quietLabel,
                    ),
                  ),
                ],
              ),
            )
          else if (widget.error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(
                widget.error!,
                style: TextStyle(
                  fontSize: LcbType.body,
                  height: 1.5,
                  color: LcbColors.quietLabel,
                ),
              ),
            )
          else if (widget.animes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(
                '没有搜到相关资源，换个片名再试',
                style: TextStyle(
                  fontSize: LcbType.body,
                  color: LcbColors.quietLabel,
                ),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
              child: Text(
                '选择一个资源，再选对应的集数',
                style: TextStyle(
                  fontSize: LcbType.labelSmall,
                  color: LcbColors.quietLabel,
                ),
              ),
            ),
            for (final anime in widget.animes) ...[
              InkWell(
                onTap: () => widget.onToggleAnime(anime.title),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          anime.title,
                          style: const TextStyle(
                            fontSize: LcbType.bodyLarge,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Icon(
                        widget.expandedTitle == anime.title
                            ? Icons.expand_less
                            : Icons.expand_more,
                        size: 18,
                        color: LcbColors.quietLabel,
                      ),
                    ],
                  ),
                ),
              ),
              if (widget.expandedTitle == anime.title) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 2, 14, 4),
                  child: Text(
                    '选择这一集对应的分集',
                    style: TextStyle(
                      fontSize: LcbType.labelSmall,
                      color: LcbColors.quietLabel,
                    ),
                  ),
                ),
                for (final ep in anime.episodes)
                  InkWell(
                    onTap: () => widget.onPickEpisode(anime, ep),
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(14, 2, 14, 2),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: widget.currentEpisodeId == ep.episodeId
                            ? const Color(0x333B82F6)
                            : const Color(0x12FFFFFF),
                        borderRadius: BorderRadius.circular(LcbRadius.sm),
                      ),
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
                                color: widget.currentEpisodeId == ep.episodeId
                                    ? LcbColors.primary
                                    : Colors.white,
                              ),
                            ),
                          ),
                          if (widget.pickingId == ep.episodeId)
                            const SizedBox(
                              width: 12,
                              height: 12,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white70,
                              ),
                            )
                          else if (widget.currentEpisodeId == ep.episodeId)
                            Icon(
                              Icons.check,
                              size: 15,
                              color: LcbColors.primary,
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ],
          ],
          if (widget.currentLabel != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Text(
                '当前：${widget.currentLabel}',
                style: TextStyle(
                  fontSize: LcbType.labelSmall,
                  height: 1.4,
                  color: LcbColors.quietLabel,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
