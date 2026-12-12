import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_v2ray/flutter_v2ray.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const CyberVpnApp());
}

class ServerItem {
  String name;
  String protocol;
  String link;
  String group;
  int? pingMs;
  int addedAt;

  ServerItem({
    required this.name,
    required this.protocol,
    required this.link,
    this.group = 'Default',
    this.pingMs,
    int? addedAt,
  }) : addedAt = addedAt ?? DateTime.now().millisecondsSinceEpoch;

  Map<String, dynamic> toJson() => {
        'name': name,
        'protocol': protocol,
        'link': link,
        'group': group,
        'pingMs': pingMs,
        'addedAt': addedAt,
      };

  factory ServerItem.fromJson(Map<String, dynamic> j) => ServerItem(
        name: j['name'] ?? 'Server',
        protocol: j['protocol'] ?? 'vless',
        link: j['link'] ?? '',
        group: j['group'] ?? 'Default',
        pingMs: j['pingMs'],
        addedAt: j['addedAt'] ?? 0,
      );
}

class LiquidGlass extends StatefulWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? tint;
  final Color? borderColor;
  final Color? activeGlowColor;
  final double blur;
  final VoidCallback? onTap;
  final double pressScale;

  const LiquidGlass({
    super.key,
    required this.child,
    this.radius = 20,
    this.padding = const EdgeInsets.all(12),
    this.tint,
    this.borderColor,
    this.activeGlowColor,
    this.blur = 18,
    this.onTap,
    this.pressScale = 0.94,
  });

  @override
  State<LiquidGlass> createState() => _LiquidGlassState();
}

class _LiquidGlassState extends State<LiquidGlass> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (_pressed == v) return;
    setState(() => _pressed = v);
    if (v) HapticFeedback.lightImpact();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseTint = widget.tint ?? (isDark ? Colors.white.withValues(alpha: 0.09) : Colors.white.withValues(alpha: 0.58));
    final glow = widget.activeGlowColor ?? const Color(0xFF22D3EE);
    final bColor = _pressed
        ? glow.withValues(alpha: 0.95)
        : (widget.borderColor ?? (isDark ? Colors.white.withValues(alpha: 0.24) : Colors.white.withValues(alpha: 0.88)));

    final gradColors = _pressed
        ? [
            Colors.black.withValues(alpha: isDark ? 0.28 : 0.08),
            glow.withValues(alpha: isDark ? 0.28 : 0.22),
          ]
        : [
            baseTint.withValues(alpha: (baseTint.a * 1.4).clamp(0.0, 1.0)),
            baseTint.withValues(alpha: (baseTint.a * 0.6).clamp(0.0, 1.0)),
          ];

    final content = AnimatedContainer(
      duration: const Duration(milliseconds: 130),
      curve: Curves.easeOutCubic,
      transformAlignment: Alignment.center,
      transform: Matrix4.identity()
        ..setEntry(3, 2, 0.0015)
        ..translate(0.0, _pressed ? 2.5 : 0.0)
        ..rotateX(_pressed ? 0.04 : 0.0)
        ..scale(_pressed ? widget.pressScale : 1.0),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(widget.radius),
        boxShadow: _pressed
            ? [
                BoxShadow(color: glow.withValues(alpha: 0.45), blurRadius: 22, spreadRadius: 1),
                BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 4, offset: const Offset(0, 1)),
              ]
            : [
                BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.10), blurRadius: 18, offset: const Offset(0, 8)),
                BoxShadow(color: glow.withValues(alpha: 0.10), blurRadius: 12, offset: const Offset(0, -1)),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: widget.blur, sigmaY: widget.blur),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 130),
            padding: widget.padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radius),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradColors,
              ),
              border: Border.all(color: bColor, width: _pressed ? 1.8 : 1.2),
            ),
            child: widget.child,
          ),
        ),
      ),
    );

    if (widget.onTap == null) return content;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) {
        _setPressed(false);
        widget.onTap?.call();
      },
      onTapCancel: () => _setPressed(false),
      child: content,
    );
  }
}

class CyberVpnApp extends StatefulWidget {
  const CyberVpnApp({super.key});

  @override
  State<CyberVpnApp> createState() => _CyberVpnAppState();
}

class _CyberVpnAppState extends State<CyberVpnApp> {
  String _themeMode = 'dark';
  String _lang = 'fa';
  double _fontScale = 1.0;

  void _updatePrefs(String theme, String lang, double scale) {
    setState(() {
      _themeMode = theme;
      _lang = lang;
      _fontScale = scale;
    });
  }

  ThemeMode get _resolvedTheme {
    if (_themeMode == 'light') return ThemeMode.light;
    if (_themeMode == 'system') return ThemeMode.system;
    return ThemeMode.dark;
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'V2Ray Cyber Core',
      debugShowCheckedModeBanner: false,
      themeMode: _resolvedTheme,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorSchemeSeed: const Color(0xFF0284C7),
        scaffoldBackgroundColor: const Color(0xFFE2EEFA),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF22D3EE),
        scaffoldBackgroundColor: const Color(0xFF060913),
      ),
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(_fontScale)),
        child: Directionality(
          textDirection: _lang == 'fa' ? TextDirection.rtl : TextDirection.ltr,
          child: child!,
        ),
      ),
      home: CyberHomePage(
        themeMode: _themeMode,
        lang: _lang,
        fontScale: _fontScale,
        onPrefsChanged: _updatePrefs,
      ),
    );
  }
}

class CyberHomePage extends StatefulWidget {
  final String themeMode;
  final String lang;
  final double fontScale;
  final void Function(String theme, String lang, double scale) onPrefsChanged;

  const CyberHomePage({
    super.key,
    required this.themeMode,
    required this.lang,
    required this.fontScale,
    required this.onPrefsChanged,
  });

  @override
  State<CyberHomePage> createState() => _CyberHomePageState();
}

class _CyberHomePageState extends State<CyberHomePage> {
  late final FlutterV2ray _v2ray;
  V2RayStatus _status = V2RayStatus();
  List<String> _groups = ['Default'];
  List<ServerItem> _servers = [];
  String _activeGroup = 'All';
  int? _selectedIndex;
  String _countryText = 'Not Connected';
  int? _cleanPct;
  int? _livePing;
  bool _checkingIp = false;

  static final RegExp _linkRe = RegExp(
    "(?:vless|vmess|ss|trojan|https?)://[^\\s<>\"'\\u200c\\u200f]+",
    caseSensitive: false,
  );

  @override
  void initState() {
    super.initState();
    _v2ray = FlutterV2ray(
      onStatusChanged: (st) {
        if (!mounted) return;
        setState(() => _status = st);
      },
    );
    _initV2ray();
    _loadStore();
  }

  Future<void> _initV2ray() async {
    await _v2ray.initializeV2Ray();
  }

  Future<void> _loadStore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('cyber_store');
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        final g = List<String>.from(j['groups'] ?? ['Default']);
        if (!g.contains('Default')) g.insert(0, 'Default');
        final s = (j['servers'] as List? ?? [])
            .map((e) => ServerItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        setState(() {
          _groups = g;
          _servers = s;
        });
      } catch (_) {}
    }
    final t = prefs.getString('theme') ?? 'dark';
    final l = prefs.getString('lang') ?? 'fa';
    final fs = prefs.getDouble('font_scale') ?? 1.0;
    widget.onPrefsChanged(t, l, fs);
  }

  Future<void> _saveStore() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'cyber_store',
      jsonEncode({
        'groups': _groups,
        'servers': _servers.map((e) => e.toJson()).toList(),
      }),
    );
  }

  bool get _isConnected => _status.state.toUpperCase() == 'CONNECTED';
  bool get _isFa => widget.lang == 'fa';
  String _tr(String en, String fa) => _isFa ? fa : en;

  List<int> get _visibleIndices {
    final out = <int>[];
    for (int i = 0; i < _servers.length; i++) {
      if (_activeGroup == 'All' || _servers[i].group == _activeGroup) {
        out.add(i);
      }
    }
    return out;
  }

  String _formatBytes(int b) {
    double v = b.toDouble();
    for (final u in const ['B', 'KB', 'MB', 'GB']) {
      if (v < 1024 || u == 'GB') {
        return u == 'B' ? '${v.toInt()} B' : '${v.toStringAsFixed(1)} $u';
      }
      v /= 1024;
    }
    return '$b B';
  }

  Future<void> _toggleConnect([int? idxOverride]) async {
    if (_isConnected) {
      await _v2ray.stopV2Ray();
      setState(() {
        _countryText = 'Not Connected';
        _cleanPct = null;
        _livePing = null;
      });
      return;
    }

    final vis = _visibleIndices;
    final idx = idxOverride ?? _selectedIndex ?? (vis.isNotEmpty ? vis.first : null);
    if (idx == null || idx >= _servers.length) {
      _toast(_tr('Select a server first', 'ابتدا یک سرور انتخاب کنید'));
      return;
    }

    final srv = _servers[idx];
    try {
      final parsed = FlutterV2ray.parseFromURL(srv.link);
      if (await _v2ray.requestPermission()) {
        setState(() {
          _selectedIndex = idx;
          _countryText = 'Detecting...';
        });
        await _v2ray.startV2Ray(
          remark: srv.name,
          config: parsed.getFullConfiguration(),
          proxyOnly: false,
          notificationDisconnectButtonName: 'DISCONNECT',
        );
        Future.delayed(const Duration(seconds: 3), _refreshIpAndPing);
      } else {
        _toast(_tr('VPN Permission Denied', 'دسترسی VPN تایید نشد'));
      }
    } catch (e) {
      _toast('Error: $e');
    }
  }

  Future<void> _refreshIpAndPing() async {
    if (!_isConnected || _checkingIp) return;
    _checkingIp = true;
    try {
      final delay = await _v2ray.getConnectedServerDelay();
      if (mounted) setState(() => _livePing = delay);

      final client = HttpClient()..connectionTimeout = const Duration(seconds: 7);
      final req = await client.getUrl(Uri.parse('http://ip-api.com/json/?fields=status,country,countryCode,proxy,hosting,mobile,query'));
      final resp = await req.close();
      final body = await resp.transform(utf8.decoder).join();
      final j = jsonDecode(body) as Map<String, dynamic>;
      if (j['status'] == 'success') {
        final ip = j['query'] ?? '--';
        final country = j['country'] ?? 'Unknown';
        final code = j['countryCode'] ?? '--';
        int score = 100;
        bool ipapiOk = false;
        try {
          final r2 = await client.getUrl(Uri.parse('https://api.ipapi.is/?q=$ip'));
          final resp2 = await r2.close();
          final q = jsonDecode(await resp2.transform(utf8.decoder).join()) as Map<String, dynamic>;
          ipapiOk = true;
          if (q['is_tor'] == true) score -= 45;
          if (q['is_abuser'] == true) score -= 30;
          if (q['is_proxy'] == true) score -= 15;
          if (q['is_vpn'] == true) score -= 10;
          if (q['is_datacenter'] == true) score -= 10;
          if (q['is_mobile'] == true) score += 5;
        } catch (_) {}
        if (!ipapiOk) {
          if (j['hosting'] == true) score -= 14;
          if (j['proxy'] == true) score -= 22;
          if (j['mobile'] == true) score += 5;
        }
        if (delay > 600) {
          score -= 8;
        } else if (delay > 300) {
          score -= 4;
        }
        score = score.clamp(10, 100);
        if (mounted) {
          setState(() {
            _countryText = '$country ($code)';
            _cleanPct = score;
          });
        }
      }
    } catch (_) {
    } finally {
      _checkingIp = false;
    }
  }

  Future<void> _importFromText(String raw) async {
    final targetGrp = _activeGroup == 'All' ? 'Default' : _activeGroup;
    final matches = _linkRe.allMatches(raw).map((m) => m.group(0)!).toList();
    int added = 0;
    final subUrls = <String>[];

    for (var tok in matches) {
      tok = tok.replaceAll(RegExp(r'[.,;)\]}]+$'), '');
      final low = tok.toLowerCase();
      if (low.startsWith('http://') || low.startsWith('https://')) {
        if (!subUrls.contains(tok)) subUrls.add(tok);
        continue;
      }
      try {
        final p = FlutterV2ray.parseFromURL(tok);
        final proto = tok.split('://').first.toLowerCase();
        _servers.add(ServerItem(
          name: p.remark.isEmpty ? proto.toUpperCase() : p.remark,
          protocol: proto,
          link: tok,
          group: targetGrp,
        ));
        added++;
      } catch (_) {}
    }

    if (added > 0) {
      await _saveStore();
      setState(() {});
      _toast(_tr('Added $added server(s)', '$added کانفیگ اضافه شد'));
    }

    for (final sUrl in subUrls) {
      await _fetchSubIntoNewGroup(sUrl);
    }
    if (added == 0 && subUrls.isEmpty) {
      _toast(_tr('No valid links found', 'لینک معتبری پیدا نشد'));
    }
  }

  Future<void> _fetchSubIntoNewGroup(String url) async {
    try {
      final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set('User-Agent', 'v2ray-cyber-core/2.7');
      final resp = await req.close();
      final raw = (await resp.transform(utf8.decoder).join()).trim();
      String decoded = raw;
      try {
        decoded = utf8.decode(base64Decode(raw.replaceAll('\n', '').replaceAll('\r', '')));
      } catch (_) {}
      final host = Uri.tryParse(url)?.host ?? 'Sub';
      var grpName = 'Sub - $host';
      int n = 2;
      while (_groups.contains(grpName)) {
        grpName = 'Sub - $host ($n)';
        n++;
      }
      final matches = _linkRe.allMatches(decoded).map((m) => m.group(0)!).toList();
      final newItems = <ServerItem>[];
      for (final tok in matches) {
        if (tok.toLowerCase().startsWith('http')) continue;
        try {
          final p = FlutterV2ray.parseFromURL(tok);
          final proto = tok.split('://').first.toLowerCase();
          newItems.add(ServerItem(
            name: p.remark.isEmpty ? proto.toUpperCase() : p.remark,
            protocol: proto,
            link: tok,
            group: grpName,
          ));
        } catch (_) {}
      }
      if (newItems.isNotEmpty) {
        _groups.add(grpName);
        _servers.addAll(newItems);
        _activeGroup = grpName;
        await _saveStore();
        if (mounted) setState(() {});
        _toast(_tr('Imported ${newItems.length} into $grpName', '${newItems.length} کانفیگ در گروه $grpName اضافه شد'));
      }
    } catch (e) {
      _toast('Sub error: $e');
    }
  }

  Future<void> _pingAll() async {
    final vis = _visibleIndices;
    _toast(_tr('Pinging ${vis.length} server(s)...', 'در حال تست پینگ ${vis.length} سرور...'));
    for (final idx in vis) {
      try {
        final p = FlutterV2ray.parseFromURL(_servers[idx].link);
        final ms = await _v2ray.getServerDelay(config: p.getFullConfiguration());
        _servers[idx].pingMs = ms;
      } catch (_) {
        _servers[idx].pingMs = -1;
      }
      if (mounted) setState(() {});
    }
    await _saveStore();
  }

  void _sortServers(String by) {
    setState(() {
      if (by == 'name') {
        _servers.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      } else if (by == 'date') {
        _servers.sort((a, b) => b.addedAt.compareTo(a.addedAt));
      } else if (by == 'ping') {
        _servers.sort((a, b) {
          int key(int? v) => v == null ? 999998 : (v < 0 ? 999999 : v);
          return key(a.pingMs).compareTo(key(b.pingMs));
        });
      }
    });
    _saveStore();
  }

  void _showQr(ServerItem item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item.name),
        content: SizedBox(
          width: 260,
          height: 260,
          child: Center(
            child: QrImageView(
              data: item.link,
              version: QrVersions.auto,
              size: 240,
              backgroundColor: Colors.white,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: item.link));
              Navigator.pop(ctx);
              _toast(_tr('Copied!', 'کپی شد!'));
            },
            child: Text(_tr('Copy Link', 'کپی لینک')),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_tr('Close', 'بستن'))),
        ],
      ),
    );
  }

  Future<void> _showAddDialog() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(_tr('Add Links / Sub', 'افزودن لینک / ساب')),
        content: TextField(
          controller: ctrl,
          maxLines: 6,
          decoration: InputDecoration(
            hintText: _tr('Paste configs, sub URL, or mixed text...', 'لینک کانفیگ، ساب یا متن ترکیبی را اینجا بگذارید...'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(_tr('Cancel', 'انصراف'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_tr('Add', 'افزودن'))),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await _importFromText(ctrl.text.trim());
    }
  }

  Future<void> _showSettingsDialog() async {
    String t = widget.themeMode;
    String l = widget.lang;
    double fs = widget.fontScale;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(_tr('Settings', 'تنظیمات')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: l,
                decoration: InputDecoration(labelText: _tr('Language', 'زبان')),
                items: const [
                  DropdownMenuItem(value: 'fa', child: Text('فارسی')),
                  DropdownMenuItem(value: 'en', child: Text('English')),
                ],
                onChanged: (v) => setD(() => l = v ?? 'fa'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: t,
                decoration: InputDecoration(labelText: _tr('Theme', 'تم')),
                items: const [
                  DropdownMenuItem(value: 'dark', child: Text('Dark (Liquid Glass)')),
                  DropdownMenuItem(value: 'light', child: Text('Light (Liquid Glass)')),
                  DropdownMenuItem(value: 'system', child: Text('System')),
                ],
                onChanged: (v) => setD(() => t = v ?? 'dark'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(_tr('Text Size', 'اندازه متن')),
                  Expanded(
                    child: Slider(
                      value: fs,
                      min: 0.85,
                      max: 1.35,
                      divisions: 5,
                      onChanged: (v) => setD(() => fs = v),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(_tr('Cancel', 'انصراف'))),
            FilledButton(
              onPressed: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('theme', t);
                await prefs.setString('lang', l);
                await prefs.setDouble('font_scale', fs);
                widget.onPrefsChanged(t, l, fs);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(_tr('Save', 'ذخیره')),
            ),
          ],
        ),
      ),
    );
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Widget _glassTile(String label, String value, IconData icon, Color accent, {VoidCallback? onTap}) {
    return LiquidGlass(
      radius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      tint: accent.withValues(alpha: 0.12),
      borderColor: accent.withValues(alpha: 0.45),
      activeGlowColor: accent,
      onTap: onTap ?? () {},
      child: Row(
        children: [
          Icon(icon, size: 18, color: accent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: TextStyle(fontSize: 10, color: accent, fontWeight: FontWeight.w700)),
                Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vis = _visibleIndices;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cleanColor = _cleanPct == null
        ? const Color(0xFF2DD4BF)
        : (_cleanPct! >= 80 ? const Color(0xFF34D399) : (_cleanPct! >= 50 ? const Color(0xFFFBBF24) : const Color(0xFFFB7185)));

    return Scaffold(
      extendBodyBehindAppBar: true,
      drawer: Drawer(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(10),
            children: [
              ExpansionTile(
                title: Text(_tr('Add', 'افزودن')),
                initiallyExpanded: true,
                children: [
                  ListTile(
                    leading: const Icon(Icons.content_paste),
                    title: Text(_tr('Add from Clipboard', 'افزودن از کلیپ‌بورد')),
                    onTap: () async {
                      Navigator.pop(context);
                      final d = await Clipboard.getData('text/plain');
                      if (d?.text != null) await _importFromText(d!.text!);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.add_link),
                    title: Text(_tr('Add Link / Sub', 'افزودن لینک / ساب')),
                    onTap: () {
                      Navigator.pop(context);
                      _showAddDialog();
                    },
                  ),
                ],
              ),
              ExpansionTile(
                title: Text(_tr('Import / Export', 'ورودی / خروجی')),
                children: [
                  ListTile(
                    leading: const Icon(Icons.copy_all),
                    title: Text(_tr('Copy All Links', 'کپی همه لینک‌ها')),
                    onTap: () {
                      Navigator.pop(context);
                      final txt = vis.map((i) => _servers[i].link).join('\n');
                      Clipboard.setData(ClipboardData(text: txt));
                      _toast(_tr('Copied ${vis.length} links', '${vis.length} لینک کپی شد'));
                    },
                  ),
                ],
              ),
              ExpansionTile(
                title: Text(_tr('Ping', 'پینگ')),
                children: [
                  ListTile(
                    leading: const Icon(Icons.network_check),
                    title: Text(_tr('Ping All', 'پینگ همه')),
                    onTap: () {
                      Navigator.pop(context);
                      _pingAll();
                    },
                  ),
                ],
              ),
              ExpansionTile(
                title: Text(_tr('Sort', 'مرتب‌سازی')),
                children: [
                  ListTile(title: Text(_tr('By Date Added', 'بر اساس تاریخ')), onTap: () { Navigator.pop(context); _sortServers('date'); }),
                  ListTile(title: Text(_tr('By Name (A-Z)', 'بر اساس نام')), onTap: () { Navigator.pop(context); _sortServers('name'); }),
                  ListTile(title: Text(_tr('By Ping', 'بر اساس پینگ')), onTap: () { Navigator.pop(context); _sortServers('ping'); }),
                ],
              ),
              ExpansionTile(
                title: Text(_tr('Delete', 'حذف')),
                children: [
                  ListTile(
                    title: Text(_tr('Delete Dead (-1)', 'حذف خراب‌ها (-1)')),
                    onTap: () async {
                      Navigator.pop(context);
                      setState(() => _servers.removeWhere((s) => s.pingMs != null && s.pingMs! < 0));
                      await _saveStore();
                    },
                  ),
                  ListTile(
                    title: Text(_tr('Delete All', 'حذف همه')),
                    onTap: () async {
                      Navigator.pop(context);
                      setState(() => _servers.clear());
                      await _saveStore();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      body: Stack(
        children: [
          // Ambient Aurora Mesh Background for Liquid Glass Refraction
          Positioned(
            top: -80,
            left: -60,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  const Color(0xFF06B6D4).withValues(alpha: isDark ? 0.35 : 0.45),
                  Colors.transparent,
                ]),
              ),
            ),
          ),
          Positioned(
            top: 140,
            right: -70,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  const Color(0xFF8B5CF6).withValues(alpha: isDark ? 0.32 : 0.35),
                  Colors.transparent,
                ]),
              ),
            ),
          ),
          Positioned(
            bottom: -60,
            left: 40,
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  const Color(0xFF10B981).withValues(alpha: isDark ? 0.25 : 0.30),
                  Colors.transparent,
                ]),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                // Floating Liquid Glass Top Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: LiquidGlass(
                    radius: 26,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Row(
                      children: [
                        Builder(
                          builder: (ctx) => IconButton(
                            icon: const Icon(Icons.menu),
                            onPressed: () => Scaffold.of(ctx).openDrawer(),
                          ),
                        ),
                        const Text(
                          'V2RAY CYBER',
                          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: Color(0xFF22D3EE)),
                        ),
                        const Spacer(),
                        DropdownButton<String>(
                          value: _activeGroup,
                          underline: const SizedBox(),
                          items: ['All', ..._groups].map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
                          onChanged: (v) => setState(() => _activeGroup = v ?? 'All'),
                        ),
                        IconButton(icon: const Icon(Icons.settings), onPressed: _showSettingsDialog),
                      ],
                    ),
                  ),
                ),

                // Liquid Glass Circular Power Button
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: LiquidGlass(
                    radius: 80,
                    pressScale: 0.90,
                    onTap: () => _toggleConnect(),
                    padding: const EdgeInsets.all(14),
                    tint: (_isConnected ? const Color(0xFFF43F5E) : const Color(0xFF10B981)).withValues(alpha: 0.22),
                    borderColor: (_isConnected ? const Color(0xFFFB7185) : const Color(0xFF22D3EE)).withValues(alpha: 0.8),
                    activeGlowColor: _isConnected ? const Color(0xFFF43F5E) : const Color(0xFF10B981),
                    child: SizedBox(
                        width: 112,
                        height: 112,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.power_settings_new_rounded,
                              size: 40,
                              color: _isConnected ? const Color(0xFFFB7185) : const Color(0xFF34D399),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _isConnected ? _tr('DISCONNECT', 'قطع اتصال') : _tr('CONNECT', 'اتصال'),
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                            ),
                          ],
                      ),
                    ),
                  ),
                ),

                // 2x3 Liquid Glass Telemetry Bento Grid
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(child: _glassTile('TIME', _status.duration, Icons.timer_outlined, const Color(0xFFA78BFA))),
                          const SizedBox(width: 8),
                          Expanded(child: _glassTile('USED', '${_formatBytes(_status.upload)} / ${_formatBytes(_status.download)}', Icons.data_usage_rounded, const Color(0xFF38BDF8))),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _glassTile('SPEED', '${_formatBytes(_status.downloadSpeed)}/s', Icons.speed_rounded, const Color(0xFF34D399))),
                          const SizedBox(width: 8),
                          Expanded(child: _glassTile('COUNTRY', _countryText, Icons.public_rounded, const Color(0xFF818CF8), onTap: _refreshIpAndPing)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(child: _glassTile('CLEAN', _cleanPct == null ? '--%' : '$_cleanPct%', Icons.verified_user_outlined, cleanColor, onTap: _refreshIpAndPing)),
                          const SizedBox(width: 8),
                          Expanded(child: _glassTile('PING', _livePing == null ? '-- ms' : '$_livePing ms', Icons.network_ping_rounded, const Color(0xFF22D3EE), onTap: _refreshIpAndPing)),
                        ],
                      ),
                    ],
                  ),
                ),

                // Server List in Translucent Liquid Glass Cards
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    itemCount: vis.length,
                    itemBuilder: (ctx, pos) {
                      final idx = vis[pos];
                      final s = _servers[idx];
                      final isSel = _selectedIndex == idx;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: LiquidGlass(
                          radius: 18,
                          pressScale: 0.96,
                          onTap: () => setState(() => _selectedIndex = idx),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          borderColor: isSel ? const Color(0xFF22D3EE) : null,
                          activeGlowColor: const Color(0xFF22D3EE),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor: const Color(0xFF22D3EE).withValues(alpha: 0.18),
                                  child: Text(
                                    s.protocol.toUpperCase().substring(0, s.protocol.length >= 2 ? 2 : 1),
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF22D3EE)),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                                      Text('${s.protocol.toUpperCase()} · ${s.group}', style: TextStyle(fontSize: 11, color: Colors.grey.shade400)),
                                    ],
                                  ),
                                ),
                                if (s.pingMs != null)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 6),
                                    child: Text(
                                      s.pingMs! < 0 ? '-1' : '${s.pingMs} ms',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: s.pingMs! < 0 ? const Color(0xFFF43F5E) : (s.pingMs! < 170 ? const Color(0xFF34D399) : const Color(0xFFFBBF24)),
                                      ),
                                    ),
                                  ),
                                IconButton(icon: const Icon(Icons.qr_code_2_rounded), onPressed: () => _showQr(s)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
