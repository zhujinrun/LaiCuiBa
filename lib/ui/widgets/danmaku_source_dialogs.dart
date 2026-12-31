/// 1.1.9「弹幕源」的三个添加表单。
///
/// 原版不是把所有字段塞进一个通用表单：点「添加弹幕源」先选服务器类型，
/// 再分别填 LogVar 地址、弹弹play 凭证或本机插件地址。三张表单共用同一套
/// 白色圆角外壳、浅灰输入框和整条紫色保存按钮，避免每处再拼一次。
library;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../services/danmaku/danmaku_api.dart'
    show DanmakuApi, DanmakuException, DanmakuSource;
import '../../services/danmaku/source_danmaku.dart' show danmakuTimeoutFor;
import 'lcb_dialog_shell.dart' show LcbDialogShell;
import 'remote_dialog_scope.dart' show showRemoteDialog;

/// 本机插件的两个按钮：下载（用输入框里的地址）或从本地文件导入。
enum DanmakuPluginAction { download, importFromFile }

/// 本机插件弹框的选择：动作 + 输入框里的地址。
class DanmakuPluginRequest {
  const DanmakuPluginRequest(this.action, this.url);

  final DanmakuPluginAction action;
  final String url;
}

/// 保存前试搜一次的测试接缝：`null` 表示可用，否则返回给用户看的原因。
///
/// 真实实现会连一次源（[probeDanmakuSource]），widget 测试里替换成恒可用的
/// 假实现，避免连不到网络把用例挂住。
Future<String?> Function(DanmakuSource source)? debugDanmakuSourceProbe;

/// 保存前用《凡人修仙传》第 1 集试搜一次，确认地址是 dandanplay 兼容服务。
Future<String?> probeDanmakuSource(DanmakuSource source) async {
  final override = debugDanmakuSourceProbe;
  if (override != null) return override(source);
  final api = DanmakuApi(source, timeout: danmakuTimeoutFor(source));
  try {
    final matches = await api.searchEpisodes('凡人修仙传', '1');
    if (matches.isEmpty) {
      return '试搜没有找到《凡人修仙传》第 1 集，请确认地址是 dandanplay 兼容服务';
    }
    return null;
  } on DanmakuException catch (e) {
    return '试搜失败：${e.message}';
  } catch (e) {
    return '试搜失败：$e';
  } finally {
    api.close();
  }
}

const _defaultPluginUrl =
    'https://raw.githubusercontent.com/huangxd-/ForwardWidgets/refs/heads/main/widgets/danmu_auto.js';

Future<DanmakuSource?> showLogVarSourceDialog({
  required BuildContext context,
  DanmakuSource? source,
}) =>
    showRemoteDialog<DanmakuSource>(
      context: context,
      barrierColor: const Color(0x78000000),
      builder: (_) => _LogVarSourceDialog(source: source),
    );

Future<DanmakuSource?> showDandanSourceDialog({
  required BuildContext context,
  DanmakuSource? source,
}) =>
    showRemoteDialog<DanmakuSource>(
      context: context,
      barrierColor: const Color(0x78000000),
      builder: (_) => _DandanSourceDialog(source: source),
    );

Future<DanmakuPluginRequest?> showDanmakuPluginDialog({
  required BuildContext context,
  String initialUrl = '',
}) =>
    showRemoteDialog<DanmakuPluginRequest>(
      context: context,
      barrierColor: const Color(0x78000000),
      builder: (_) => _DanmakuPluginDialog(initialUrl: initialUrl),
    );

class _SourceField extends StatefulWidget {
  const _SourceField({
    super.key,
    required this.controller,
    required this.hint,
    required this.icon,
    this.obscure = false,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final bool obscure;

  @override
  State<_SourceField> createState() => _SourceFieldState();
}

class _SourceFieldState extends State<_SourceField> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant _SourceField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final hasText = widget.controller.text.isNotEmpty;
    return Container(
      height: 48,
      padding: EdgeInsets.only(left: 16, right: hasText ? 8 : 16),
      decoration: BoxDecoration(
        color: LcbColors.dialogField,
        borderRadius: BorderRadius.circular(LcbRadius.card),
      ),
      child: Row(
        children: [
          Icon(widget.icon, size: 18, color: LcbColors.dialogQuiet),
          // ignore: prefer_const_constructors
          SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: widget.controller,
              obscureText: widget.obscure,
              decoration: InputDecoration(
                hintText: widget.hint,
                hintStyle: TextStyle(
                  fontSize: LcbType.title,
                  color: LcbColors.fieldHint,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
              style: TextStyle(
                fontSize: LcbType.title,
                color: LcbColors.dialogTitle,
              ),
            ),
          ),
          // 原版输入框右侧有清空按钮，有字才出现，点一下整行清掉。
          if (hasText)
            MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                key: const Key('danmaku_source_field_clear'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  widget.controller.clear();
                  _onTextChanged();
                },
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Icon(
                    Icons.cancel,
                    size: 18,
                    color: LcbColors.dialogQuiet,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Widget _note(String text) => Padding(
      // ignore: prefer_const_constructors
      padding: EdgeInsets.only(top: 13),
      child: Text(
        text,
        style: TextStyle(
          fontSize: LcbType.body,
          height: 1.5,
          color: LcbColors.subtleLabel,
        ),
      ),
    );

Widget _errorText(String text) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        text,
        style: const TextStyle(fontSize: LcbType.caption, color: Color(0xFFD70015)),
      ),
    );

Widget _saveButton({
  required Key key,
  required String label,
  required VoidCallback? onPressed,
}) =>
    SizedBox(
      key: key,
      height: 50,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: LcbColors.primaryDim,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LcbRadius.card),
          ),
        ),
        child: Text(label, style: const TextStyle(fontSize: LcbType.section)),
      ),
    );

class _LogVarSourceDialog extends StatefulWidget {
  const _LogVarSourceDialog({this.source});

  final DanmakuSource? source;

  @override
  State<_LogVarSourceDialog> createState() => _LogVarSourceDialogState();
}

class _LogVarSourceDialogState extends State<_LogVarSourceDialog> {
  static const _nameKey = Key('danmaku_logvar_name');
  static const _urlKey = Key('danmaku_logvar_url');
  static const _saveKey = Key('danmaku_logvar_save');

  late final TextEditingController _name = TextEditingController(
    text: widget.source?.isBuiltin == true ? '' : (widget.source?.name ?? ''),
  );
  late final TextEditingController _url = TextEditingController(
    text: widget.source?.isBuiltin == true ? '' : (widget.source?.baseUrl ?? ''),
  );
  String? _error;
  bool _checking = false;

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_checking) return;
    final url = _url.text.trim();
    if (url.isEmpty ||
        !(url.startsWith('http://') || url.startsWith('https://'))) {
      setState(() => _error = '请填写以 http:// 或 https:// 开头的地址');
      return;
    }
    final source = DanmakuSource(
      id: widget.source?.id ??
          'logvar-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
      name: _name.text.trim().isEmpty ? 'LogVar' : _name.text.trim(),
      baseUrl: DanmakuSource.stripTrailingSlash(url),
    );
    setState(() {
      _checking = true;
      _error = null;
    });
    final failure = await probeDanmakuSource(source);
    if (!mounted) return;
    if (failure != null) {
      setState(() {
        _checking = false;
        _error = failure;
      });
      return;
    }
    Navigator.of(context).pop(source);
  }

  @override
  Widget build(BuildContext context) => LcbDialogShell(
        title: '弹幕服务器',
        bottomPadding: 20,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            _SourceField(
              key: _nameKey,
              controller: _name,
              hint: '名称（可不填）',
              icon: Icons.sell_outlined,
            ),
            const SizedBox(height: 10),
            _SourceField(
              key: _urlKey,
              controller: _url,
              hint: 'http://192.168.1.2:9321/87654321',
              icon: Icons.link,
            ),
            _note('填写到 token 为止的根地址，不要带 /api/v2。保存前会试搜一次确认可用。'),
            if (_error != null) _errorText(_error!),
            const SizedBox(height: 18),
            _saveButton(
              key: _saveKey,
              label: _checking ? '正在试搜…' : '保存',
              onPressed: _checking ? null : _save,
            ),
          ],
        ),
      );
}

class _DandanSourceDialog extends StatefulWidget {
  const _DandanSourceDialog({this.source});

  final DanmakuSource? source;

  @override
  State<_DandanSourceDialog> createState() => _DandanSourceDialogState();
}

class _DandanSourceDialogState extends State<_DandanSourceDialog> {
  static const _nameKey = Key('danmaku_dandan_name');
  static const _appIdKey = Key('danmaku_dandan_app_id');
  static const _secretKey = Key('danmaku_dandan_secret');
  static const _saveKey = Key('danmaku_dandan_save');

  late final TextEditingController _name =
      TextEditingController(text: widget.source?.name ?? '');
  late final TextEditingController _appId =
      TextEditingController(text: widget.source?.appId ?? '');
  late final TextEditingController _secret =
      TextEditingController(text: widget.source?.appSecret ?? '');
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _appId.dispose();
    _secret.dispose();
    super.dispose();
  }

  void _save() {
    final appId = _appId.text.trim();
    final secret = _secret.text.trim();
    if (appId.isEmpty || secret.isEmpty) {
      setState(() => _error = '请填写 AppId 和 AppSecret');
      return;
    }
    Navigator.of(context).pop(
      DanmakuSource(
        id: widget.source?.id ?? DanmakuSource.builtin.id,
        name: _name.text.trim().isEmpty ? '弹弹play' : _name.text.trim(),
        baseUrl: DanmakuSource.officialBase,
        appId: appId,
        appSecret: secret,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LcbDialogShell(
        title: '弹弹play 开放平台',
        bottomPadding: 20,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 16),
            _SourceField(
              key: _nameKey,
              controller: _name,
              hint: '名称（可不填）',
              icon: Icons.sell_outlined,
            ),
            const SizedBox(height: 10),
            _SourceField(
              key: _appIdKey,
              controller: _appId,
              hint: 'AppId',
              icon: Icons.badge_outlined,
            ),
            const SizedBox(height: 10),
            _SourceField(
              key: _secretKey,
              controller: _secret,
              hint: 'AppSecret',
              icon: Icons.lock_outline,
              obscure: true,
            ),
            _note(
              '弹弹play 的接口要用开发者自己的应用凭证：在弹弹play 开放平台开发者中心注册并创建应用后得到 AppId 和 AppSecret。凭证只保存在本机，备份和同步不会带走 AppSecret。',
            ),
            if (_error != null) _errorText(_error!),
            const SizedBox(height: 18),
            _saveButton(key: _saveKey, label: '保存', onPressed: _save),
          ],
        ),
      );
}

class _DanmakuPluginDialog extends StatefulWidget {
  const _DanmakuPluginDialog({this.initialUrl = ''});

  final String initialUrl;

  @override
  State<_DanmakuPluginDialog> createState() => _DanmakuPluginDialogState();
}

class _DanmakuPluginDialogState extends State<_DanmakuPluginDialog> {
  late final TextEditingController _url = TextEditingController(
    text: widget.initialUrl.trim().isEmpty
        ? _defaultPluginUrl
        : widget.initialUrl.trim(),
  );

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final buttonStyle = ElevatedButton.styleFrom(
      backgroundColor: LcbColors.primaryDim,
      foregroundColor: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(LcbRadius.card)),
    );
    return LcbDialogShell(
      title: '本机弹幕插件',
      bottomPadding: 20,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          _SourceField(
            key: const Key('danmaku_plugin_url'),
            controller: _url,
            hint: _defaultPluginUrl,
            icon: Icons.link,
          ),
          _note(
            '默认是 LogVar 弹幕的插件版：不用自己搭服务器，弹幕的搜索和获取都在这台手机上完成。地址在 GitHub，直连打不开时会自动换镜像再试一次，也可以先下载好再用「从文件导入」。插件是第三方代码，只安装你信得过的；它的参数在 设置 > 组件 里改。',
          ),
          const SizedBox(height: 18),
          SizedBox(
            key: const Key('danmaku_plugin_download'),
            height: 50,
            child: ElevatedButton(
              style: buttonStyle,
              onPressed: () => Navigator.of(context).pop(
                DanmakuPluginRequest(
                  DanmakuPluginAction.download,
                  _url.text.trim(),
                ),
              ),
              child: const Text('下载并启用', style: TextStyle(fontSize: LcbType.section)),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            key: const Key('danmaku_plugin_import'),
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF0EAF9),
                foregroundColor: const Color(0xFF7C6FAE),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(LcbRadius.card),
                ),
              ),
              onPressed: () => Navigator.of(context).pop(
                DanmakuPluginRequest(
                  DanmakuPluginAction.importFromFile,
                  _url.text.trim(),
                ),
              ),
              child: const Text('从文件导入', style: TextStyle(fontSize: LcbType.section)),
            ),
          ),
        ],
      ),
    );
  }
}
