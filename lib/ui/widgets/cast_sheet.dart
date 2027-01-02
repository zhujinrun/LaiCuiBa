/// 1.1.9 投屏面板：播放页居中暗色外壳，分组「DLNA 设备」+「重新搜索」行 +
/// 原版提示；安卓端还有「系统投屏（屏幕镜像）」入口。
///
/// 发现是真 SSDP，找不到设备就说原版那两句话，不列假设备：
/// 无局域网时「手机没有连接 Wi-Fi，找不到同一局域网里的电视」；
/// 有局域网但无设备时「没有找到设备。请确认电视/盒子和手机连着同一个 Wi-Fi…」。
library;

import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../services/cast/dlna.dart';
import '../../services/system_cast.dart';
import 'package:lai_cui_ba/ui/widgets/remote_dialog_scope.dart';
import 'player_panel_chrome.dart';
import 'remote_focusable.dart';

typedef CastDiscovery = Future<List<DlnaDevice>> Function({Duration timeout});

/// 投屏设备列表。发现是真 SSDP，找不到设备就说原版那句话，不列假设备。
Future<DlnaDevice?> showCastSheet(
  BuildContext context, {
  CastDiscovery? discovery,
  Future<bool> Function()? hasLan,
  bool? showSystemCast,
}) => showRemoteDialog<DlnaDevice>(
  context: context,
  // PlayerPanelShell 自身不带居中容器（在播放页里由 Center 定位），
  // 作为独立弹框打开时补一层透明 Dialog，否则会被 DialogRoute 拉满全屏。
  builder: (_) => Dialog(
    backgroundColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
    child: _CastSheet(
      discovery: discovery ?? Dlna.discover,
      hasLan: hasLan ?? _defaultHasLan,
      showSystemCast: showSystemCast ?? Platform.isAndroid,
    ),
  ),
);

Future<bool> _defaultHasLan() async {
  try {
    final interfaces = await NetworkInterface.list(
      includeLoopback: false,
      type: InternetAddressType.IPv4,
    );
    // 安卓蜂窝（rmnet*/ccmni*）与 VPN（tun*/ppp*）也有 IPv4 地址，但它们不是
    // 电视所在的局域网；只认 Wi-Fi（wlan*）与有线（eth*），否则「没有连接 Wi-Fi」
    // 的提示几乎永远不会出现。其他平台沿用「存在非回环 IPv4 网卡」判断。
    if (Platform.isAndroid) {
      return interfaces.any(
        (item) =>
            item.addresses.isNotEmpty &&
            (item.name.startsWith('wlan') || item.name.startsWith('eth')),
      );
    }
    return interfaces.any((item) => item.addresses.isNotEmpty);
  } on Object {
    // 拿不到网卡信息时不误报「没有连接 Wi-Fi」。
    return true;
  }
}

class _CastSheet extends StatefulWidget {
  const _CastSheet({
    required this.discovery,
    required this.hasLan,
    required this.showSystemCast,
  });

  final CastDiscovery discovery;
  final Future<bool> Function() hasLan;
  final bool showSystemCast;

  @override
  State<_CastSheet> createState() => _CastSheetState();
}

class _CastSheetState extends State<_CastSheet> {
  List<DlnaDevice> _devices = const [];
  String? _error;
  bool _loading = true;
  bool _hasLan = true;
  String? _systemCastError;

  @override
  void initState() {
    super.initState();
    _checkLan();
    _discover();
  }

  Future<void> _checkLan() async {
    final hasLan = await widget.hasLan();
    if (mounted) setState(() => _hasLan = hasLan);
  }

  Future<void> _discover() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final devices = await widget.discovery();
      if (!mounted) return;
      setState(() {
        _devices = devices;
        _loading = false;
      });
    } on DlnaException catch (error) {
      if (!mounted) return;
      setState(() {
        _devices = const [];
        _error = error.message;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _devices = const [];
        _error = '投屏发现失败，请检查网络后重试';
        _loading = false;
      });
    }
  }

  Future<void> _openSystemCast() async {
    setState(() => _systemCastError = null);
    final opened = await SystemCast.openSettings();
    if (!mounted) return;
    if (opened) {
      Navigator.of(context).pop();
    } else {
      setState(() => _systemCastError = '没有找到系统投屏入口，请在手机控制中心里打开“投屏”');
    }
  }

  String get _hint {
    if (!_hasLan) return '手机没有连接 Wi-Fi，找不到同一局域网里的电视';
    if (_error != null) return _error!;
    if (_loading || _devices.isNotEmpty) {
      return '电视直接播放视频地址，手机可以锁屏或去做别的事。';
    }
    return '没有找到设备。请确认电视/盒子和手机连着同一个 Wi-Fi，并已打开 DLNA（多屏互动、无线投屏）功能。';
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.maybeOf(context)?.size.height ?? 720;
    return PlayerPanelShell(
      width: 400,
      maxHeight: (screen - 72).clamp(320.0, 760.0),
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PlayerPanelHeader(
            title: '投屏',
            onClose: () => Navigator.of(context).pop(),
            closeKey: const Key('cast_panel_close'),
          ),
          const PanelGroupHeader('DLNA 设备'),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _CastRow(
              icon: Icons.refresh,
              label: _loading ? '正在搜索...' : '重新搜索',
              loading: _loading,
              onTap: _loading ? null : _discover,
            ),
          ),
          if (_devices.isNotEmpty) ...[
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 220),
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: _devices.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, index) {
                  final device = _devices[index];
                  return _CastRow(
                    icon: Icons.cast,
                    label: device.name,
                    onTap: () => Navigator.of(context).pop(device),
                  );
                },
              ),
            ),
          ],
          PanelNote(_hint),
          if (widget.showSystemCast) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _CastRow(
                icon: Icons.screen_share,
                label: '系统投屏（屏幕镜像）',
                circleColor: const Color(0xFFFE2C55),
                onTap: _openSystemCast,
              ),
            ),
            if (_systemCastError != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                child: Text(
                  _systemCastError!,
                  style: TextStyle(
                    fontSize: LcbType.labelSmall,
                    height: 1.5,
                    color: LcbColors.primary,
                  ),
                ),
              )
            else
              const PanelNote('把整个手机屏幕镜像到支持 Miracast / 小米投屏的电视上，画面和声音跟手机同步。'),
          ],
        ],
      ),
    );
  }
}

/// 投屏列表行：与播放页内核面板等共用暗色卡片配色，保留圆形图标与右箭头。
class _CastRow extends StatefulWidget {
  const _CastRow({
    required this.icon,
    required this.label,
    this.circleColor,
    this.loading = false,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final Color? circleColor;
  final bool loading;
  final VoidCallback? onTap;

  @override
  State<_CastRow> createState() => _CastRowState();
}

class _CastRowState extends State<_CastRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    const base = Color(0xFF26262A);
    return MouseRegion(
      cursor: widget.onTap == null
          ? SystemMouseCursors.basic
          : SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: ClickGestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          height: 52,
          padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
          decoration: BoxDecoration(
            color: _hover
                ? Color.alphaBlend(const Color(0x14FFFFFF), base)
                : base,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: widget.circleColor ?? const Color(0x33FFFFFF),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Icon(widget.icon, size: 18, color: Colors.white),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              if (widget.loading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0x99FFFFFF),
                  ),
                )
              else
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: Color(0x99FFFFFF),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
