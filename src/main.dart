import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---------- Палитра: почти чёрный + один акцент ----------
const cBg = Color(0xFF0B0B0F);      // фон
const cCard = Color(0xFF131318);    // карточка
const cCard2 = Color(0xFF1A1A21);   // нажатая/поле
const cLine = Color(0xFF232330);    // тонкая граница
const cText = Color(0xFFF2F2F5);
const cSub = Color(0xFF8B8B99);     // вторичный текст
const cAccent = Color(0xFF6FE3CF);  // бирюза — основной акцент
const cDanger = Color(0xFFFF6B81);  // розовый — только опасное
const cGreen = Color(0xFF7BE08A);

const _r = 22.0; // радиус карточек

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: cBg,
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
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: cBg,
        colorScheme: const ColorScheme.dark(
          primary: cAccent,
          surface: cCard,
        ),
      ),
      home: const EntryGate(),
    );
  }
}

/// решает, что показать: онбординг / авто-логин / экран ввода кода
class EntryGate extends StatefulWidget {
  const EntryGate({super.key});
  @override
  State<EntryGate> createState() => _EntryGateState();
}

class _EntryGateState extends State<EntryGate> {
  bool _checking = true;
  bool _onboarded = false;
  String _host = '';
  int _port = 8766;
  String _token = '';

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final p = await SharedPreferences.getInstance();
    _onboarded = p.getBool('onboarded') ?? false;
    _host = p.getString('host') ?? '';
    _port = int.tryParse(p.getString('port') ?? '8766') ?? 8766;
    _token = p.getString('token') ?? '';
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        body: Center(child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(color: cAccent, strokeWidth: 2))),
      );
    }
    if (!_onboarded) return const OnboardingScreen();
    return PairScreen(initialHost: _host, initialPort: _port, savedToken: _token);
  }
}

// ================= 1. ПРИВЕТСТВИЕ =================

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  Future<void> _finish(BuildContext context) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('onboarded', true);
    if (!context.mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PairScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 12, 26, 26),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(flex: 2),
              // марка-логотип, нарисованная кодом (без картинок и ассетов)
              const _LogoMark(),
              const SizedBox(height: 26),
              const Text('PC Control',
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: cText, letterSpacing: -0.5)),
              const SizedBox(height: 8),
              const Text('Твой компьютер — в телефоне.\nСмотри экран, запускай программы и гаси ПК в один тап.',
                  style: TextStyle(fontSize: 15, height: 1.45, color: cSub)),
              const SizedBox(height: 28),
              const _Feature(Icons.screenshot_monitor, 'Живой экран',
                  'Скриншот по запросу, режим LIVE и клик пальцем прямо по картинке.'),
              const _Feature(Icons.bolt_rounded, 'Быстро и легко',
                  'Лёгкие кадры и живая телеметрия — работает даже на слабом телефоне.'),
              const _Feature(Icons.lock_rounded, 'Только твой ПК',
                  'Подключение по 6-значному коду с экрана компьютера. Никто другой не подключится.'),
              const Spacer(flex: 3),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: FilledButton(
                  onPressed: () => _finish(context),
                  style: FilledButton.styleFrom(
                    backgroundColor: cAccent,
                    foregroundColor: const Color(0xFF06231E),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  child: const Text('Начать', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(height: 10),
              const Center(
                child: Text('Код показывается на экране ПК: трей → «Код подключения»',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: cSub)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LogoMark extends StatelessWidget {
  const _LogoMark();
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 74,
      height: 74,
      decoration: BoxDecoration(
        color: cCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cLine),
      ),
      child: const Icon(Icons.desktop_windows_rounded, size: 34, color: cAccent),
    );
  }
}

class _Feature extends StatelessWidget {
  final IconData icon;
  final String title;
  final String sub;
  const _Feature(this.icon, this.title, this.sub);
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(12), border: Border.all(color: cLine)),
            child: Icon(icon, size: 19, color: cAccent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: cText)),
                const SizedBox(height: 2),
                Text(sub, style: const TextStyle(fontSize: 12.5, height: 1.35, color: cSub)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ================= API =================

class Api {
  final String host;
  final int port;
  String token;
  Api(this.host, this.port, this.token);

  String get base => 'http://$host:$port';
  Map<String, String> get _auth => {'X-Token': token};

  Future<Map<String, dynamic>> pair(String code) async {
    final r = await http
        .post(Uri.parse('$base/api/pair'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'code': code, 'device': 'PC Control'}))
        .timeout(const Duration(seconds: 7));
    final body = jsonDecode(r.body);
    if (r.statusCode != 200) throw Exception(body['error'] ?? 'Неверный код');
    return Map<String, dynamic>.from(body);
  }

  Future<Map<String, dynamic>> status() async {
    final r = await http.get(Uri.parse('$base/api/status'), headers: _auth).timeout(const Duration(seconds: 5));
    if (r.statusCode == 401) throw Exception('unauthorized');
    if (r.statusCode != 200) throw Exception('Ошибка ${r.statusCode}');
    return Map<String, dynamic>.from(jsonDecode(r.body));
  }

  Future<Uint8List> screenshot({int width = 960, int quality = 60}) async {
    final r = await http
        .get(Uri.parse('$base/api/screenshot?w=$width&q=$quality&cursor=1'), headers: _auth)
        .timeout(const Duration(seconds: 10));
    if (r.statusCode == 401) throw Exception('unauthorized');
    if (r.statusCode != 200) throw Exception('Ошибка ${r.statusCode}');
    return r.bodyBytes;
  }

  Future<Map<String, dynamic>> programs() async {
    final r = await http.get(Uri.parse('$base/api/programs'), headers: _auth).timeout(const Duration(seconds: 5));
    if (r.statusCode != 200) return {};
    return Map<String, dynamic>.from(jsonDecode(r.body));
  }

  Future<List<Map<String, dynamic>>> apps() async {
    final r = await http.get(Uri.parse('$base/api/apps'), headers: _auth).timeout(const Duration(seconds: 5));
    if (r.statusCode != 200) return [];
    final d = jsonDecode(r.body);
    return List<Map<String, dynamic>>.from(d['apps'] ?? []);
  }

  Future<void> action(String act, [Map<String, dynamic> extra = const {}]) async {
    final r = await http
        .post(Uri.parse('$base/api/action'),
            headers: {'X-Token': token, 'Content-Type': 'application/json'},
            body: jsonEncode({'action': act, ...extra}))
        .timeout(const Duration(seconds: 6));
    if (r.statusCode != 200) {
      String m = 'Ошибка ${r.statusCode}';
      try { m = jsonDecode(r.body)['error'] ?? m; } catch (_) {}
      throw Exception(m);
    }
  }
}

// ================= 2. ПОДКЛЮЧЕНИЕ =================

class PairScreen extends StatefulWidget {
  final String? initialHost;
  final int? initialPort;
  final String savedToken;
  const PairScreen({super.key, this.initialHost, this.initialPort, this.savedToken = ''});
  @override
  State<PairScreen> createState() => _PairScreenState();
}

class _PairScreenState extends State<PairScreen> {
  late final TextEditingController _hostC = TextEditingController(text: widget.initialHost ?? '');
  late final TextEditingController _portC = TextEditingController(text: '${widget.initialPort ?? 8766}');
  final _codeC = TextEditingController();
  String _err = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.savedToken.isNotEmpty && _hostC.text.isNotEmpty) _trySaved();
  }

  @override
  void dispose() {
    _hostC.dispose(); _portC.dispose(); _codeC.dispose();
    super.dispose();
  }

  Future<void> _trySaved() async {
    setState(() => _busy = true);
    try {
      final api = Api(_hostC.text.trim(), int.tryParse(_portC.text) ?? 8766, widget.savedToken);
      final s = await api.status();
      _openHome(api, (s['name'] ?? 'PC').toString());
      return;
    } catch (_) {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openHome(Api api, String name) {
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeScreen(api: api, pcName: name)));
  }

  Future<void> _connect() async {
    final host = _hostC.text.trim();
    if (host.isEmpty) { setState(() => _err = 'Введи IP с экрана ПК или отсканируй QR'); return; }
    setState(() { _busy = true; _err = ''; });
    try {
      final port = int.tryParse(_portC.text.trim()) ?? 8766;
      final api = Api(host, port, '');
      final code = _codeC.text.trim().replaceAll(' ', '');
      if (code.isEmpty) throw Exception('Введи 6-значный код с экрана ПК');
      final res = await api.pair(code);
      api.token = res['token'];
      final p = await SharedPreferences.getInstance();
      await p.setString('host', host);
      await p.setString('port', '$port');
      await p.setString('token', api.token);
      if (mounted) _openHome(api, (res['name'] ?? 'PC').toString());
    } catch (e) {
      if (mounted) setState(() => _err = e.toString().replaceAll('Exception: ', ''));
    }
    if (mounted) setState(() => _busy = false);
  }

  InputDecoration _deco(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF4A4A56)),
        filled: true,
        fillColor: cCard,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: cLine)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: cLine)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: cAccent)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 8),
                  const Text('Подключение', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: cText)),
                  const SizedBox(height: 6),
                  const Text('Открой на ПК трей → «Код подключения» и введи то, что на экране.',
                      style: TextStyle(fontSize: 13, height: 1.4, color: cSub)),
                  const SizedBox(height: 22),
                  const Text('АДРЕС', style: TextStyle(fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w700, color: cSub)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(flex: 3, child: TextField(controller: _hostC, style: const TextStyle(fontFamily: 'monospace', color: cText), decoration: _deco('100.x.x.x / 192.168.x.x'))),
                      const SizedBox(width: 8),
                      Expanded(flex: 2, child: TextField(controller: _portC, keyboardType: TextInputType.number, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'monospace', color: cSub), decoration: _deco('8766'))),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Text('КОД', style: TextStyle(fontSize: 11, letterSpacing: 1, fontWeight: FontWeight.w700, color: cSub)),
                      const Spacer(),
                      GestureDetector(
                        onTap: () async {
                          final res = await Navigator.push(context, MaterialPageRoute(builder: (_) => const QrScannerPage()));
                          if (res is String) {
                            final parts = res.split(':');
                            if (parts.length == 3) {
                              _hostC.text = parts[0]; _portC.text = parts[1]; _codeC.text = parts[2]; _connect();
                            }
                          }
                        },
                        child: const Row(children: [
                          Icon(Icons.qr_code_scanner_rounded, size: 17, color: cAccent),
                          SizedBox(width: 5),
                          Text('Сканировать QR', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cAccent)),
                        ]),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _codeC,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: 10, color: cAccent),
                    decoration: _deco('000000'),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton(
                      onPressed: _busy ? null : _connect,
                      style: FilledButton.styleFrom(backgroundColor: cAccent, foregroundColor: const Color(0xFF06231E), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                      child: _busy
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Color(0xFF06231E), strokeWidth: 2.4))
                          : const Text('Подключить', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    ),
                  ),
                  if (_err.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(_err, style: const TextStyle(color: cDanger, fontSize: 13, height: 1.35)),
                  ],
                  const SizedBox(height: 18),
                  const Center(child: Text('Работает только с твоим ПК', style: TextStyle(fontSize: 11, color: cSub))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class QrScannerPage extends StatefulWidget {
  const QrScannerPage({super.key});
  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage> {
  bool _done = false;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: cBg, title: const Text('Наведи на QR', style: TextStyle(fontSize: 16))),
      body: MobileScanner(onDetect: (cap) {
        if (_done) return;
        final raw = cap.barcodes.isNotEmpty ? cap.barcodes.first.rawValue : null;
        if (raw != null) { _done = true; Navigator.pop(context, raw); }
      }),
    );
  }
}

// ================= 3. ГЛАВНЫЙ ЭКРАН =================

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

  // изолированное состояние — не дёргает весь экран
  final _stat = ValueNotifier<Map<String, dynamic>?>(null);
  final _online = ValueNotifier<bool>(true);
  final _frame = ValueNotifier<Uint8List?>(null);
  final _frameInfo = ValueNotifier<String>('Готов');
  final _mode = ValueNotifier<ScreenMode>(ScreenMode.auto);
  final _tapClick = ValueNotifier<bool>(false);

  final _cpuHist = <double>[];
  final _ramHist = <double>[];
  List<String> _programs = [], _sites = [], _custom = [];
  List<Map<String, dynamic>> _apps = [];
  bool _appsBusy = false;

  Timer? _statTimer, _mouseTimer;
  double _mdx = 0, _mdy = 0;
  bool _disposed = false, _screenLoop = false;

  final _typeC = TextEditingController();
  final _sayC = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchStatus();
    _fetchPrograms();
    _statTimer = Timer.periodic(const Duration(seconds: 2), (_) => _fetchStatus());
    _screenLoopStart();
  }

  @override
  void dispose() {
    _disposed = true;
    _statTimer?.cancel();
    _mouseTimer?.cancel();
    _stat.dispose(); _online.dispose(); _frame.dispose(); _frameInfo.dispose(); _mode.dispose(); _tapClick.dispose();
    _typeC.dispose(); _sayC.dispose();
    super.dispose();
  }

  Future<void> _fetchStatus() async {
    if (_disposed) return;
    try {
      final s = await widget.api.status();
      if (_disposed) return;
      _online.value = true; _stat.value = s;
      _cpuHist.add(((s['cpu'] ?? 0) as num).toDouble());
      _ramHist.add(((s['ram'] ?? 0) as num).toDouble());
      if (_cpuHist.length > 30) _cpuHist.removeAt(0);
      if (_ramHist.length > 30) _ramHist.removeAt(0);
    } catch (e) {
      if (_disposed) return;
      if (e.toString().contains('unauthorized')) { _logout(); return; }
      _online.value = false;
    }
  }

  Future<void> _screenLoopStart() async {
    if (_screenLoop) return;
    _screenLoop = true;
    while (!_disposed) {
      final m = _mode.value;
      if (m == ScreenMode.pause) { await Future.delayed(const Duration(milliseconds: 300)); continue; }
      await _grab(m == ScreenMode.live ? 760 : 1080, m == ScreenMode.live ? 50 : 66);
      if (_disposed) break;
      await Future.delayed(Duration(milliseconds: m == ScreenMode.live ? 130 : 1200));
    }
    _screenLoop = false;
  }

  Future<void> _grab(int w, int q) async {
    if (_disposed) return;
    try {
      final b = await widget.api.screenshot(width: w, quality: q);
      if (_disposed || b.isEmpty) return;
      _frame.value = b;
      _frameInfo.value = '${(b.length / 1024).round()} КБ';
    } catch (_) { if (!_disposed) _frameInfo.value = 'Нет кадра'; }
  }

  Future<void> _fetchPrograms() async {
    try {
      final d = await widget.api.programs();
      if (_disposed) return;
      setState(() {
        _programs = List<String>.from(d['programs'] ?? d['items'] ?? []);
        _sites = List<String>.from(d['sites'] ?? []);
        _custom = List<String>.from(d['buttons'] ?? []);
      });
    } catch (_) {}
  }

  Future<void> _fetchApps() async {
    if (_appsBusy) return;
    setState(() => _appsBusy = true);
    final list = await widget.api.apps();
    if (!_disposed) setState(() { _apps = list; _appsBusy = false; });
  }

  Future<void> _logout() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('token');
    if (mounted) Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const PairScreen()), (_) => false);
  }

  Future<void> _act(String a, {Map<String, dynamic> extra = const {}, String? confirm, bool silent = false}) async {
    if (confirm != null) {
      final ok = await _sheet(confirm);
      if (ok != true) return;
    }
    if (!silent) HapticFeedback.lightImpact();
    try {
      await widget.api.action(a, extra);
      if (!silent && mounted) _snack('Готово');
    } catch (e) {
      if (mounted) _snack(e.toString().replaceAll('Exception: ', ''), danger: true);
    }
  }

  void _snack(String msg, {bool danger = false}) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      backgroundColor: cCard,
      duration: const Duration(seconds: 2),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: danger ? cDanger : cLine)),
      content: Text(msg, style: TextStyle(color: danger ? cDanger : cText)),
    ));
  }

  Future<bool?> _sheet(String text) {
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: cCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: cText)),
            const SizedBox(height: 6),
            const Text('Действие выполнится на ПК', style: TextStyle(color: cSub, fontSize: 12)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx, false),
                style: OutlinedButton.styleFrom(side: const BorderSide(color: cLine), padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                child: const Text('Отмена', style: TextStyle(color: cText)))),
              const SizedBox(width: 10),
              Expanded(child: FilledButton(onPressed: () => Navigator.pop(ctx, true),
                style: FilledButton.styleFrom(backgroundColor: cDanger, foregroundColor: Colors.black, padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                child: const Text('Подтвердить'))),
            ]),
          ]),
        ),
      ),
    );
  }

  void _sendMove(double dx, double dy) {
    _mdx += dx * 2.2; _mdy += dy * 2.2;
    _mouseTimer ??= Timer(const Duration(milliseconds: 70), () {
      final x = _mdx.round(), y = _mdy.round();
      _mdx = 0; _mdy = 0; _mouseTimer = null;
      if (x != 0 || y != 0) widget.api.action('mouse_move', {'dx': x, 'dy': y}).catchError((_) {});
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _appBar(),
      body: IndexedStack(index: _tab, children: [
        _deckTab(),
        _inputTab(),
        _appsTab(),
        _systemTab(),
      ]),
      bottomNavigationBar: _bottomNav(),
    );
  }

  PreferredSizeWidget _appBar() => AppBar(
        backgroundColor: cBg,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 16,
        title: Row(children: [
          ValueListenableBuilder<bool>(valueListenable: _online,
            builder: (_, ok, __) => Container(width: 9, height: 9, decoration: BoxDecoration(color: ok ? cGreen : cDanger, shape: BoxShape.circle))),
          const SizedBox(width: 10),
          Expanded(child: Text(widget.pcName, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: cText))),
        ]),
        actions: [
          IconButton(icon: const Icon(Icons.logout_rounded, color: cSub, size: 21),
            onPressed: () async { if (await _sheet('Отключиться от ПК?') == true) _logout(); }),
        ],
      );

  Widget _bottomNav() {
    const items = [(Icons.dashboard_rounded, 'Пульт'), (Icons.pan_tool_alt_rounded, 'Ввод'), (Icons.grid_view_rounded, 'Программы'), (Icons.insights_rounded, 'Система')];
    return Container(
      decoration: const BoxDecoration(color: cCard, border: Border(top: BorderSide(color: cLine))),
      child: SafeArea(top: false, child: SizedBox(height: 58,
        child: Row(children: List.generate(items.length, (i) {
          final active = _tab == i;
          return Expanded(child: InkWell(onTap: () => setState(() => _tab = i),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(items[i].$1, size: 22, color: active ? cAccent : cSub),
              const SizedBox(height: 2),
              Text(items[i].$2, style: TextStyle(fontSize: 10.5, fontWeight: active ? FontWeight.w800 : FontWeight.w500, color: active ? cText : cSub)),
            ])));
        })),
      )),
    );
  }

  // ---------- вкладка «Пульт» ----------
  Widget _deckTab() => ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
        children: [
          // телеметрия одной строкой
          ValueListenableBuilder<Map<String, dynamic>?>(valueListenable: _stat, builder: (_, s, __) {
            return Row(children: [
              _Metric('CPU', ((s?['cpu'] ?? 0) as num).toDouble()),
              const SizedBox(width: 8),
              _Metric('RAM', ((s?['ram'] ?? 0) as num).toDouble()),
              const SizedBox(width: 8),
              _Metric('DISK', ((s?['disk'] ?? 0) as num).toDouble()),
            ]);
          }),
          const SizedBox(height: 12),
          // живой экран
          Container(
            decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(_r), border: Border.all(color: cLine)),
            padding: const EdgeInsets.all(10),
            child: Column(children: [
              Row(children: [
                const Text('ЭКРАН', style: TextStyle(fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w800, color: cSub)),
                const SizedBox(width: 8),
                ValueListenableBuilder<String>(valueListenable: _frameInfo, builder: (_, info, __) => Text(info, style: const TextStyle(fontSize: 11, color: cSub, fontFamily: 'monospace'))),
                const Spacer(),
                ValueListenableBuilder<ScreenMode>(valueListenable: _mode, builder: (_, m, __) =>
                  Row(children: [
                    _ModeChip('Пауза', m == ScreenMode.pause, () => _mode.value = ScreenMode.pause),
                    const SizedBox(width: 4),
                    _ModeChip('Авто', m == ScreenMode.auto, () => _mode.value = ScreenMode.auto),
                    const SizedBox(width: 4),
                    _ModeChip('Live', m == ScreenMode.live, () => _mode.value = ScreenMode.live),
                  ])),
              ]),
              const SizedBox(height: 10),
              ClipRRect(borderRadius: BorderRadius.circular(14), child: Container(
                width: double.infinity, height: 185, color: Colors.black,
                child: ValueListenableBuilder<Uint8List?>(valueListenable: _frame, builder: (_, bytes, __) {
                  if (bytes == null) return const Center(child: CircularProgressIndicator(color: cAccent, strokeWidth: 2));
                  return GestureDetector(
                    onTapUp: (d) {
                      if (!_tapClick.value) { _openFullscreen(bytes); return; }
                      final box = _frameBoxKey.currentContext?.findRenderObject() as RenderBox?;
                      if (box == null) return;
                      _act('mouse_abs', extra: {'rx': d.localPosition.dx / box.size.width, 'ry': d.localPosition.dy / box.size.height, 'click': true}, silent: true);
                    },
                    child: RepaintBoundary(key: _frameBoxKey, child: Image.memory(bytes, fit: BoxFit.contain, gaplessPlayback: true)),
                  );
                }),
              )),
              const SizedBox(height: 8),
              Row(children: [
                ValueListenableBuilder<bool>(valueListenable: _tapClick, builder: (_, on, __) => Expanded(
                  child: InkWell(borderRadius: BorderRadius.circular(12), onTap: () => _tapClick.value = !on,
                    child: Container(height: 36,
                      decoration: BoxDecoration(color: on ? cAccent.withAlpha(22) : cCard2, borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? cAccent : cLine)),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.ads_click_rounded, size: 15, color: on ? cAccent : cSub),
                        const SizedBox(width: 6),
                        Text(on ? 'Клик по экрану включён' : 'Тап — открыть крупно', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: on ? cAccent : cSub)),
                      ]))))),
                const SizedBox(width: 6),
                _RoundIconBtn(Icons.refresh_rounded, () => _grab(1080, 66), accent: true),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          // медиа
          Container(decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(_r), border: Border.all(color: cLine)), padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              _MediaBtn(Icons.skip_previous_rounded, () => _act('prev', silent: true)),
              _MediaBtn(Icons.volume_down_rounded, () => _act('volume_down', silent: true)),
              _MediaBtn(Icons.play_arrow_rounded, () => _act('playpause', silent: true), big: true),
              _MediaBtn(Icons.volume_up_rounded, () => _act('volume_up', silent: true)),
              _MediaBtn(Icons.volume_off_rounded, () => _act('mute', silent: true)),
              _MediaBtn(Icons.skip_next_rounded, () => _act('next', silent: true)),
            ])),
          const SizedBox(height: 12),
          // питание
          GridView.count(crossAxisCount: 3, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.18, children: [
            _PowerTile(Icons.lock_rounded, 'Блок', () => _act('lock')),
            _PowerTile(Icons.dark_mode_rounded, 'Сон', () => _act('sleep', confirm: 'Усыпить ПК?')),
            _PowerTile(Icons.layers_clear_rounded, 'Свернуть', () => _act('minimize')),
            _PowerTile(Icons.videocam_off_rounded, 'Экран выкл', () => _act('screen_off')),
            _PowerTile(Icons.restart_alt_rounded, 'Рестарт', () => _act('restart', confirm: 'Перезагрузить ПК?'), danger: true),
            _PowerTile(Icons.power_settings_new_rounded, 'Выкл ПК', () => _act('shutdown', confirm: 'Выключить ПК?'), danger: true),
          ]),
          const SizedBox(height: 12),
          // таймер
          Row(children: [
            _Pill('15 мин', () => _act('timer', extra: {'minutes': 15})),
            const SizedBox(width: 6),
            _Pill('30 мин', () => _act('timer', extra: {'minutes': 30})),
            const SizedBox(width: 6),
            _Pill('1 час', () => _act('timer', extra: {'minutes': 60})),
            const SizedBox(width: 6),
            _Pill('Сброс', () => _act('timer', extra: {'minutes': 0}), color: cDanger),
          ]),
        ],
      );

  final _frameBoxKey = GlobalKey();

  void _openFullscreen(Uint8List b) => Navigator.push(context, MaterialPageRoute(
    builder: (_) => _Fullscreen(bytes: b, onRefresh: () => widget.api.screenshot(width: 1920, quality: 86),
      onTap: (rx, ry) => _act('mouse_abs', extra: {'rx': rx, 'ry': ry, 'click': true}, silent: true)))));

  // ---------- вкладка «Ввод» ----------
  Widget _inputTab() => ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 20), children: [
        Container(decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(_r), border: Border.all(color: cLine)), padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(child: GestureDetector(
              onPanUpdate: (d) => _sendMove(d.delta.dx, d.delta.dy),
              onTap: () => _act('mouse_click', silent: true),
              onDoubleTap: () => _act('mouse_dclick', silent: true),
              onLongPress: () { HapticFeedback.mediumImpact(); _act('mouse_rclick', silent: true); },
              child: Container(height: 230, decoration: BoxDecoration(color: cBg, borderRadius: BorderRadius.circular(16), border: Border.all(color: cLine)),
                child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.pan_tool_alt_rounded, size: 30, color: cAccent),
                  SizedBox(height: 8),
                  Text('Тачпад', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: cText)),
                  SizedBox(height: 3),
                  Text('Тап — клик · удержание — ПКМ', style: TextStyle(fontSize: 11, color: cSub)),
                ])))),
            const SizedBox(width: 8),
            GestureDetector(
              onVerticalDragUpdate: (d) { if (d.delta.dy.abs() > 2) widget.api.action('mouse_scroll', {'delta': d.delta.dy < 0 ? 120 : -120}).catchError((_) {}); },
              child: Container(width: 46, height: 230, decoration: BoxDecoration(color: cCard2, borderRadius: BorderRadius.circular(16)),
                child: const Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [Icon(Icons.keyboard_arrow_up_rounded, color: cSub),
                  RotatedBox(quarterTurns: 3, child: Text('СКРОЛЛ', style: TextStyle(fontSize: 9, letterSpacing: 1.5, color: cSub))),
                  Icon(Icons.keyboard_arrow_down_rounded, color: cSub)]))),
          ])),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _WideBtn('ЛКМ', () => _act('mouse_click', silent: true))),
          const SizedBox(width: 8),
          Expanded(child: _WideBtn('2×', () => _act('mouse_dclick', silent: true))),
          const SizedBox(width: 8),
          Expanded(child: _WideBtn('ПКМ', () => _act('mouse_rclick', silent: true))),
        ]),
        const SizedBox(height: 14),
        const Text('КЛАВИШИ', style: TextStyle(fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w800, color: cSub)),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: ['Enter', 'Esc', 'Space', 'Tab', 'Alt+Tab', 'Alt+F4', 'F11', 'Win+D']
            .map((k) => InkWell(borderRadius: BorderRadius.circular(10), onTap: () => _act('key', extra: {'key': k}),
              child: Container(padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9), decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(10), border: Border.all(color: cLine)),
                child: Text(k, style: const TextStyle(fontFamily: 'monospace', fontSize: 12, fontWeight: FontWeight.w700, color: cText))))).toList()),
        const SizedBox(height: 14),
        const Text('НАПЕЧАТАТЬ НА ПК', style: TextStyle(fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w800, color: cSub)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: TextField(controller: _typeC, style: const TextStyle(color: cText), decoration: _inputDeco('Текст...'))),
          const SizedBox(width: 8),
          _RoundIconBtn(Icons.send_rounded, () { final t = _typeC.text.trim(); if (t.isNotEmpty) { _act('type_text', extra: {'text': t}); _typeC.clear(); } }, accent: true),
        ]),
      ]);

  InputDecoration _inputDeco(String hint) => InputDecoration(hintText: hint, hintStyle: const TextStyle(color: Color(0xFF4A4A56)), filled: true, fillColor: cCard, contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: cLine)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: cLine)));

  // ---------- вкладка «Программы» ----------
  Widget _appsTab() => RefreshIndicator(color: cAccent, backgroundColor: cCard,
      onRefresh: () async { await _fetchPrograms(); await _fetchApps(); },
      child: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 20), children: [
        if (_custom.isNotEmpty) ...[const _Section('МОИ КНОПКИ'), _Chips(_custom, (t) => _act('open', extra: {'target': t})), const SizedBox(height: 14)],
        if (_programs.isNotEmpty) ...[const _Section('ПРОГРАММЫ'), _Chips(_programs, (t) => _act('open', extra: {'target': t})), const SizedBox(height: 14)],
        if (_sites.isNotEmpty) ...[const _Section('САЙТЫ'), _Chips(_sites, (t) => _act('open', extra: {'target': t})), const SizedBox(height: 14)],
        Row(children: [const Expanded(child: _Section('ПРОЦЕССЫ')), TextButton.icon(onPressed: _fetchApps, icon: const Icon(Icons.refresh_rounded, size: 16, color: cAccent), label: const Text('Обновить', style: TextStyle(color: cAccent, fontSize: 12)))]),
        if (_appsBusy) const Padding(padding: EdgeInsets.all(18), child: Center(child: CircularProgressIndicator(color: cAccent, strokeWidth: 2)))
        else if (_apps.isEmpty) const Text('Потяни вниз, чтобы загрузить список процессов', style: TextStyle(color: cSub, fontSize: 12))
        else Container(decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(_r), border: Border.all(color: cLine)),
          child: Column(children: List.generate(_apps.length, (i) {
            final a = _apps[i];
            return ListTile(dense: true, title: Text('${a['name']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: cText)),
              subtitle: Text('${a['mb']} МБ', style: const TextStyle(fontSize: 11, color: cSub)),
              trailing: IconButton(icon: const Icon(Icons.close_rounded, color: cDanger, size: 19),
                onPressed: () async { await _act('kill', extra: {'target': '${a['name']}'}, confirm: 'Закрыть «${a['name']}»?'); _fetchApps(); }));
          }))),
      ]));

  // ---------- вкладка «Система» ----------
  Widget _systemTab() => ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 20), children: [
        ValueListenableBuilder<Map<String, dynamic>?>(valueListenable: _stat, builder: (_, s, __) {
          final cpu = ((s?['cpu'] ?? 0) as num).toDouble(), ram = ((s?['ram'] ?? 0) as num).toDouble(), disk = ((s?['disk'] ?? 0) as num).toDouble();
          return Column(children: [
            Row(children: [_Ring('CPU', cpu), const SizedBox(width: 8), _Ring('RAM', ram), const SizedBox(width: 8), _Ring('DISK', disk)]),
            const SizedBox(height: 12),
            Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(_r), border: Border.all(color: cLine)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('НАГРУЗКА', style: TextStyle(fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w800, color: cSub)),
                const SizedBox(height: 10),
                SizedBox(height: 80, width: double.infinity, child: CustomPaint(painter: _Graph(_cpuHist, _ramHist))),
              ])),
            const SizedBox(height: 12),
            Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(_r), border: Border.all(color: cLine)),
              child: Column(children: [
                _Row('ПК', widget.pcName), const Divider(height: 18, color: cLine),
                _Row('Работает', '${s?['uptime'] ?? '—'}'), const Divider(height: 18, color: cLine),
                _Row('Свободно', '${s?['free_gb'] ?? '—'} ГБ'),
                if (s?['battery'] != null) ...[const Divider(height: 18, color: cLine), _Row('Батарея', '${s!['battery']}%')],
              ])),
          ]);
        }),
        const SizedBox(height: 12),
        TextField(controller: _sayC, style: const TextStyle(color: cText), decoration: _inputDeco('Сказать вслух / показать на экране...')),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _WideBtn('Озвучить', () { final t = _sayC.text.trim(); if (t.isNotEmpty) { _act('say', extra: {'text': t}); _sayC.clear(); } }, accent: true)),
          const SizedBox(width: 8),
          Expanded(child: _WideBtn('Окно на ПК', () { final t = _sayC.text.trim(); if (t.isNotEmpty) { _act('msg', extra: {'text': t}); _sayC.clear(); } })),
        ]),
      ]);
}

// ---------- полноэкранный экран ----------
class _Fullscreen extends StatefulWidget {
  final Uint8List bytes;
  final Future<Uint8List> Function() onRefresh;
  final void Function(double rx, double ry) onTap;
  const _Fullscreen({required this.bytes, required this.onRefresh, required this.onTap});
  @override
  State<_Fullscreen> createState() => _FullscreenState();
}

class _FullscreenState extends State<_Fullscreen> {
  late Uint8List _b = widget.bytes;
  bool _busy = false;
  Future<void> _reload() async { setState(() => _busy = true); try { final x = await widget.onRefresh(); if (mounted && x.isNotEmpty) setState(() => _b = x); } catch (_) {} if (mounted) setState(() => _busy = false); }
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: cBg, title: const Text('Экран ПК', style: TextStyle(fontSize: 16)),
          actions: [IconButton(icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: cAccent, strokeWidth: 2)) : const Icon(Icons.refresh_rounded, color: cAccent), onPressed: _reload)]),
        body: InteractiveViewer(minScale: 1, maxScale: 5, child: Center(child: Builder(builder: (ctx) => GestureDetector(
          onDoubleTapDown: (d) { final box = ctx.findRenderObject() as RenderBox?; if (box == null) return; widget.onTap(d.localPosition.dx / box.size.width, d.localPosition.dy / box.size.height); },
          child: Image.memory(_b, fit: BoxFit.contain, gaplessPlayback: true),
        )))),
      );
}

// ---------- мелкие виджеты ----------
class _Metric extends StatelessWidget {
  final String label; final double v;
  const _Metric(this.label, this.v);
  @override
  Widget build(BuildContext context) => Expanded(child: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(18), border: Border.all(color: cLine)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(fontSize: 10, letterSpacing: 1, color: cSub, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text('${v.toStringAsFixed(0)}%', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: cText, fontFamily: 'monospace')),
      const SizedBox(height: 6),
      ClipRRect(borderRadius: BorderRadius.circular(3), child: LinearProgressIndicator(value: (v / 100).clamp(0.0, 1.0), minHeight: 3, color: v > 85 ? cDanger : cAccent, backgroundColor: cCard2)),
    ])));
}

class _ModeChip extends StatelessWidget {
  final String text; final bool on; final VoidCallback onTap;
  const _ModeChip(this.text, this.on, this.onTap);
  @override
  Widget build(BuildContext context) => GestureDetector(onTap: onTap, child: Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(color: on ? cAccent.withAlpha(28) : cCard2, borderRadius: BorderRadius.circular(9), border: Border.all(color: on ? cAccent : cLine)),
    child: Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: on ? cAccent : cSub))));
}

class _RoundIconBtn extends StatelessWidget {
  final IconData icon; final VoidCallback onTap; final bool accent;
  const _RoundIconBtn(this.icon, this.onTap, {this.accent = false});
  @override
  Widget build(BuildContext context) => InkWell(borderRadius: BorderRadius.circular(14), onTap: onTap, child: Container(width: 44, height: 38,
    decoration: BoxDecoration(color: cCard2, borderRadius: BorderRadius.circular(14), border: Border.all(color: cLine)),
    child: Icon(icon, size: 19, color: accent ? cAccent : cText)));
}

class _MediaBtn extends StatelessWidget {
  final IconData icon; final VoidCallback onTap; final bool big;
  const _MediaBtn(this.icon, this.onTap, {this.big = false});
  @override
  Widget build(BuildContext context) => InkWell(borderRadius: BorderRadius.circular(14), onTap: onTap, child: Container(width: big ? 56 : 44, height: big ? 48 : 42,
    decoration: BoxDecoration(color: big ? cAccent : Colors.transparent, borderRadius: BorderRadius.circular(14)),
    child: Icon(icon, size: big ? 26 : 22, color: big ? const Color(0xFF06231E) : cText)));
}

class _PowerTile extends StatelessWidget {
  final IconData icon; final String label; final VoidCallback onTap; final bool danger;
  const _PowerTile(this.icon, this.label, this.onTap, {this.danger = false});
  @override
  Widget build(BuildContext context) => InkWell(borderRadius: BorderRadius.circular(18), onTap: onTap, child: Container(padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(18), border: Border.all(color: danger ? cDanger.withAlpha(90) : cLine)),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, size: 24, color: danger ? cDanger : cText),
      const SizedBox(height: 6),
      Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: danger ? cDanger : cText)),
    ])));
}

class _Pill extends StatelessWidget {
  final String text; final VoidCallback onTap; final Color color;
  const _Pill(this.text, this.onTap, {this.color = cText});
  @override
  Widget build(BuildContext context) => Expanded(child: InkWell(borderRadius: BorderRadius.circular(14), onTap: onTap, child: Container(height: 42, alignment: Alignment.center,
    decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(14), border: Border.all(color: cLine)),
    child: Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: color)))));
}

class _WideBtn extends StatelessWidget {
  final String label; final VoidCallback onTap; final bool accent;
  const _WideBtn(this.label, this.onTap, {this.accent = false});
  @override
  Widget build(BuildContext context) => InkWell(borderRadius: BorderRadius.circular(16), onTap: onTap, child: Container(height: 52, alignment: Alignment.center,
    decoration: BoxDecoration(color: accent ? cAccent : cCard, borderRadius: BorderRadius.circular(16), border: Border.all(color: accent ? cAccent : cLine)),
    child: Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: accent ? const Color(0xFF06231E) : cText))));
}

class _Section extends StatelessWidget {
  final String t;
  const _Section(this.t);
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 8, left: 2),
    child: Text(t, style: const TextStyle(fontSize: 11, letterSpacing: 1.2, fontWeight: FontWeight.w800, color: cSub)));
}

class _Chips extends StatelessWidget {
  final List<String> items; final void Function(String) onTap;
  const _Chips(this.items, this.onTap);
  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, runSpacing: 6, children: items.map((e) => InkWell(borderRadius: BorderRadius.circular(12), onTap: () => onTap(e),
    child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9), decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(12), border: Border.all(color: cLine)),
      child: Text(e, style: const TextStyle(fontSize: 12.5, color: cText, fontWeight: FontWeight.w600))))).toList());
}

class _Row extends StatelessWidget {
  final String k, v;
  const _Row(this.k, this.v);
  @override
  Widget build(BuildContext context) => Row(children: [Text(k, style: const TextStyle(color: cSub, fontSize: 13)), const Spacer(), Text(v, style: const TextStyle(color: cText, fontWeight: FontWeight.w700, fontSize: 13))]);
}

class _Ring extends StatelessWidget {
  final String label; final double v;
  const _Ring(this.label, this.v);
  @override
  Widget build(BuildContext context) => Expanded(child: Container(padding: const EdgeInsets.symmetric(vertical: 14), decoration: BoxDecoration(color: cCard, borderRadius: BorderRadius.circular(_r), border: Border.all(color: cLine)),
    child: Column(children: [
      SizedBox(width: 64, height: 64, child: CustomPaint(painter: _RingPainter(v), child: Center(child: Text('${v.toStringAsFixed(0)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: cText, fontFamily: 'monospace'))))),
      const SizedBox(height: 6),
      Text(label, style: const TextStyle(fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w800, color: cSub)),
    ])));
}

class _RingPainter extends CustomPainter {
  final double v;
  _RingPainter(this.v);
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 4;
    canvas.drawCircle(c, r, Paint()..color = cCard2..style = PaintingStyle.stroke..strokeWidth = 6);
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, (v.clamp(0, 100) / 100) * 2 * math.pi, false,
      Paint()..color = v > 85 ? cDanger : cAccent..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeWidth = 6);
  }
  @override
  bool shouldRepaint(_RingPainter o) => o.v != v;
}

class _Graph extends CustomPainter {
  final List<double> cpu, ram;
  _Graph(this.cpu, this.ram);
  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = cLine..strokeWidth = 1;
    for (final f in [0.33, 0.66]) { canvas.drawLine(Offset(0, size.height * f), Offset(size.width, size.height * f), grid); }
    _line(canvas, size, ram, const Color(0xFF9D9DB4));
    _line(canvas, size, cpu, cAccent);
  }
  void _line(Canvas c, Size s, List<double> vals, Color color) {
    if (vals.length < 2) return;
    final p = Path();
    for (var i = 0; i < vals.length; i++) {
      final x = i / (vals.length - 1) * s.width, y = s.height - vals[i].clamp(0, 100) / 100 * s.height;
      i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    c.drawPath(p, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2..strokeCap = StrokeCap.round);
  }
  @override
  bool shouldRepaint(_Graph o) => true;
}
