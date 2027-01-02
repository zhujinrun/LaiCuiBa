import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/store_scope.dart';
import '../../core/theme.dart';
import '../../services/subtitle/sites.dart';
import 'lcb_dialog_shell.dart';
import 'package:lai_cui_ba/ui/widgets/remote_dialog_scope.dart';
import 'remote_focusable.dart';
import 'settings_row_layout.dart';

/// 「自定义搜索源」分组：原是 设置 > 播放 > 字幕 > 字幕网站 子页，现嵌在
/// 账号管理 > 字幕网站 页内（原版的全部字幕功能都在账号管理）。原版没有
/// 内置可用站点，只有配置入口和一句说明；没配时在播放页也说「没有可用的
/// 字幕网站，点这里设置」，而不是塞假结果。
class SubtitleSitesSettings extends StatefulWidget {
  const SubtitleSitesSettings({super.key});

  @override
  State<SubtitleSitesSettings> createState() => _SubtitleSitesSettingsState();
}

class _SubtitleSitesSettingsState extends State<SubtitleSitesSettings> {
  late List<SubtitleSite> _sites = _read();

  List<SubtitleSite> _read() => [
    for (final raw in StoreScope.of(context).settings.subtitleSites)
      if ((raw['id'] as String?)?.isNotEmpty ?? false)
        SubtitleSite.fromJson(raw),
  ];

  void _reload() => setState(() => _sites = _read());

  Future<void> _write(List<SubtitleSite> sites) async {
    final store = StoreScope.of(context);
    await store.updateSettings(
      store.settings.copyWith(
        subtitleSites: [for (final site in sites) site.toJson()],
      ),
    );
    _reload();
  }

  Future<void> _add() async {
    final added = await showRemoteDialog<SubtitleSite>(
      context: context,
      builder: (_) => const _SubtitleSiteDialog(),
    );
    if (added == null) return;
    await _write([..._sites, added]);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _card([
          _row(
            icon: CupertinoIcons.add,
            title: '添加字幕网站',
            subtitle: '填一个搜索地址，用 {query} 代表片名',
            onTap: _add,
          ),
        ]),
        Padding(
padding: const EdgeInsets.fromLTRB(10, 12, 10, 6),
          child: Text(
            '字幕来自公开的字幕网站，仅供个人学习使用。下载后记在这一集上，下次播放自动挂上。',
            style: TextStyle(fontSize: LcbType.body, color: LcbColors.textSecondary),
          ),
        ),
        const SizedBox(height: 12),
        if (_sites.isEmpty)
          Padding(
padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 20),
            child: Text(
              '没有可用的字幕网站，点上面添加',
              style: TextStyle(fontSize: LcbType.bodyLarge, color: LcbColors.textSecondary),
            ),
          ),
        for (final site in _sites) ...[
          _card([
            _row(
              icon: CupertinoIcons.globe,
              title: site.name,
              subtitle: site.urlTemplate,
              value: '删除',
              onTap: () => _write(
                _sites.where((candidate) => candidate.id != site.id).toList(),
              ),
            ),
          ]),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _card(List<Widget> rows) => DecoratedBox(
    decoration: BoxDecoration(
      color: LcbColors.card,
      borderRadius: BorderRadius.circular(LcbRadius.panel),
    ),
    child: Column(children: rows),
  );

  Widget _row({
    required IconData icon,
    required String title,
    required String subtitle,
    String? value,
    required VoidCallback onTap,
  }) => ClickGestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: SizedBox(
      height: LcbMetrics.settingsRowHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: SettingsRowLayout(
          builder: (context, valueMaxWidth) => Row(
          children: [
            Icon(icon, size: 18, color: LcbColors.sysTeal),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: LcbType.subtitle,
                      fontWeight: FontWeight.w600,
                      color: LcbColors.text,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: LcbType.caption,
                      color: LcbColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (value != null)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: valueMaxWidth),
                child: Text(
                  value,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: LcbType.caption, color: LcbColors.sysRed),
                ),
              ),
          ],
        ),
        ),
      ),
    ),
  );
}

/// 解析「请求头」输入：每行一条 `Key: Value`，忽略空行与格式不对的行。
Map<String, String> parseSubtitleSiteHeaders(String raw) {
  final result = <String, String>{};
  for (final line in raw.split(RegExp(r'\r?\n'))) {
    final index = line.indexOf(':');
    if (index <= 0) continue;
    final key = line.substring(0, index).trim();
    final value = line.substring(index + 1).trim();
    if (key.isEmpty || value.isEmpty) continue;
    result[key] = value;
  }
  return result;
}

/// 「添加字幕网站」弹框断言锚点。
const subtitleSiteDialogShellKey = Key('subtitle_site_dialog_shell');
const subtitleSiteDialogCloseKey = Key('subtitle_site_dialog_close');
const subtitleSiteDialogConfirmKey = Key('subtitle_site_dialog_confirm');

class _SubtitleSiteDialog extends StatefulWidget {
  const _SubtitleSiteDialog();

  @override
  State<_SubtitleSiteDialog> createState() => _SubtitleSiteDialogState();
}

class _SubtitleSiteDialogState extends State<_SubtitleSiteDialog> {
  final _name = TextEditingController();
  final _url = TextEditingController();
  final _headers = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    _headers.dispose();
    super.dispose();
  }

  Widget _field({
    required String label,
    String? hint,
    required TextEditingController controller,
  }) =>
      Container(
        height: 49,
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: LcbColors.dialogField,
          borderRadius: BorderRadius.circular(LcbRadius.field),
        ),
        child: TextField(
          controller: controller,
          maxLines: 1,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            labelStyle: TextStyle(
              fontSize: LcbType.title,
              color: LcbColors.dialogQuiet,
            ),
            border: InputBorder.none,
            isDense: true,
            contentPadding: EdgeInsets.zero,
          ),
          style: TextStyle(fontSize: LcbType.title, color: LcbColors.dialogTitle),
        ),
      );

  Widget _headersField() => Container(
        height: 76,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: LcbColors.dialogField,
          borderRadius: BorderRadius.circular(LcbRadius.field),
        ),
        child: TextField(
          controller: _headers,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: '请求头（选填）',
            hintText: '每行一条，如 X-Api-Key: demo-key',
            labelStyle: TextStyle(
              fontSize: LcbType.title,
              color: LcbColors.dialogQuiet,
            ),
            border: InputBorder.none,
            isDense: true,
            contentPadding: EdgeInsets.zero,
          ),
          style: TextStyle(fontSize: LcbType.title, color: LcbColors.dialogTitle),
        ),
      );

  void _save() {
    final url = _url.text.trim();
    final name = _name.text.trim();
    if (name.isEmpty || !url.startsWith('http')) return;
    Navigator.of(context).pop(
      SubtitleSite(
        id: 'site-${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        urlTemplate: url,
        headers: parseSubtitleSiteHeaders(_headers.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LcbDialogShell(
      shellKey: subtitleSiteDialogShellKey,
      closeKey: subtitleSiteDialogCloseKey,
      title: '添加字幕网站',
      bottomPadding: 20,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: LcbDialogShell.titleGap),
          _field(label: '名称', controller: _name),
          const SizedBox(height: 10),
          _field(
            label: '搜索地址',
            hint: 'https://example.com/api?q={query}',
            controller: _url,
          ),
          const SizedBox(height: 10),
          _headersField(),
          const SizedBox(height: 22),
          LcbDialogButton(
            key: subtitleSiteDialogConfirmKey,
            label: '保存',
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
