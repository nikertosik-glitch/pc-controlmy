import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

const cBg = Color(0xFF000000);
const cSurface = Color(0xFF0D0D12);
const cCard = Color(0xFF14141D);
const cBorder = Color(0xFF232332);
const cPink = Color(0xFFFF6B81);
const cCyan = Color(0xFF5EE6D0);
const cGreen = Color(0xFF8FF07A);
const cAmber = Color(0xFFFFC857);
const cPurple = Color(0xFF9D7BFF);
const cMuted = Color(0xFF7E7E92);
const cText = Color(0xFFF5F5FA);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: cBg,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const PcControlApp());
}

class PcControlApp extends StatelessWidget {
  const PcControlApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PC Control',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: cBg,
        colorScheme: const ColorScheme.dark(primary: cPink, secondary: cCyan, surface: cCard),
        useMaterial3: true,
      ),
      home: const PairScreen(),
    );
  }
}

class Api {
  final String host;
  final int port;
  String token;
  Api(this.host, this.port, this.token);

  String get base => 'http://$host:$port';
  Map<String, String> get _h => {'X-Token': token};

  Future<Map<String, dynamic>> pair(String code) async {
    final r = await http
        .post(
          Uri.parse('$base/api/pair'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'code': code, 'device': 'Android'}),
        )
        .timeout(const Duration(seconds: 7));
    final body = jsonDecode(r.body);
    if (r.statusCode != 200) throw Exception(body['error'] ?? 'Неверный код');
    return Map<String, dynamic>.from(body);
  }

  Future<Map<String, dynamic>> status() async {
    final r = await http.get(Uri.parse('$base/api/status'), headers: _h).timeout(const Duration(seconds: 5));
    if (r.statusCode == 401) throw Exception('unauthorized');
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return Map<String, dynamic>.from(jsonDecode(r.body));
  }

  Future<Uint8List> screenshot({int width = 960, int quality = 60, bool cursor = true}) async {
    final r = await http
        .get(Uri.parse('$base/api/screenshot?w=$width&q=$quality&cursor=${cursor ? 1 : 0}'), headers: _h)
        .timeout(const Duration(seconds: 10));
    if (r.statusCode == 401) throw Exception('unauthorized');
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return r.bodyBytes;
  }

  Future<Map<String, dynamic>> programs() async {
    final r = await http.get(Uri.parse('$base/api/programs'), headers: _h).timeout(const Duration(seconds: 5));
    if (r.statusCode != 200) return {};
    return Map<String, dynamic>.from(jsonDecode(r.body));
  }

  Future<List<Map<String, dynamic>>> apps() async {
    final r = await http.get(Uri.parse('$base/api/apps'), headers: _h).timeout(const Duration(seconds: 5));
    if (r.statusCode != 200) return [];
    final data = jsonDecode(r.body);
    return List<Map<String, dynamic>>.from(data['apps'] ?? []);
  }

  Future<void> action(String act, [Map<String, dynamic> extra = const {}]) async {
    final r = await http
        .post(
          Uri.parse('$base/api/action'),
          headers: {'X-Token': token, 'Content-Type': 'application/json'},
          body: jsonEncode({'action': act, ...extra}),
        )
        .timeout(const Duration(seconds: 6));
    if (r.statusCode != 200) {
      String msg = 'Ошибка ${r.statusCode}';
      try {
        msg = jsonDecode(r.body)['error'] ?? msg;
      } catch (_) {}
      throw Exception(msg);
    }
  }
}

// ============================================================================
// ЭКРАН 1: ВХОД И ПРИВЯЗКА
// ============================================================================
class PairScreen extends StatefulWidget {
  const PairScreen({super.key});
  @override
  State<PairScreen> createState() => _PairScreenState();
}

class _PairScreenState extends State<PairScreen> {
  final hostC = TextEditingController();
  final portC = TextEditingController(text: '8766');
  final codeC = TextEditingController();
  String err = '';
  bool loading = false;

  @override
  void initState() {
    super.initState();
    _autoLogin();
  }

  @override
  void dispose() {
    hostC.dispose();
    portC.dispose();
    codeC.dispose();
    super.dispose();
  }

  Future<void> _autoLogin() async {
    final p = await SharedPreferences.getInstance();
    hostC.text = p.getString('host') ?? '';
    portC.text = p.getString('port') ?? '8766';
    final token = p.getString('token') ?? '';
    if (token.isNotEmpty && hostC.text.isNotEmpty) {
      setState(() => loading = true);
      try {
        final api = Api(hostC.text, int.tryParse(portC.text) ?? 8766, token);
        final s = await api.status();
        if (mounted) _openHome(api, s['name'] ?? 'PC');
        return;
      } catch (_) {}
      if (mounted) setState(() => loading = false);
    }
  }

  void _openHome(Api api, String name) {
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeScreen(api: api, pcName: name)));
  }

  Future<void> _connect() async {
    final host = hostC.text.trim();
    if (host.isEmpty) {
      setState(() => err = 'Введи IP с экрана ПК или нажми СКАН QR');
      return;
    }
    setState(() {
      loading = true;
      err = '';
    });
    try {
      final port = int.tryParse(portC.text.trim()) ?? 8766;
      final api = Api(host, port, '');
      final code = codeC.text.trim().replaceAll(' ', '');
      if (code.isNotEmpty) {
        final res = await api.pair(code);
        api.token = res['token'];
        final p = await SharedPreferences.getInstance();
        await p.setString('host', host);
        await p.setString('port', port.toString());
        await p.setString('token', api.token);
        if (mounted) _openHome(api, res['name'] ?? 'PC');
      } else {
        final p = await SharedPreferences.getInstance();
        api.token = p.getString('token') ?? '';
        if (api.token.isEmpty) throw Exception('Введи 6-значный код с экрана ПК');
        final s = await api.status();
        if (mounted) _openHome(api, s['name'] ?? 'PC');
      }
    } catch (e) {
      if (mounted) setState(() => err = e.toString().replaceAll('Exception: ', ''));
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF130E24), cBg, Color(0xFF071619)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  children: [
                    Container(
                      width: 78,
                      height: 78,
                      decoration: BoxDecoration(
                        color: cCard,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: cPink.withAlpha(180), width: 1.5),
                      ),
                      child: const Icon(Icons.desktop_windows_rounded, size: 38, color: cPink),
                    ),
                    const SizedBox(height: 14),
                    const Text('PC CONTROL',
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 2, color: cText)),
                    const SizedBox(height: 4),
                    const Text('adreson · remote deck',
                        style: TextStyle(color: cCyan, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: cSurface,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(color: cBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _FieldLabel('АДРЕС ПК (IP)'),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: hostC,
                                  style: const TextStyle(fontFamily: 'monospace', fontSize: 14, color: cText),
                                  decoration: _inputDeco('100.x.x.x / 192.168.x.x'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 1,
                                child: TextField(
                                  controller: portC,
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontFamily: 'monospace', fontSize: 14, color: cMuted),
                                  decoration: _inputDeco('8766'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          const _FieldLabel('КОД С ЭКРАНА ПК'),
                          const SizedBox(height: 6),
                          TextField(
                            controller: codeC,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 8,
                              color: cCyan,
                            ),
                            decoration: _inputDeco('000 000').copyWith(
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide(color: cPink.withAlpha(110)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: const BorderSide(color: cPink, width: 1.5),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 52,
                                  child: OutlinedButton.icon(
                                    onPressed: loading
                                        ? null
                                        : () async {
                                            final res = await Navigator.push(
                                                context, MaterialPageRoute(builder: (_) => const QrScannerPage()));
                                            if (res is String) {
                                              final parts = res.split(':');
                                              if (parts.length == 3) {
                                                hostC.text = parts[0];
                                                portC.text = parts[1];
                                                codeC.text = parts[2];
                                                _connect();
                                              }
                                            }
                                          },
                                    icon: const Icon(Icons.qr_code_scanner_rounded, color: cCyan, size: 20),
                                    label: const Text('СКАН QR',
                                        style: TextStyle(color: cCyan, fontWeight: FontWeight.w800)),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: cCard,
                                      side: const BorderSide(color: cBorder),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: SizedBox(
                                  height: 52,
                                  child: ElevatedButton(
                                    onPressed: loading ? null : _connect,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: cPink,
                                      foregroundColor: cBg,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                    ),
                                    child: loading
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(color: cBg, strokeWidth: 2.5))
                                        : const Text('ПОДКЛЮЧИТЬСЯ',
                                            style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.5)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (err.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: cPink.withAlpha(25),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: cPink.withAlpha(90)),
                              ),
                              child: Text(err,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: cPink, fontSize: 12, fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text('После первого входа код больше не понадобится',
                        style: TextStyle(color: cMuted, fontSize: 11)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDeco(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: cMuted.withAlpha(90)),
        filled: true,
        fillColor: cBg,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: cBorder)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: cBorder)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: cCyan)),
      );
}

class QrScannerPage extends StatefulWidget {
  const QrScannerPage({super.key});
  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage> {
  bool done = false;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: cBg, title: const Text('Наведи на QR на экране ПК', style: TextStyle(fontSize: 16))),
      body: MobileScanner(
        onDetect: (cap) {
          if (done) return;
          final raw = cap.barcodes.isNotEmpty ? cap.barcodes.first.rawValue : null;
          if (raw != null) {
            done = true;
            Navigator.pop(context, raw);
          }
        },
      ),
    );
  }
}

// ============================================================================
// ЭКРАН 2: ПАНЕЛЬ УПРАВЛЕНИЯ (4 ВКЛАДКИ, VALUENOTIFIER ДЛЯ FPS)
// ============================================================================
enum ScreenMode { pause, auto, live }

class HomeScreen extends StatefulWidget {
  final Api api;
  final String pcName;
  const HomeScreen({super.key, required this.api, required this.pcName});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  // Изолированные нотификаторы — обновляются без перестройки всего дерева
  final _stat = ValueNotifier<Map<String, dynamic>?>(null);
  final _online = ValueNotifier<bool>(true);
  final _pingMs = ValueNotifier<int>(0);
  final _shot = ValueNotifier<Uint8List?>(null);
  final _shotInfo = ValueNotifier<String>('Готов');
  final _mode = ValueNotifier<ScreenMode>(ScreenMode.auto);
  final _tapClick = ValueNotifier<bool>(true);
  final _cpuHist = <double>[];
  final _ramHist = <double>[];

  List<String> _programs = [];
  List<String> _sites = [];
  List<String> _custom = [];
  List<Map<String, dynamic>> _apps = [];
  bool _loadingApps = false;

  Timer? _statTimer;
  Timer? _mouseTimer;
  double _mdx = 0, _mdy = 0;
  bool _disposed = false;
  bool _loopRunning = false;

  final _typeC = TextEditingController();
  final _sayC = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchStatus();
    _fetchPrograms();
    _startStatLoop();
    _kickScreenLoop();
  }

  @override
  void dispose() {
    _disposed = true;
    _statTimer?.cancel();
    _mouseTimer?.cancel();
    _stat.dispose();
    _online.dispose();
    _pingMs.dispose();
    _shot.dispose();
    _shotInfo.dispose();
    _mode.dispose();
    _tapClick.dispose();
    _typeC.dispose();
    _sayC.dispose();
    super.dispose();
  }

  void _startStatLoop() {
    _statTimer = Timer.periodic(const Duration(seconds: 2), (_) => _fetchStatus());
  }

  Future<void> _fetchStatus() async {
    if (_disposed) return;
    final sw = Stopwatch()..start();
    try {
      final s = await widget.api.status();
      if (_disposed) return;
      _pingMs.value = sw.elapsedMilliseconds;
      _online.value = true;
      _stat.value = s;
      _cpuHist.add(((s['cpu'] ?? 0) as num).toDouble());
      _ramHist.add(((s['ram'] ?? 0) as num).toDouble());
      if (_cpuHist.length > 36) _cpuHist.removeAt(0);
      if (_ramHist.length > 36) _ramHist.removeAt(0);
    } catch (e) {
      if (_disposed) return;
      if (e.toString().contains('unauthorized')) {
        _logout();
      } else {
        _online.value = false;
      }
    }
  }

  Future<void> _kickScreenLoop() async {
    if (_loopRunning) return;
    _loopRunning = true;
    while (!_disposed) {
      final m = _mode.value;
      if (m == ScreenMode.pause) {
        await Future.delayed(const Duration(milliseconds: 250));
        continue;
      }
      await _grabFrame(width: m == ScreenMode.live ? 854 : 1080, quality: m == ScreenMode.live ? 52 : 68);
      if (_disposed) break;
      await Future.delayed(Duration(milliseconds: m == ScreenMode.live ? 120 : 1100));
    }
    _loopRunning = false;
  }

  Future<void> _grabFrame({int width = 1080, int quality = 68}) async {
    if (_disposed) return;
    final sw = Stopwatch()..start();
    try {
      final bytes = await widget.api.screenshot(width: width, quality: quality);
      if (_disposed || bytes.isEmpty) return;
      _shot.value = bytes;
      final kb = (bytes.length / 1024).round();
      _shotInfo.value = '$kb КБ · ${sw.elapsedMilliseconds} мс';
    } catch (_) {
      if (!_disposed) _shotInfo.value = 'Нет кадра';
    }
  }

  Future<void> _fetchPrograms() async {
    try {
      final res = await widget.api.programs();
      if (_disposed) return;
      setState(() {
        _programs = List<String>.from(res['programs'] ?? []);
        _sites = List<String>.from(res['sites'] ?? []);
        _custom = List<String>.from(res['buttons'] ?? []);
        if (_programs.isEmpty && _sites.isEmpty && _custom.isEmpty) {
          _programs = List<String>.from(res['items'] ?? []);
        }
      });
    } catch (_) {}
  }

  Future<void> _fetchApps() async {
    if (_loadingApps) return;
    setState(() => _loadingApps = true);
    final list = await widget.api.apps();
    if (!_disposed) {
      setState(() {
        _apps = list;
        _loadingApps = false;
      });
    }
  }

  Future<void> _logout() async {
    final p = await SharedPreferences.getInstance();
    await p.clear();
    if (mounted) {
      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const PairScreen()), (_) => false);
    }
  }

  Future<void> _act(String act, {Map<String, dynamic> extra = const {}, String? confirmTitle, String? confirmSub, bool silent = false}) async {
    if (confirmTitle != null) {
      final ok = await _confirmSheet(confirmTitle, confirmSub ?? 'Подтвердите действие');
      if (ok != true) return;
    }
    if (!silent) HapticFeedback.lightImpact();
    try {
      await widget.api.action(act, extra);
      if (!silent && mounted) _toast('Выполнено', cGreen);
      if (act == 'minimize' || act == 'open' || act == 'mouse_abs' || act == 'mouse_click') {
        Future.delayed(const Duration(milliseconds: 350), () => _grabFrame());
      }
    } catch (e) {
      if (mounted) _toast(e.toString().replaceAll('Exception: ', ''), cPink);
    }
  }

  void _toast(String msg, Color color) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 10),
        Expanded(child: Text(msg, style: const TextStyle(color: cText, fontWeight: FontWeight.w600))),
      ]),
      behavior: SnackBarBehavior.floating,
      backgroundColor: cCard,
      duration: const Duration(milliseconds: 1400),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: color.withAlpha(100))),
    ));
  }

  Future<bool?> _confirmSheet(String title, String sub) {
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: cSurface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 38, height: 4, decoration: BoxDecoration(color: cBorder, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 18),
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(color: cPink.withAlpha(30), borderRadius: BorderRadius.circular(18)),
              child: const Icon(Icons.warning_amber_rounded, color: cPink, size: 30),
            ),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: cText)),
            const SizedBox(height: 4),
            Text(sub, textAlign: TextAlign.center, style: const TextStyle(color: cMuted, fontSize: 13)),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: cBorder),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      ),
                      child: const Text('Отмена', style: TextStyle(color: cText, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: cPink,
                        foregroundColor: cBg,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      ),
                      child: const Text('Подтвердить', style: TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _sendMouseDelta(double dx, double dy) {
    _mdx += dx * 2.2;
    _mdy += dy * 2.2;
    _mouseTimer ??= Timer(const Duration(milliseconds: 70), () {
      final x = _mdx.round();
      final y = _mdy.round();
      _mdx = 0;
      _mdy = 0;
      _mouseTimer = null;
      if (x != 0 || y != 0) widget.api.action('mouse_move', {'dx': x, 'dy': y}).catchError((_) {});
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _buildAppBar(),
      body: IndexedStack(
        index: _tab,
        children: [
          _buildDeckTab(),
          _buildInputTab(),
          _buildAppsTab(),
          _buildSystemTab(),
        ],
      ),
      bottomNavigationBar: _buildNavBar(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: cBg,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 16,
      title: Row(
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: _online,
            builder: (_, ok, __) => Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: ok ? cGreen : cPink,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.pcName,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: cText)),
                ValueListenableBuilder<int>(
                  valueListenable: _pingMs,
                  builder: (_, ms, __) => Text(
                    '${widget.api.host.startsWith("100.") ? "4G / Tailscale" : "Wi-Fi"} · ${ms > 0 ? "$ms мс" : "..."}',
                    style: const TextStyle(fontSize: 11, color: cMuted, fontFamily: 'monospace'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Обновить экран',
          icon: const Icon(Icons.bolt_rounded, color: cCyan),
          onPressed: () {
            HapticFeedback.selectionClick();
            _grabFrame(width: 1280, quality: 78);
            _fetchStatus();
          },
        ),
        IconButton(
          tooltip: 'Выйти',
          icon: const Icon(Icons.logout_rounded, color: cMuted, size: 21),
          onPressed: () async {
            if (await _confirmSheet('Отключиться от ПК?', 'Придётся снова отсканировать QR-код') == true) {
              _logout();
            }
          },
        ),
      ],
    );
  }

  Widget _buildNavBar() {
    const items = [
      (Icons.dashboard_rounded, 'Пульт'),
      (Icons.touch_app_rounded, 'Ввод'),
      (Icons.apps_rounded, 'Софт'),
      (Icons.analytics_rounded, 'Система'),
    ];
    return Container(
      decoration: const BoxDecoration(color: cSurface, border: Border(top: BorderSide(color: cBorder))),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: List.generate(items.length, (i) {
              final active = _tab == i;
              return Expanded(
                child: InkWell(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _tab = i);
                    if (i == 2 && _apps.isEmpty) _fetchApps();
                  },
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(items[i].$1, size: 22, color: active ? cPink : cMuted),
                      const SizedBox(height: 3),
                      Text(items[i].$2,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                            color: active ? cText : cMuted,
                          )),
                    ],
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------------------------
  // ВКЛАДКА 1: ПУЛЬТ (СКРИНШОТ + МЕДИА + ПИТАНИЕ)
  // --------------------------------------------------------------------------
  Widget _buildDeckTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
      children: [
        // Компактная полоса телеметрии
        ValueListenableBuilder<Map<String, dynamic>?>(
          valueListenable: _stat,
          builder: (_, s, __) {
            final cpu = ((s?['cpu'] ?? 0) as num).toDouble();
            final ram = ((s?['ram'] ?? 0) as num).toDouble();
            final disk = ((s?['disk'] ?? 0) as num).toDouble();
            return Row(
              children: [
                _MiniStat('CPU', cpu, cpu > 85 ? cPink : cCyan),
                const SizedBox(width: 8),
                _MiniStat('RAM', ram, ram > 85 ? cPink : cPurple),
                const SizedBox(width: 8),
                _MiniStat('DISK', disk, disk > 90 ? cPink : cGreen),
              ],
            );
          },
        ),
        const SizedBox(height: 12),

        // Карточка живого экрана
        Container(
          decoration: BoxDecoration(color: cSurface, borderRadius: BorderRadius.circular(22), border: Border.all(color: cBorder)),
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              Row(
                children: [
                  ValueListenableBuilder<ScreenMode>(
                    valueListenable: _mode,
                    builder: (_, m, __) => Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: m == ScreenMode.live ? cPink : (m == ScreenMode.auto ? cCyan : cMuted),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          m == ScreenMode.live ? 'LIVE' : (m == ScreenMode.auto ? 'ЭКРАН' : 'ПАУЗА'),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: 1, color: cText),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ValueListenableBuilder<String>(
                    valueListenable: _shotInfo,
                    builder: (_, info, __) => Expanded(
                      child: Text(info, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: cMuted, fontFamily: 'monospace')),
                    ),
                  ),
                  // Режимы экрана
                  ValueListenableBuilder<ScreenMode>(
                    valueListenable: _mode,
                    builder: (_, m, __) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ModeChip('Пауза', m == ScreenMode.pause, cMuted, () => _mode.value = ScreenMode.pause),
                        const SizedBox(width: 4),
                        _ModeChip('Авто', m == ScreenMode.auto, cCyan, () => _mode.value = ScreenMode.auto),
                        const SizedBox(width: 4),
                        _ModeChip('LIVE', m == ScreenMode.live, cPink, () => _mode.value = ScreenMode.live),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 170, maxHeight: 240),
                  color: cBg,
                  child: ValueListenableBuilder<Uint8List?>(
                    valueListenable: _shot,
                    builder: (_, bytes, __) {
                      if (bytes == null) {
                        return const SizedBox(
                          height: 180,
                          child: Center(child: CircularProgressIndicator(color: cCyan, strokeWidth: 2)),
                        );
                      }
                      return Center(
                        child: Builder(
                          builder: (imgCtx) => GestureDetector(
                            onTapUp: (d) {
                              if (_tapClick.value) {
                                final box = imgCtx.findRenderObject() as RenderBox?;
                                if (box == null || box.size.width == 0 || box.size.height == 0) return;
                                final rx = (d.localPosition.dx / box.size.width).clamp(0.0, 1.0);
                                final ry = (d.localPosition.dy / box.size.height).clamp(0.0, 1.0);
                                _act('mouse_abs', extra: {'rx': rx, 'ry': ry, 'click': true});
                              } else {
                                _openFullscreen(bytes);
                              }
                            },
                            child: Image.memory(bytes, fit: BoxFit.contain, gaplessPlayback: true),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  ValueListenableBuilder<bool>(
                    valueListenable: _tapClick,
                    builder: (_, enabled, __) => Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _tapClick.value = !enabled;
                        },
                        child: Container(
                          height: 38,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: enabled ? cCyan.withAlpha(25) : cCard,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: enabled ? cCyan.withAlpha(110) : cBorder),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.ads_click_rounded, size: 16, color: enabled ? cCyan : cMuted),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(enabled ? 'Клик по экрану: ВКЛ' : 'Тап = приблизить',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: enabled ? cCyan : cMuted)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _SmallActionBtn(Icons.hd_rounded, 'HD', cText, () async {
                    await _grabFrame(width: 1920, quality: 88);
                    if (_shot.value != null && mounted) _openFullscreen(_shot.value!);
                  }),
                  const SizedBox(width: 6),
                  _SmallActionBtn(Icons.refresh_rounded, '', cCyan, () => _grabFrame()),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Медиа-пульт
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(color: cSurface, borderRadius: BorderRadius.circular(20), border: Border.all(color: cBorder)),
          child: Row(
            children: [
              _MediaBtn(Icons.skip_previous_rounded, () => _act('prev')),
              _MediaBtn(Icons.volume_down_rounded, () => _act('volume_down')),
              _MediaBtn(Icons.play_arrow_rounded, () => _act('playpause'), accent: cPink),
              _MediaBtn(Icons.volume_up_rounded, () => _act('volume_up')),
              _MediaBtn(Icons.volume_off_rounded, () => _act('mute'), color: cAmber),
              _MediaBtn(Icons.skip_next_rounded, () => _act('next')),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Основные действия сетка 3x2
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 1.25,
          children: [
            _ActionTile(Icons.lock_rounded, 'Блок', cPurple, () => _act('lock')),
            _ActionTile(Icons.nights_stay_rounded, 'Гасить экран', cCyan, () => _act('screen_off')),
            _ActionTile(Icons.layers_clear_rounded, 'Свернуть всё', cGreen, () => _act('minimize')),
            _ActionTile(Icons.bedtime_rounded, 'Сон', cAmber,
                () => _act('sleep', confirmTitle: 'Усыпить ПК?', confirmSub: 'Разбудить с телефона не получится')),
            _ActionTile(Icons.restart_alt_rounded, 'Перезапуск', cPink,
                () => _act('restart', confirmTitle: 'Перезагрузить ПК?', confirmSub: 'Несохранённые данные пропадут'),
                danger: true),
            _ActionTile(Icons.power_settings_new_rounded, 'Выключить', cPink,
                () => _act('shutdown', confirmTitle: 'Выключить ПК?', confirmSub: 'Компьютер выключится через 5 секунд'),
                danger: true),
          ],
        ),
        const SizedBox(height: 12),

        // Таймер выключения
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: cSurface, borderRadius: BorderRadius.circular(20), border: Border.all(color: cBorder)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.timer_outlined, size: 15, color: cMuted),
                  SizedBox(width: 6),
                  Text('ТАЙМЕР ВЫКЛЮЧЕНИЯ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cMuted, letterSpacing: 0.8)),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _TimerPill('15 мин', () => _act('timer', extra: {'minutes': 15})),
                  const SizedBox(width: 6),
                  _TimerPill('30 мин', () => _act('timer', extra: {'minutes': 30})),
                  const SizedBox(width: 6),
                  _TimerPill('1 час', () => _act('timer', extra: {'minutes': 60})),
                  const SizedBox(width: 6),
                  _TimerPill('Сброс', () => _act('timer', extra: {'minutes': 0}), color: cPink),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _openFullscreen(Uint8List bytes) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _FullscreenScreen(
          initial: bytes,
          onRefresh: () => widget.api.screenshot(width: 1920, quality: 88),
          onTapAbs: (rx, ry) => _act('mouse_abs', extra: {'rx': rx, 'ry': ry, 'click': true}),
        ),
      ),
    );
  }

  // --------------------------------------------------------------------------
  // ВКЛАДКА 2: ТАЧПАД И КЛАВИАТУРА
  // --------------------------------------------------------------------------
  Widget _buildInputTab() {
    const keys = ['Space', 'Enter', 'Esc', 'Tab', 'Alt+Tab', 'Alt+F4', 'F11', 'Win+D'];
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: cSurface, borderRadius: BorderRadius.circular(22), border: Border.all(color: cBorder)),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onPanUpdate: (d) => _sendMouseDelta(d.delta.dx, d.delta.dy),
                      onTap: () => _act('mouse_click', silent: true),
                      onDoubleTap: () => _act('mouse_dclick', silent: true),
                      onLongPress: () {
                        HapticFeedback.mediumImpact();
                        _act('mouse_rclick', silent: true);
                      },
                      child: Container(
                        height: 250,
                        decoration: BoxDecoration(
                          color: cBg,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: cBorder),
                        ),
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.gesture_rounded, size: 34, color: cCyan),
                            SizedBox(height: 8),
                            Text('ТАЧПАД', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5, color: cText)),
                            SizedBox(height: 4),
                            Text('Тап = ЛКМ · Удержание = ПКМ\nДвойной тап = 2× клик',
                                textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: cMuted)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Полоса скролла
                  GestureDetector(
                    onVerticalDragUpdate: (d) {
                      if (d.delta.dy.abs() > 2) {
                        widget.api.action('mouse_scroll', {'delta': d.delta.dy < 0 ? 120 : -120}).catchError((_) {});
                      }
                    },
                    child: Container(
                      width: 48,
                      height: 250,
                      decoration: BoxDecoration(
                        color: cCard,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: cBorder),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Icon(Icons.keyboard_arrow_up_rounded, color: cMuted),
                          RotatedBox(
                            quarterTurns: 3,
                            child: Text('СКРОЛЛ', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: cMuted, letterSpacing: 1.5)),
                          ),
                          Icon(Icons.keyboard_arrow_down_rounded, color: cMuted),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: _PadBtn('ЛКМ', () => _act('mouse_click', silent: true))),
                  const SizedBox(width: 8),
                  Expanded(child: _PadBtn('2× ЛКМ', () => _act('mouse_dclick', silent: true))),
                  const SizedBox(width: 8),
                  Expanded(child: _PadBtn('ПКМ', () => _act('mouse_rclick', silent: true))),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Быстрые клавиши
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: cSurface, borderRadius: BorderRadius.circular(20), border: Border.all(color: cBorder)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('ГОРЯЧИЕ КЛАВИШИ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cMuted, letterSpacing: 0.8)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: keys
                    .map((k) => InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _act('key', extra: {'key': k}),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(12), border: Border.all(color: cBorder)),
                            child: Text(k, style: const TextStyle(fontFamily: 'monospace', fontSize: 12, fontWeight: FontWeight.w800, color: cText)),
                          ),
                        ))
                    .toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Печать текста на ПК
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: cSurface, borderRadius: BorderRadius.circular(20), border: Border.all(color: cBorder)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('НАПЕЧАТАТЬ НА ПК', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cMuted, letterSpacing: 0.8)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _typeC,
                      style: const TextStyle(color: cText, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: 'Любой текст (вставится туда, где курсор)',
                        hintStyle: TextStyle(color: cMuted.withAlpha(110), fontSize: 13),
                        filled: true,
                        fillColor: cBg,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: cBorder)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: cBorder)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 48,
                    width: 52,
                    child: ElevatedButton(
                      onPressed: () {
                        final t = _typeC.text;
                        if (t.isNotEmpty) {
                          _act('type_text', extra: {'text': t});
                          _typeC.clear();
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: cPink,
                        foregroundColor: cBg,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Icon(Icons.send_rounded, size: 20),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------------------------------
  // ВКЛАДКА 3: ПРОГРАММЫ И ДИСПЕТЧЕР ЗАДАЧ
  // --------------------------------------------------------------------------
  Widget _buildAppsTab() {
    return RefreshIndicator(
      color: cPink,
      backgroundColor: cCard,
      onRefresh: () async {
        await _fetchPrograms();
        await _fetchApps();
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
        children: [
          if (_custom.isNotEmpty) ...[
            const _SectionHead('МОИ КНОПКИ'),
            _LaunchWrap(_custom, Icons.star_rounded, cAmber, (t) => _act('open', extra: {'target': t})),
            const SizedBox(height: 14),
          ],
          if (_programs.isNotEmpty) ...[
            const _SectionHead('ПРОГРАММЫ'),
            _LaunchWrap(_programs, Icons.rocket_launch_rounded, cCyan, (t) => _act('open', extra: {'target': t})),
            const SizedBox(height: 14),
          ],
          if (_sites.isNotEmpty) ...[
            const _SectionHead('САЙТЫ'),
            _LaunchWrap(_sites, Icons.public_rounded, cPurple, (t) => _act('open', extra: {'target': t})),
            const SizedBox(height: 14),
          ],
          Row(
            children: [
              const Expanded(child: _SectionHead('ЗАПУЩЕННЫЕ ПРОЦЕССЫ')),
              TextButton.icon(
                onPressed: _fetchApps,
                icon: const Icon(Icons.refresh_rounded, size: 16, color: cCyan),
                label: const Text('Обновить', style: TextStyle(color: cCyan, fontSize: 12)),
              ),
            ],
          ),
          if (_loadingApps)
            const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(color: cCyan, strokeWidth: 2)))
          else if (_apps.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: cSurface, borderRadius: BorderRadius.circular(18), border: Border.all(color: cBorder)),
              child: const Text('Потяни вниз или нажми «Обновить» для списка процессов',
                  textAlign: TextAlign.center, style: TextStyle(color: cMuted, fontSize: 12)),
            )
          else
            Container(
              decoration: BoxDecoration(color: cSurface, borderRadius: BorderRadius.circular(20), border: Border.all(color: cBorder)),
              child: Column(
                children: List.generate(_apps.length, (i) {
                  final a = _apps[i];
                  final name = (a['name'] ?? '').toString();
                  final mb = a['mb'] ?? 0;
                  return Column(
                    children: [
                      ListTile(
                        dense: true,
                        leading: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(10)),
                          child: const Icon(Icons.memory_rounded, size: 18, color: cCyan),
                        ),
                        title: Text(name, style: const TextStyle(color: cText, fontWeight: FontWeight.w700, fontSize: 13)),
                        subtitle: Text('$mb МБ ОЗУ', style: const TextStyle(color: cMuted, fontSize: 11, fontFamily: 'monospace')),
                        trailing: IconButton(
                          icon: const Icon(Icons.close_rounded, color: cPink, size: 20),
                          onPressed: () async {
                            await _act('kill',
                                extra: {'target': name},
                                confirmTitle: 'Закрыть $name?',
                                confirmSub: 'Несохранённые данные в этой программе пропадут');
                            _fetchApps();
                          },
                        ),
                      ),
                      if (i < _apps.length - 1) const Divider(height: 1, color: cBorder, indent: 16, endIndent: 16),
                    ],
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------------
  // ВКЛАДКА 4: ТЕЛЕМЕТРИЯ И ИНСТРУМЕНТЫ
  // --------------------------------------------------------------------------
  Widget _buildSystemTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      children: [
        ValueListenableBuilder<Map<String, dynamic>?>(
          valueListenable: _stat,
          builder: (_, s, __) {
            final cpu = ((s?['cpu'] ?? 0) as num).toDouble();
            final ram = ((s?['ram'] ?? 0) as num).toDouble();
            final disk = ((s?['disk'] ?? 0) as num).toDouble();
            return Column(
              children: [
                Row(
                  children: [
                    _GaugeCard('CPU', cpu, cpu > 85 ? cPink : cCyan),
                    const SizedBox(width: 8),
                    _GaugeCard('RAM', ram, ram > 85 ? cPink : cPurple),
                    const SizedBox(width: 8),
                    _GaugeCard('DISK', disk, disk > 90 ? cPink : cGreen),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: cSurface, borderRadius: BorderRadius.circular(20), border: Border.all(color: cBorder)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Text('НАГРУЗКА В РЕАЛЬНОМ ВРЕМЕНИ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cMuted)),
                          Spacer(),
                          Text('CPU', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: cCyan)),
                          SizedBox(width: 10),
                          Text('RAM', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: cPurple)),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 90,
                        width: double.infinity,
                        child: CustomPaint(painter: _SparklinePainter(_cpuHist, _ramHist)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: cSurface, borderRadius: BorderRadius.circular(20), border: Border.all(color: cBorder)),
                  child: Column(
                    children: [
                      _InfoRow('Компьютер', widget.pcName),
                      const Divider(color: cBorder, height: 18),
                      _InfoRow('Время работы', (s?['uptime'] ?? '—').toString()),
                      const Divider(color: cBorder, height: 18),
                      _InfoRow('Свободно на диске', '${s?['free_gb'] ?? '—'} ГБ'),
                      if (s?['battery'] != null) ...[
                        const Divider(color: cBorder, height: 18),
                        _InfoRow('Батарея', '${s!['battery']}%'),
                      ],
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),

        // Озвучить / Показать окно на ПК
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: cSurface, borderRadius: BorderRadius.circular(20), border: Border.all(color: cBorder)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('ОТПРАВИТЬ НА ЭКРАН ИЛИ В КОЛОНКИ', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cMuted)),
              const SizedBox(height: 10),
              TextField(
                controller: _sayC,
                style: const TextStyle(color: cText, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'Например: Иди ужинать!',
                  hintStyle: TextStyle(color: cMuted.withAlpha(110), fontSize: 13),
                  filled: true,
                  fillColor: cBg,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: cBorder)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: cBorder)),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          final t = _sayC.text.trim();
                          if (t.isNotEmpty) {
                            _act('say', extra: {'text': t});
                            _sayC.clear();
                          }
                        },
                        icon: const Icon(Icons.record_voice_over_rounded, size: 18),
                        label: const Text('Сказать вслух', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: cCard,
                          foregroundColor: cCyan,
                          elevation: 0,
                          side: const BorderSide(color: cBorder),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          final t = _sayC.text.trim();
                          if (t.isNotEmpty) {
                            _act('msg', extra: {'text': t});
                            _sayC.clear();
                          }
                        },
                        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                        label: const Text('Окно на экран', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: cCard,
                          foregroundColor: cPink,
                          elevation: 0,
                          side: const BorderSide(color: cBorder),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// ПОЛНОЭКРАННЫЙ ПРОСМОТР СКРИНА С ЗУМОМ И КЛИКОМ
// ============================================================================
class _FullscreenScreen extends StatefulWidget {
  final Uint8List initial;
  final Future<Uint8List> Function() onRefresh;
  final Future<void> Function(double rx, double ry) onTapAbs;
  const _FullscreenScreen({required this.initial, required this.onRefresh, required this.onTapAbs});
  @override
  State<_FullscreenScreen> createState() => _FullscreenScreenState();
}

class _FullscreenScreenState extends State<_FullscreenScreen> {
  late Uint8List _bytes = widget.initial;
  bool _busy = false;

  Future<void> _reload() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final b = await widget.onRefresh();
      if (mounted && b.isNotEmpty) setState(() => _bytes = b);
    } catch (_) {}
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: cBg,
      appBar: AppBar(
        backgroundColor: cBg,
        title: const Text('HD Экран · Зум пальцами', style: TextStyle(fontSize: 15)),
        actions: [
          IconButton(
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: cCyan, strokeWidth: 2))
                : const Icon(Icons.refresh_rounded, color: cCyan),
            onPressed: _reload,
          ),
        ],
      ),
      body: InteractiveViewer(
        minScale: 1.0,
        maxScale: 5.0,
        child: Center(
          child: Builder(
            builder: (ctx) => GestureDetector(
              onDoubleTapDown: (d) async {
                final box = ctx.findRenderObject() as RenderBox?;
                if (box == null) return;
                await widget.onTapAbs(
                  (d.localPosition.dx / box.size.width).clamp(0.0, 1.0),
                  (d.localPosition.dy / box.size.height).clamp(0.0, 1.0),
                );
                await Future.delayed(const Duration(milliseconds: 350));
                _reload();
              },
              child: Image.memory(_bytes, fit: BoxFit.contain, gaplessPlayback: true),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// ЛЁГКИЕ ПЕРЕИСПОЛЬЗУЕМЫЕ ВИДЖЕТЫ И PAINTERS
// ============================================================================
class _FieldLabel extends StatelessWidget {
  final String text;
  const _FieldLabel(this.text);
  @override
  Widget build(BuildContext context) =>
      Text(text, style: const TextStyle(color: cMuted, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1));
}

class _SectionHead extends StatelessWidget {
  final String text;
  const _SectionHead(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 2),
        child: Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cMuted, letterSpacing: 1)),
      );
}

class _MiniStat extends StatelessWidget {
  final String label;
  final double val;
  final Color color;
  const _MiniStat(this.label, this.val, this.color);
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: cSurface, borderRadius: BorderRadius.circular(16), border: Border.all(color: cBorder)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: cMuted)),
                const Spacer(),
                Text('${val.toStringAsFixed(0)}%',
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w900, fontFamily: 'monospace', color: cText)),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: (val / 100).clamp(0.0, 1.0), minHeight: 4, color: color, backgroundColor: cCard),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  final String text;
  final bool active;
  final Color color;
  final VoidCallback onTap;
  const _ModeChip(this.text, this.active, this.color, this.onTap);
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: active ? color.withAlpha(35) : cCard,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: active ? color : cBorder),
        ),
        child: Text(text, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: active ? color : cMuted)),
      ),
    );
  }
}

class _SmallActionBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _SmallActionBtn(this.icon, this.label, this.color, this.onTap);
  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        height: 38,
        padding: EdgeInsets.symmetric(horizontal: label.isEmpty ? 12 : 12),
        decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(12), border: Border.all(color: cBorder)),
        child: Row(
          children: [
            Icon(icon, size: 17, color: color),
            if (label.isNotEmpty) ...[
              const SizedBox(width: 4),
              Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
            ],
          ],
        ),
      ),
    );
  }
}

class _MediaBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color? accent;
  final Color color;
  const _MediaBtn(this.icon, this.onTap, {this.accent, this.color = cText});
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 44,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: accent ?? cCard,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, size: 22, color: accent != null ? cBg : color),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool danger;
  const _ActionTile(this.icon, this.label, this.color, this.onTap, {this.danger = false});
  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: danger ? const Color(0xFF1F0E14) : cSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: danger ? cPink.withAlpha(80) : cBorder),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: color.withAlpha(28), borderRadius: BorderRadius.circular(11)),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(height: 6),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: danger ? cPink : cText)),
          ],
        ),
      ),
    );
  }
}

class _TimerPill extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final Color color;
  const _TimerPill(this.label, this.onTap, {this.color = cText});
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(12), border: Border.all(color: cBorder)),
          child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: color)),
        ),
      ),
    );
  }
}

class _PadBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _PadBtn(this.label, this.onTap);
  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(14), border: Border.all(color: cBorder)),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13, color: cText)),
      ),
    );
  }
}

class _LaunchWrap extends StatelessWidget {
  final List<String> items;
  final IconData icon;
  final Color color;
  final void Function(String) onTap;
  const _LaunchWrap(this.items, this.icon, this.color, this.onTap);
  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items
          .map((e) => InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onTap(e),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: cSurface, borderRadius: BorderRadius.circular(14), border: Border.all(color: cBorder)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 16, color: color),
                      const SizedBox(width: 7),
                      Text(e, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: cText)),
                    ],
                  ),
                ),
              ))
          .toList(),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String k, v;
  const _InfoRow(this.k, this.v);
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(k, style: const TextStyle(color: cMuted, fontSize: 13)),
        const Spacer(),
        Text(v, style: const TextStyle(color: cText, fontWeight: FontWeight.w800, fontSize: 13, fontFamily: 'monospace')),
      ],
    );
  }
}

class _GaugeCard extends StatelessWidget {
  final String title;
  final double percent;
  final Color color;
  const _GaugeCard(this.title, this.percent, this.color);
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(color: cSurface, borderRadius: BorderRadius.circular(20), border: Border.all(color: cBorder)),
        child: Column(
          children: [
            SizedBox(
              width: 74,
              height: 74,
              child: CustomPaint(
                painter: _GaugePainter(percent, color),
                child: Center(
                  child: Text('${percent.toStringAsFixed(0)}%',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, fontFamily: 'monospace', color: cText)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cMuted, letterSpacing: 1)),
          ],
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double percent;
  final Color color;
  _GaugePainter(this.percent, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 5;
    final bgPaint = Paint()
      ..color = cCard
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7;
    final fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 7;
    canvas.drawCircle(center, radius, bgPaint);
    final sweep = (percent.clamp(0, 100) / 100) * 2 * math.pi;
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), -math.pi / 2, sweep, false, fgPaint);
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.percent != percent || old.color != color;
}

class _SparklinePainter extends CustomPainter {
  final List<double> cpu;
  final List<double> ram;
  _SparklinePainter(this.cpu, this.ram);

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = cBorder..strokeWidth = 1;
    for (final f in [0.25, 0.5, 0.75]) {
      canvas.drawLine(Offset(0, size.height * f), Offset(size.width, size.height * f), grid);
    }
    _drawLine(canvas, size, ram, cPurple);
    _drawLine(canvas, size, cpu, cCyan);
  }

  void _drawLine(Canvas canvas, Size size, List<double> vals, Color color) {
    if (vals.length < 2) return;
    final path = Path();
    for (var i = 0; i < vals.length; i++) {
      final x = (i / (vals.length - 1)) * size.width;
      final y = size.height - (vals[i].clamp(0, 100) / 100) * size.height;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_SparklinePainter old) => true;
}
