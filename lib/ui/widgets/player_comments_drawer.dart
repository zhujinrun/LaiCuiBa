/// 播放页专属「评论」抽屉：与「选择弹幕」共用右侧通栏暗色外壳。
///
/// 内容沿用 1.1.9 顶栏评论的豆瓣公开短评链路（免登录、热度排序、
/// 更换条目、滚动加载更多）；Bangumi 未接入个人令牌时保持诚实空态。
/// 详情页的公共 `comments_dialog.dart` 不受本文件影响。
library;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../services/douban_comments.dart';
import 'player_panel_chrome.dart';
import 'poster_art.dart';
import 'remote_focusable.dart';

const commentsDrawerCloseKey = Key('comments_drawer_close');

/// 播放页右侧通栏评论抽屉。
class CommentsDrawer extends StatefulWidget {
  const CommentsDrawer({
    super.key,
    required this.title,
    this.year,
    this.posterUrl,
    this.initialDoubanId,
    this.initialDoubanKind,
    required this.onClose,
  });

  final String title;
  final int? year;
  final String? posterUrl;
  final String? initialDoubanId;
  final String? initialDoubanKind;
  final VoidCallback onClose;

  @override
  State<CommentsDrawer> createState() => _CommentsDrawerState();
}

class _CommentsDrawerState extends State<CommentsDrawer> {
  final _service = DoubanCommentsService.instance;

  // 原版默认停在「豆瓣」标签。
  int _source = 1;
  int _sort = 0;
  bool _descending = true;
  bool _loading = false;
  bool _loadingMore = false;
  String _error = '';
  String _loadMoreError = '';
  bool _pickingSubject = false;
  List<DoubanSubject> _suggestions = const [];
  DoubanSubject? _subject;
  List<DoubanComment> _comments = const [];
  int _total = 0;

  @override
  void initState() {
    super.initState();
    if (widget.title.trim().isNotEmpty) _prepareSubject();
  }

  Future<void> _prepareSubject() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      DoubanSubject? subject;
      if (widget.initialDoubanId != null &&
          widget.initialDoubanId!.trim().isNotEmpty) {
        subject = DoubanSubject(
          id: widget.initialDoubanId!.trim(),
          kind: widget.initialDoubanKind == 'tv' ? 'tv' : 'movie',
          title: widget.title,
          year: widget.year,
          poster: widget.posterUrl,
        );
      } else {
        subject = await _service.resolve(widget.title, year: widget.year);
        if (subject != null && subject.poster == null) {
          subject = subject.copyWith(poster: widget.posterUrl);
        }
      }
      if (!mounted) return;
      setState(() => _subject = subject);
      if (subject != null) {
        await _loadComments(subject);
      } else {
        setState(() => _loading = false);
      }
    } on Object {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '豆瓣短评暂时无法读取，请稍后重试';
        });
      }
    }
  }

  bool get _needsLoginHint => _source == 1 && _sort == 1 && _subject != null;

  List<DoubanComment> get _visibleComments =>
      _descending ? _comments : _comments.reversed.toList(growable: false);

  Future<void> _loadComments(DoubanSubject subject) async {
    setState(() {
      _loading = true;
      _loadingMore = false;
      _error = '';
      _loadMoreError = '';
    });
    try {
      final page = await _service.fetch(subject);
      if (!mounted) return;
      setState(() {
        _comments = page.comments;
        _total = page.comments.isEmpty ? 0 : page.total;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '豆瓣短评暂时无法读取，请稍后重试';
      });
    }
  }

  Future<void> _loadMore(DoubanSubject subject) async {
    if (_loading || _loadingMore || _error.isNotEmpty) return;
    if (_total > 0 && _comments.length >= _total) return;
    setState(() {
      _loadingMore = true;
      _loadMoreError = '';
    });
    try {
      final page = await _service.fetch(
        subject,
        start: _comments.length,
        count: DoubanCommentsService.pageSize,
      );
      if (!mounted) return;
      final existing = _comments.map((item) => item.id).toSet();
      final added = <DoubanComment>[];
      for (final item in page.comments) {
        if (existing.add(item.id)) added.add(item);
      }
      setState(() {
        _comments = [..._comments, ...added];
        _total = added.isEmpty ? _comments.length : page.total;
        _loadingMore = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        _loadMoreError = '加载更多失败';
      });
    }
  }

  Future<void> _openSubjectPicker() async {
    if (widget.title.trim().isEmpty) return;
    setState(() {
      _pickingSubject = true;
      _loading = true;
      _error = '';
    });
    try {
      final list = await _service.suggest(widget.title);
      if (!mounted) return;
      setState(() {
        _suggestions = list;
        _loading = false;
      });
    } on Object {
      if (mounted) {
        setState(() {
          _suggestions = const [];
          _loading = false;
          _error = '更换失败，请稍后重试';
        });
      }
    }
  }

  void _pickSubject(DoubanSubject subject) {
    setState(() {
      _pickingSubject = false;
      _subject = subject;
    });
    _loadComments(subject);
  }

  void _selectSort(int sort) {
    final subject = _subject;
    setState(() => _sort = sort);
    // 时间排序只对登录用户开放，未登录会被豆瓣静默回落为热门排序；
    // 本抽屉不内置 Cookie 登录，点「时间」只显示提示，不发 time 请求。
    if (sort == 1) return;
    if (_comments.isNotEmpty || _error.isNotEmpty) {
      _loadComments(subject!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasQuery = widget.title.trim().isNotEmpty;
    return PlayerDrawerShell(
      title: '评论',
      onClose: widget.onClose,
      closeKey: commentsDrawerCloseKey,
      width: 480,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _filterBar(),
          const SizedBox(height: 12),
          if (!hasQuery || _source == 0)
            Expanded(child: _centerMessage('还没有人评论'))
          else if (_pickingSubject)
            Expanded(child: _subjectPickerView())
          else
            Expanded(child: _doubanView()),
        ],
      ),
    );
  }

  Widget _filterBar() => Padding(
    padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
    child: Row(
      children: [
        _Chip(
          label: 'Bangumi',
          selected: _source == 0,
          onTap: () => setState(() {
            _source = 0;
            _pickingSubject = false;
          }),
        ),
        const SizedBox(width: 8),
        _Chip(
          label: '豆瓣',
          selected: _source == 1,
          onTap: () => setState(() {
            _source = 1;
            _pickingSubject = false;
          }),
        ),
        const Spacer(),
        Tooltip(
          message: '热度按已加载的排序',
          child: _SortChip(
            label: '热度',
            selected: _sort == 0,
            onTap: () => _selectSort(0),
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: '用于查看按时间排序的最新短评。',
          child: _SortChip(
            label: '时间',
            selected: _sort == 1,
            onTap: () => _selectSort(1),
          ),
        ),
        const SizedBox(width: 8),
        Tooltip(
          message: _descending ? '倒序（点击改为正序）' : '正序（点击改为倒序）',
          child: ClickGestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _descending = !_descending),
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: const Color(0x1FFFFFFF),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                _descending ? CupertinoIcons.sort_down : CupertinoIcons.sort_up,
                size: 14,
                color: LcbColors.quietLabel,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _centerMessage(String message, {VoidCallback? onRetry}) => Center(
    child: (_loading && _comments.isEmpty)
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: LcbColors.primaryDim,
            ),
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.chat_bubble_outline,
                size: 36,
                color: LcbColors.quietLabel.withValues(alpha: 0.6),
              ),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: LcbType.title,
                  color: LcbColors.quietLabel,
                ),
              ),
              if (onRetry != null) ...[
                const SizedBox(height: 10),
                ClickGestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onRetry,
                  child: Text(
                    '重试',
                    style: TextStyle(
                      fontSize: LcbType.caption,
                      color: LcbColors.primary,
                    ),
                  ),
                ),
              ],
            ],
          ),
  );

  Widget _subjectPickerView() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
        child: Row(
          children: [
            ClickGestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _pickingSubject = false),
              child: Row(
                children: [
                  const Icon(
                    Icons.chevron_left,
                    size: 18,
                    color: Colors.white70,
                  ),
                  Text(
                    '返回评论',
                    style: TextStyle(
                      fontSize: LcbType.caption,
                      color: LcbColors.primary,
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Text(
              '更换豆瓣条目',
              style: TextStyle(
                fontSize: LcbType.caption,
                color: LcbColors.quietLabel,
              ),
            ),
          ],
        ),
      ),
      Expanded(
        child: _loading
            ? Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: LcbColors.primaryDim,
                  ),
                ),
              )
            : _suggestions.isEmpty
            ? _centerMessage(_error.isNotEmpty ? _error : '没有找到这部作品的评论')
            : ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: _suggestions.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, color: Color(0x1FFFFFFF)),
                itemBuilder: (_, index) {
                  final entry = _suggestions[index];
                  return ClickGestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _pickSubject(entry),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: SizedBox(
                              width: 30,
                              height: 42,
                              child: PosterArt(image: entry.poster),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: LcbType.body,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  [
                                    if (entry.year != null) '${entry.year}',
                                    if (entry.episode != null)
                                      '${entry.episode} 集',
                                    entry.kind == 'tv' ? '剧集' : '电影',
                                  ].join(' · '),
                                  style: TextStyle(
                                    fontSize: LcbType.caption,
                                    color: LcbColors.quietLabel,
                                  ),
                                ),
                              ],
                            ),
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

  Widget _doubanView() {
    final subject = _subject;
    if (_loading && subject == null) {
      return _centerMessage('正在查找作品…');
    }
    if (subject == null) {
      return _centerMessage(
        _error.isEmpty ? '没有找到这部作品的评论' : _error,
        onRetry: _error.isNotEmpty ? _prepareSubject : null,
      );
    }
    if (_needsLoginHint) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _subjectHeader(subject),
          const SizedBox(height: 16),
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    CupertinoIcons.person_crop_circle_badge_exclam,
                    size: 44,
                    color: LcbColors.quietLabel,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '豆瓣只对登录用户开放按时间排序的短评',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: LcbType.body,
                      color: LcbColors.quietLabel,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _subjectHeader(subject),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
          child: Text(
            _total > 0
                ? '共 $_total 条 · 已加载 ${_comments.length} 条'
                : '已加载 ${_comments.length} 条',
            style: TextStyle(
              fontSize: LcbType.caption,
              color: LcbColors.quietLabel,
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? Center(
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: LcbColors.primaryDim,
                    ),
                  ),
                )
              : _error.isNotEmpty
              ? _centerMessage(_error, onRetry: () => _loadComments(subject))
              : _comments.isEmpty
              ? _centerMessage('还没有人评论')
              : NotificationListener<ScrollNotification>(
                  onNotification: (notification) {
                    if (notification is ScrollUpdateNotification &&
                        notification.metrics.extentAfter < 160) {
                      _loadMore(subject);
                    }
                    return false;
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    itemCount: _visibleComments.length + 1,
                    separatorBuilder: (_, __) =>
                        const Divider(height: 1, color: Color(0x1FFFFFFF)),
                    itemBuilder: (_, index) {
                      if (index == _visibleComments.length) {
                        return _loadMoreFooter();
                      }
                      return _CommentTile(comment: _visibleComments[index]);
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _loadMoreFooter() {
    if (_loadingMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: LcbColors.primaryDim,
            ),
          ),
        ),
      );
    }
    if (_loadMoreError.isNotEmpty) {
      return Center(
        child: ClickGestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            final subject = _subject;
            if (subject != null) _loadMore(subject);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              '$_loadMoreError，点击重试',
              style: TextStyle(
                fontSize: LcbType.caption,
                color: LcbColors.primary,
              ),
            ),
          ),
        ),
      );
    }
    if (_total > 0 && _comments.length >= _total) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: Text(
            '没有更多了',
            style: TextStyle(
              fontSize: LcbType.caption,
              color: LcbColors.quietLabel,
            ),
          ),
        ),
      );
    }
    return const SizedBox(height: 24);
  }

  Widget _subjectHeader(DoubanSubject subject) {
    final subtitle = [
      if (subject.year != null) '${subject.year}',
      if (subject.episode != null && subject.episode!.isNotEmpty)
        '${subject.episode} 集',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 0),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0x1FFFFFFF),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  width: 34,
                  height: 46,
                  child: PosterArt(image: subject.poster ?? widget.posterUrl),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subject.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: LcbType.body,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: LcbType.caption,
                        color: LcbColors.quietLabel,
                      ),
                    ),
                  ],
                ),
              ),
              ClickGestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _openSubjectPicker,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  child: Text(
                    '更换',
                    style: TextStyle(
                      fontSize: LcbType.caption,
                      color: LcbColors.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment});

  final DoubanComment comment;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipOval(
          child: SizedBox(
            width: 28,
            height: 28,
            child: comment.avatarUrl.isNotEmpty
                ? PosterArt(image: comment.avatarUrl)
                : Container(
                    color: const Color(0x1FFFFFFF),
                    alignment: Alignment.center,
                    child: Icon(
                      CupertinoIcons.person,
                      size: 15,
                      color: LcbColors.quietLabel,
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      comment.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: LcbType.caption,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _Stars(count: comment.stars),
                  const Spacer(),
                  Icon(
                    Icons.thumb_up_alt_outlined,
                    size: 12,
                    color: LcbColors.quietLabel,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '${comment.voteCount}',
                    style: TextStyle(
                      fontSize: LcbType.caption,
                      color: LcbColors.quietLabel,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                comment.relativeTime(),
                style: TextStyle(fontSize: 10.5, color: LcbColors.quietLabel),
              ),
              const SizedBox(height: 5),
              Text(
                comment.comment,
                style: const TextStyle(
                  fontSize: LcbType.body,
                  height: 1.45,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Stars extends StatelessWidget {
  const _Stars({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        Icon(
          Icons.star_rounded,
          size: 11,
          color: i <= count ? const Color(0xFFF5A623) : const Color(0x33FFFFFF),
        ),
    ],
  );
}

/// 抽屉顶部来源胶囊；用 ClickGestureDetector 避免桌面 hover 灰块。
class _Chip extends StatelessWidget {
  const _Chip({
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? LcbColors.primary : const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(LcbRadius.panel),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: LcbType.caption,
          fontWeight: FontWeight.w600,
          color: selected ? Colors.white : LcbColors.quietLabel,
        ),
      ),
    ),
  );
}

class _SortChip extends StatelessWidget {
  const _SortChip({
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
    child: Text(
      label,
      style: TextStyle(
        fontSize: LcbType.caption,
        color: selected ? LcbColors.primary : LcbColors.quietLabel,
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
      ),
    ),
  );
}
