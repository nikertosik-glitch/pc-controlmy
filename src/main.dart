import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// ============================================================================
// PC CONTROL · CLEAN DARK v5
// Красивый, спокойный, лёгкий. Без QR, камеры и тяжёлых эффектов.
// ============================================================================

const C_BG = Color(0xFF0B0E13);
const C_SURFACE = Color(0xFF11161F);
const C_CARD = Color(0xFF171E2A);
const C_CARD2 = Color(0xFF1D2635);
const C_LINE = Color(0xFF263242);
const C_TEXT = Color(0xFFF4F7FB);
const C_MUTED = Color(0xFF93A0B7);
const C_ACCENT = Color(0xFF7DE2D1);
const C_PINK = Color(0xFFFF8FA3);
const C_VIOLET = Color(0xFFB9A8FF);
const C_GOOD = Color(0xFF9CE58C);
const C_AMBER = Color(0xFFFFD27D);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: C_BG,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const App());
}

double dnum(Map<String, dynamic>? m, String k) {
  final v = m?[k];
  return v is num ? v.toDouble() : 0.0;
}

String sstr(Map<String, dynamic>? m, String k) {
  final v = m?[k];
  return v == null ? '—' : v.toString();
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PC Control',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: C_BG,
        colorScheme: const ColorScheme.dark(
          primary: C_ACCENT,
          secondary: C_PINK,
          surface: C_SURFACE,
        ),
      ),
      home: const Gate(),
    );
  }
}

// ============================================================================
// Первый запуск
// ============================================================================

class Gate extends StatefulWidget {
  const Gate({super.key});

  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  bool loading = true;
  bool intro = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final p = await SharedPreferences.getInstance();
    intro = !(p.getBool('seen_intro_v5') ?? false);
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        backgroundColor: C_BG,
        body: Center(child: CircularProgressIndicator(color: C_ACCENT, strokeWidth: 2)),
      );
    }
    return intro ? const IntroScreen() : const PairScreen();
  }
}

class IntroScreen extends StatelessWidget {
  const IntroScreen({super.key});

  Future<void> _next(BuildContext context) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('seen_intro_v5', true);
    if (!context.mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const PairScreen()));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C_BG,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF17142B), C_BG, Color(0xFF06201D)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 22),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  children: [
                    const _PortalLogo(size: 92),
                    const SizedBox(height: 20),
                    const Text(
                      'PC Control',
                      style: TextStyle(
                        color: C_TEXT,
                        fontSize: 36,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Твой компьютер в кармане',
                      style: TextStyle(
                        color: C_ACCENT,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Красивый и быстрый пульт для управления ПК с телефона.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: C_MUTED, fontSize: 14, height: 1.4),
                    ),
                    const SizedBox(height: 24),

                    windowCard(
                      title: 'Что внутри',
                      child: Column(
                        children: const [
                          IntroLine('01', 'Экран ПК', 'Скриншоты, Авто, LIVE, HD и клик прямо по картинке.'),
                          SizedBox(height: 12),
                          IntroLine('02', 'Управление', 'Мышь, клавиатура, звук, программы и питание.'),
                          SizedBox(height: 12),
                          IntroLine('03', 'Сообщения', 'Сказать вслух или вывести окно на экран ПК.'),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    windowCard(
                      title: 'Как подключиться',
                      child: Column(
                        children: const [
                          IntroLine('1', 'Откройте код на ПК', 'В трее PCBot выберите «Код подключения».'),
                          SizedBox(height: 12),
                          IntroLine('2', 'Введите адрес и код', 'После первого входа ПК запомнится.'),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    windowCard(
                      title: 'Интернет',
                      child: const Text(
                        'В одной Wi-Fi сети работает сразу. Для мобильного интернета включите Tailscale на ПК и телефоне, затем используйте адрес 100.x.x.x.',
                        style: TextStyle(color: C_MUTED, fontSize: 13, height: 1.45),
                      ),
                    ),

                    const SizedBox(height: 26),

                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton(
                        onPressed: () => _next(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: C_ACCENT,
                          foregroundColor: C_BG,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: const Text(
                          'Войти в пульт  →',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),

                    const SizedBox(height: 14),
                    const Text('adreson · adm.ryn', style: TextStyle(color: C_MUTED, fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// API
// ============================================================================

class Shot {
  final Uint8List bytes;
  final double aspect;
  Shot(this.bytes, this.aspect);
}

class Api {
  final String host;
  final int port;
  String token;

  Api(this.host, this.port, this.token);

  String get base => 'http://$host:$port';
  Map<String, String> get headers => {'X-Token': token};

  Future<Map<String, dynamic>> pair(String code) async {
    final r = await http.post(
      Uri.parse('$base/api/pair'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'code': code, 'device': 'Android'}),
    ).timeout(const Duration(seconds: 7));

    Map<String, dynamic> body = {};
    try {
      body = Map<String, dynamic>.from(jsonDecode(r.body) as Map);
    } catch (_) {}

    if (r.statusCode != 200) throw Exception(body['error'] ?? 'Неверный код');
    return body;
  }

  Future<Map<String, dynamic>> status() async {
    final r = await http.get(
      Uri.parse('$base/api/status'),
      headers: headers,
    ).timeout(const Duration(seconds: 5));

    if (r.statusCode == 401) throw Exception('unauthorized');
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return Map<String, dynamic>.from(jsonDecode(r.body) as Map);
  }

  Future<Shot> screenshot({int width = 720, int quality = 52}) async {
    final r = await http.get(
      Uri.parse('$base/api/screenshot?w=$width&q=$quality&cursor=1'),
      headers: headers,
    ).timeout(const Duration(seconds: 10));

    if (r.statusCode == 401) throw Exception('unauthorized');
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');

    final w = double.tryParse(r.headers['x-w'] ?? '') ?? 16.0;
    final h = double.tryParse(r.headers['x-h'] ?? '') ?? 9.0;
    return Shot(r.bodyBytes, h == 0 ? 16 / 9 : w / h);
  }

  Future<Map<String, dynamic>> programs() async {
    final r = await http.get(
      Uri.parse('$base/api/programs'),
      headers: headers,
    ).timeout(const Duration(seconds: 5));

    if (r.statusCode != 200) return {};
    return Map<String, dynamic>.from(jsonDecode(r.body) as Map);
  }

  Future<List<Map<String, dynamic>>> apps() async {
    final r = await http.get(
      Uri.parse('$base/api/apps'),
      headers: headers,
    ).timeout(const Duration(seconds: 5));

    if (r.statusCode != 200) return [];
    final data = Map<String, dynamic>.from(jsonDecode(r.body) as Map);
    final list = data['apps'] as List?;
    if (list == null) return [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> action(String act, [Map<String, dynamic> extra = const {}]) async {
    final body = <String, dynamic>{'action': act};
    body.addAll(extra);

    final r = await http.post(
      Uri.parse('$base/api/action'),
      headers: {'X-Token': token, 'Content-Type': 'application/json'},
      body: jsonEncode(body),
    ).timeout(const Duration(seconds: 6));

    if (r.statusCode != 200) {
      String msg = 'Ошибка ${r.statusCode}';
      try {
        msg = Map<String, dynamic>.from(jsonDecode(r.body) as Map)['error'] ?? msg;
      } catch (_) {}
      throw Exception(msg);
    }
  }
}

// ============================================================================
// Подключение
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

  bool loading = false;
  String err = '';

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
    if (token.isEmpty || hostC.text.isEmpty) return;

    setState(() => loading = true);
    try {
      final api = Api(hostC.text, int.tryParse(portC.text) ?? 8766, token);
      final s = await api.status();
      if (mounted) _open(api, sstr(s, 'name') == '—' ? 'PC' : sstr(s, 'name'));
      return;
    } catch (_) {}

    if (mounted) setState(() => loading = false);
  }

  void _open(Api api, String name) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => HomeScreen(api: api, pcName: name)),
    );
  }

  Future<void> _connectedSheet(Api api, String name) async {
    final go = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: C_SURFACE,
      isDismissible: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: C_LINE,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: C_GOOD.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: C_GOOD.withOpacity(0.35)),
                ),
                child: const Icon(Icons.check_rounded, color: C_GOOD, size: 34),
              ),
              const SizedBox(height: 14),
              const Text(
                'Связь установлена',
                style: TextStyle(color: C_TEXT, fontSize: 22, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 6),
              Text(
                name,
                style: const TextStyle(
                  color: C_ACCENT,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'ПК готов к управлению',
                textAlign: TextAlign.center,
                style: TextStyle(color: C_MUTED, fontSize: 13),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: C_ACCENT,
                    foregroundColor: C_BG,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                  ),
                  child: const Text(
                    'Открыть пульт  →',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (go == true && mounted) _open(api, name);
  }

  Future<void> _connect() async {
    final host = hostC.text.trim();
    if (host.isEmpty) {
      setState(() => err = 'Введите адрес ПК с окна кода');
      return;
    }

    setState(() {
      loading = true;
      err = '';
    });

    try {
      final port = int.tryParse(portC.text.trim()) ?? 8766;
      final api = Api(host, port, '');
      final code = codeC.text.trim().replaceAll(' ', '').replaceAll('-', '');

      if (code.isNotEmpty) {
        final res = await api.pair(code);
        api.token = (res['token'] ?? '').toString();

        final p = await SharedPreferences.getInstance();
        await p.setString('host', host);
        await p.setString('port', port.toString());
        await p.setString('token', api.token);

        final name = (res['name'] ?? 'PC').toString();
        if (mounted) {
          setState(() => loading = false);
          await _connectedSheet(api, name);
        }
        return;
      } else {
        final p = await SharedPreferences.getInstance();
        api.token = p.getString('token') ?? '';
        if (api.token.isEmpty) throw Exception('Введите код с экрана ПК');

        final s = await api.status();
        final name = sstr(s, 'name') == '—' ? 'PC' : sstr(s, 'name');
        if (mounted) {
          setState(() => loading = false);
          await _connectedSheet(api, name);
        }
        return;
      }
    } catch (e) {
      if (mounted) setState(() => err = e.toString().replaceAll('Exception: ', ''));
    }

    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C_BG,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF17142B), C_BG, Color(0xFF06201D)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  children: [
                    const _PortalLogo(size: 84),
                    const SizedBox(height: 16),
                    const Text(
                      'Вход в пульт',
                      style: TextStyle(
                        color: C_TEXT,
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Введите адрес и код из окна на компьютере',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: C_MUTED, fontSize: 13),
                    ),
                    const SizedBox(height: 22),

                    windowCard(
                      title: 'Данные подключения',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const FieldLabel('АДРЕС ПК'),
                          const SizedBox(height: 7),
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: hostC,
                                  style: const TextStyle(
                                    color: C_TEXT,
                                    fontFamily: 'monospace',
                                    fontSize: 14,
                                  ),
                                  decoration: inputDeco('192.168.1.42 или 100.x.x.x'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 1,
                                child: TextField(
                                  controller: portC,
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: C_TEXT,
                                    fontFamily: 'monospace',
                                    fontSize: 14,
                                  ),
                                  decoration: inputDeco('8766'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const FieldLabel('КОД С ЭКРАНА ПК'),
                          const SizedBox(height: 7),
                          TextField(
                            controller: codeC,
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: C_ACCENT,
                              fontFamily: 'monospace',
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 8,
                            ),
                            decoration: inputDeco('000 000'),
                          ),
                          const SizedBox(height: 18),
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: ElevatedButton(
                              onPressed: loading ? null : _connect,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: C_ACCENT,
                                foregroundColor: C_BG,
                                elevation: 0,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                              ),
                              child: loading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(color: C_BG, strokeWidth: 2),
                                    )
                                  : const Text(
                                      'Подключиться  →',
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                                    ),
                            ),
                          ),
                          if (err.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: C_PINK.withOpacity(0.10),
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(color: C_PINK.withOpacity(0.35)),
                              ),
                              child: Text(
                                err,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: C_PINK,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    windowCard(
                      title: 'Подсказка',
                      child: const Text(
                        'На ПК: трей → «Код подключения». Для мобильного интернета включите Tailscale на ПК и телефоне, затем введите адрес 100.x.x.x.',
                        style: TextStyle(color: C_MUTED, fontSize: 12, height: 1.45),
                      ),
                    ),

                    const SizedBox(height: 14),
                    const Text(
                      'adreson · adm.ryn',
                      style: TextStyle(color: C_MUTED, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// Главное приложение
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
  int tab = 0;

  final statV = ValueNotifier<Map<String, dynamic>?>(null);
  final onlineV = ValueNotifier<bool>(true);
  final pingV = ValueNotifier<int>(0);
  final shotV = ValueNotifier<Shot?>(null);
  final shotInfoV = ValueNotifier<String>('Нажмите «Обновить»');
  final modeV = ValueNotifier<ScreenMode>(ScreenMode.pause);
  final tapV = ValueNotifier<bool>(true);

  List<String> programs = [];
  List<String> sites = [];
  List<String> custom = [];
  List<Map<String, dynamic>> apps = [];
  bool appsLoading = false;

  Timer? statTimer;
  Timer? mouseTimer;
  double mdx = 0;
  double mdy = 0;

  bool disposed = false;
  bool loopRunning = false;
  bool grabbing = false;

  final sayC = TextEditingController();
  final typeC = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchStatus();
    _fetchPrograms();
    _grabFrame();
    statTimer = Timer.periodic(const Duration(seconds: 3), (_) => _fetchStatus());
    _screenLoop();
  }

  @override
  void dispose() {
    disposed = true;
    statTimer?.cancel();
    mouseTimer?.cancel();
    statV.dispose();
    onlineV.dispose();
    pingV.dispose();
    shotV.dispose();
    shotInfoV.dispose();
    modeV.dispose();
    tapV.dispose();
    sayC.dispose();
    typeC.dispose();
    super.dispose();
  }

  void _setTab(int i) {
    HapticFeedback.selectionClick();
    setState(() => tab = i);
    if (i <= 1 && shotV.value == null) _grabFrame();
    if (i == 3) _fetchApps();
  }

  Future<void> _fetchStatus() async {
    if (disposed) return;
    final sw = Stopwatch()..start();
    try {
      final s = await widget.api.status();
      if (disposed) return;
      pingV.value = sw.elapsedMilliseconds;
      onlineV.value = true;
      statV.value = s;
    } catch (e) {
      if (disposed) return;
      if (e.toString().contains('unauthorized')) {
        _logout();
      } else {
        onlineV.value = false;
      }
    }
  }

  Future<void> _screenLoop() async {
    if (loopRunning) return;
    loopRunning = true;

    while (!disposed) {
      final m = modeV.value;
      if (tab <= 1 && m != ScreenMode.pause) {
        await _grabFrame(
          width: m == ScreenMode.live ? 640 : 800,
          quality: m == ScreenMode.live ? 45 : 58,
        );
        await Future.delayed(
          Duration(milliseconds: m == ScreenMode.live ? 260 : 1500),
        );
      } else {
        await Future.delayed(const Duration(milliseconds: 350));
      }
    }

    loopRunning = false;
  }

  Future<void> _grabFrame({int width = 720, int quality = 52}) async {
    if (disposed || grabbing) return;
    grabbing = true;
    final sw = Stopwatch()..start();

    try {
      final s = await widget.api.screenshot(width: width, quality: quality);
      if (disposed) return;
      shotV.value = s;
      shotInfoV.value = '${(s.bytes.length / 1024).round()} КБ · ${sw.elapsedMilliseconds} мс';
    } catch (_) {
      if (!disposed) shotInfoV.value = 'Нет кадра';
    } finally {
      grabbing = false;
    }
  }

  Future<Shot> _highShot() async {
    final s = await widget.api.screenshot(width: 1440, quality: 78);
    if (!disposed) {
      shotV.value = s;
      shotInfoV.value = 'HD · ${(s.bytes.length / 1024).round()} КБ';
    }
    return s;
  }

  Future<void> _openHd() async {
    try {
      final s = await _highShot();
      if (!disposed 
