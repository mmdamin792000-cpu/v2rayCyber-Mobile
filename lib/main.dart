import 'dart:async';
import 'dart:convert';
import 'dart:io';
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

class CyberVpnApp extends StatefulWidget {
  const CyberVpnApp({super.key});

  @override
  State<CyberVpnApp> createState() => _CyberVpnAppState();
}

class _CyberVpnAppState extends State<CyberVpnApp> {
  String _themeMode = 'dark'; // dark, light, system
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
        scaffoldBackgroundColor: const Color(0xFFF1F5F9),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: const Color(0xFF22D3EE),
        scaffoldBackgroundColor: const Color(0xFF0B0E14),
        cardColor: const Color(0xFF121722),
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
  String _countryText = 'COUNTRY: Not Connected';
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
        _countryText = 'COUNTRY: Not Connected';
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
          _countryText = 'COUNTRY: Detecting...';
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
            _countryText = 'COUNTRY: $country ($code) · $ip';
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
      req.headers.set('User-Agent', 'v2ray-cyber-core/2.6');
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
                  DropdownMenuItem(value: 'dark', child: Text('Dark (Cyber)')),
                  DropdownMenuItem(value: 'light', child: Text('Light')),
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

  Widget _badge(String text, Color border, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: border.withValues(alpha: 0.14),
        border: Border.all(color: border, width: 1.3),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vis = _visibleIndices;
    final cleanColor = _cleanPct == null
        ? const Color(0xFF14B8A6)
        : (_cleanPct! >= 80 ? const Color(0xFF10B981) : (_cleanPct! >= 50 ? const Color(0xFFF59E0B) : const Color(0xFFF43F5E)));

    return Scaffold(
      appBar: AppBar(
        title: const Text('V2RAY // CYBER CORE', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF22D3EE))),
        actions: [
          DropdownButton<String>(
            value: _activeGroup,
            underline: const SizedBox(),
            items: ['All', ..._groups].map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
            onChanged: (v) => setState(() => _activeGroup = v ?? 'All'),
          ),
          IconButton(icon: const Icon(Icons.settings), onPressed: _showSettingsDialog),
        ],
      ),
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
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _badge('TIME: ${_status.duration}', const Color(0xFF8B5CF6), const Color(0xFFC4B5FD)),
                _badge('USED: UP ${_formatBytes(_status.upload)} | DN ${_formatBytes(_status.download)}', const Color(0xFF0EA5E9), const Color(0xFF7DD3FC)),
                _badge('SPEED: ${_formatBytes(_status.uploadSpeed)}/s | ${_formatBytes(_status.downloadSpeed)}/s', const Color(0xFF10B981), const Color(0xFF6EE7B7)),
                _badge(_countryText, const Color(0xFF6366F1), const Color(0xFF93C5FD)),
                _badge('CLEAN: ${_cleanPct == null ? '--' : '$_cleanPct%'}', cleanColor, cleanColor),
                _badge('PING: ${_livePing == null ? '--' : '$_livePing ms'}', const Color(0xFF06B6D4), const Color(0xFF22D3EE)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _isConnected ? const Color(0xFFF43F5E) : const Color(0xFF10B981),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => _toggleConnect(),
                child: Text(
                  _isConnected ? _tr('DISCONNECT', 'قطع اتصال') : _tr('CONNECT', 'اتصال'),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              itemCount: vis.length,
              itemBuilder: (ctx, pos) {
                final idx = vis[pos];
                final s = _servers[idx];
                final isSel = _selectedIndex == idx;
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(color: isSel ? const Color(0xFF22D3EE) : Colors.transparent, width: 1.5),
                  ),
                  child: ListTile(
                    onTap: () => setState(() => _selectedIndex = idx),
                    leading: CircleAvatar(
                      backgroundColor: const Color(0xFF16324A),
                      child: Text(s.protocol.toUpperCase().substring(0, s.protocol.length >= 2 ? 2 : 1), style: const TextStyle(fontSize: 11, color: Color(0xFF22D3EE))),
                    ),
                    title: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${s.protocol.toUpperCase()} · ${s.group}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (s.pingMs != null)
                          Text(
                            s.pingMs! < 0 ? '-1' : '${s.pingMs} ms',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: s.pingMs! < 0 ? const Color(0xFFF43F5E) : (s.pingMs! < 170 ? const Color(0xFF10B981) : const Color(0xFFF59E0B)),
                            ),
                          ),
                        IconButton(icon: const Icon(Icons.qr_code), onPressed: () => _showQr(s)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
