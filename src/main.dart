import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// ============================================================================
// PC CONTROL · STABLE MINIMAL v3
// Чистый, лёгкий, без сканера, без камеры, без тяжёлых эффектов.
// ============================================================================

const C_BG = Color(0xFF0E1116);
const C_SURFACE = Color(0xFF151922);
const C_CARD = Color(0xFF1B202A);
const C_LINE = Color(0xFF2A313F);
const C_TEXT = Color(0xFFF2F5F9);
const C_MUTED = Color(0xFF9BA5B7);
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
// ПЕРВЫЙ ЗАПУСК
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
    intro = !(p.getBool('seen_intro_v3') ?? false);
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        backgroundColor: C_BG,
        body: Center(
          child: CircularProgressIndicator(color: C_ACCENT, strokeWidth: 2),
        ),
      );
    }
    return intro ? const IntroScreen() : const PairScreen();
  }
}

class IntroScreen extends StatelessWidget {
  const IntroScreen({super.key});

  Future<void> _next(BuildContext context) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('seen_intro_v3', true);
    if (!context.mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const PairScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C_BG,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: C_CARD,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: C_LINE),
                    ),
                    child: const Icon(Icons.desktop_windows, size: 30, color: C_ACCENT),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'PC Control',
                    style: TextStyle(color: C_TEXT, fontSize: 32, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Спокойный и лёгкий пульт для вашего компьютера.',
                    style: TextStyle(color: C_MUTED, fontSize: 15, height: 1.45),
                  ),
                  const SizedBox(height: 24),
                  windowCard(
                    title: 'Что это',
                    child: const Text(
                      'Управляйте экраном, мышью, клавиатурой, программами, звуком и питанием ПК прямо с телефона.',
                      style: TextStyle(color: C_MUTED, fontSize: 13, height: 1.45),
                    ),
                  ),
                  const SizedBox(height: 12),
                  windowCard(
                    title: 'Как подключиться',
                    child: Column(
                      children: const [
                        introLine('1', 'Откройте код на ПК', 'Там будет 6 цифр и адрес компьютера.'),
                        SizedBox(height: 14),
                        introLine('2', 'Введите адрес и код', 'После первого входа ПК запомнится.'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  windowCard(
                    title: 'Важно',
                    child: const Text(
                      'В Wi-Fi работает сразу. Для мобильного интернета включите Tailscale на ПК и телефоне, затем используйте адрес 100.x.x.x.',
                      style: TextStyle(color: C_MUTED, fontSize: 13, height: 1.45),
                    ),
                  ),
                  const SizedBox(height: 26),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      onPressed: () => _next(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: C_ACCENT,
                        foregroundColor: C_BG,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      child: const Text(
                        'Понятно, начать',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Center(
                    child: Text('adreson · adm.ryn', style: TextStyle(color: C_MUTED, fontSize: 12)),
                  ),
                ],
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
    final r = await http
        .post(
          Uri.parse('$base/api/pair'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'code': code, 'device': 'Android'}),
        )
        .timeout(const Duration(seconds: 7));

    Map<String, dynamic> body = {};
    try {
      body = Map<String, dynamic>.from(jsonDecode(r.body) as Map);
    } catch (_) {}

    if (r.statusCode != 200) {
      throw Exception(body['error'] ?? 'Неверный код');
    }
    return body;
  }

  Future<Map<String, dynamic>> status() async {
    final r = await http
        .get(Uri.parse('$base/api/status'), headers: headers)
        .timeout(const Duration(seconds: 5));

    if (r.statusCode == 401) throw Exception('unauthorized');
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return Map<String, dynamic>.from(jsonDecode(r.body) as Map);
  }

  Future<Shot> screenshot({int width = 720, int quality = 52}) async {
    final r = await http
        .get(
          Uri.parse('$base/api/screenshot?w=$width&q=$quality&cursor=1'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 10));

    if (r.statusCode == 401) throw Exception('unauthorized');
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');

    final w = double.tryParse(r.headers['x-w'] ?? '') ?? 16;
    final h = double.tryParse(r.headers['x-h'] ?? '') ?? 9;
    return Shot(r.bodyBytes, w / h);
  }

  Future<Map<String, dynamic>> programs() async {
    final r = await http
        .get(Uri.parse('$base/api/programs'), headers: headers)
        .timeout(const Duration(seconds: 5));

    if (r.statusCode != 200) return {};
    return Map<String, dynamic>.from(jsonDecode(r.body) as Map);
  }

  Future<List<Map<String, dynamic>>> apps() async {
    final r = await http
        .get(Uri.parse('$base/api/apps'), headers: headers)
        .timeout(const Duration(seconds: 5));

    if (r.statusCode != 200) return [];

    final data = Map<String, dynamic>.from(jsonDecode(r.body) as Map);
    final list = data['apps'] as List?;
    if (list == null) return [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> action(String act, [Map<String, dynamic> extra = const {}]) async {
    final body = <String, dynamic>{'action': act};
    body.addAll(extra);

    final r = await http
        .post(
          Uri.parse('$base/api/action'),
          headers: {'X-Token': token, 'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 6));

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
// ПОДКЛЮЧЕНИЕ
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
        if (mounted) _open(api, name);
      } else {
        final p = await SharedPreferences.getInstance();
        api.token = p.getString('token') ?? '';
        if (api.token.isEmpty) throw Exception('Введите код с экрана ПК');

        final s = await api.status();
        if (mounted) _open(api, sstr(s, 'name') == '—' ? 'PC' : sstr(s, 'name'));
      }
    } catch (e) {
      if (mounted) {
        setState(() => err = e.toString().replaceAll('Exception: ', ''));
      }
    }

    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C_BG,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: C_CARD,
                      borderRadius: BorderRadius.circular(19),
                      border: Border.all(color: C_LINE),
                    ),
                    child: const Icon(Icons.desktop_windows, size: 30, color: C_ACCENT),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Подключение',
                    style: TextStyle(color: C_TEXT, fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Введите адрес и код из окна на компьютере',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: C_MUTED, fontSize: 13),
                  ),
                  const SizedBox(height: 24),
                  windowCard(
                    title: 'Данные подключения',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const fieldLabel('АДРЕС ПК'),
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
                        const fieldLabel('КОД С ЭКРАНА ПК'),
                        const SizedBox(height: 7),
                        TextField(
                          controller: codeC,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: C_ACCENT,
                            fontFamily: 'monospace',
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 8,
                          ),
                          decoration: inputDeco('000 000'),
                        ),
                        const SizedBox(height: 18),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton(
                            onPressed: loading ? null : _connect,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: C_ACCENT,
                              foregroundColor: C_BG,
                              elevation: 0,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                            ),
                            child: loading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(color: C_BG, strokeWidth: 2),
                                  )
                                : const Text(
                                    'Подключиться',
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                                  ),
                          ),
                        ),
                        if (err.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: C_PINK.withAlpha(25),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: C_PINK.withAlpha(80)),
                            ),
                            child: Text(
                              err,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: C_PINK, fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Для мобильного интернета включите Tailscale на ПК и телефоне, затем введите адрес 100.x.x.x',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: C_MUTED, fontSize: 11, height: 1.4),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// ГЛАВНОЕ ПРИЛОЖЕНИЕ
// ============================================================================

enum ScreenMode { pause, auto, live }

class HomeScreen extends StatefulWidget {
  final Api api;
  final String pcName;

  const HomeScreen({
    super.key,
    required this.api,
    required this.pcName,
  });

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
      if (!disposed && mounted) _openFullscreen(s);
    } catch (_) {
      _toast('Не удалось получить HD-кадр', C_PINK);
    }
  }

  Future<void> _fetchPrograms() async {
    try {
      final r = await widget.api.programs();
      if (disposed) return;
      setState(() {
        programs = listOf(r['programs']);
        sites = listOf(r['sites']);
        custom = listOf(r['buttons']);
        if (programs.isEmpty && sites.isEmpty && custom.isEmpty) {
          programs = listOf(r['items']);
        }
      });
    } catch (_) {}
  }

  List<String> listOf(dynamic v) {
    if (v is List) return v.map((e) => e.toString()).toList();
    if (v is Map) return v.keys.map((e) => e.toString()).toList();
    return [];
  }

  Future<void> _fetchApps() async {
    if (appsLoading) return;
    setState(() => appsLoading = true);
    final list = await widget.api.apps();
    if (!disposed) {
      setState(() {
        apps = list.take(12).toList();
        appsLoading = false;
      });
    }
  }

  Future<void> _logout() async {
    final p = await SharedPreferences.getInstance();
    await p.clear();
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const PairScreen()),
        (_) => false,
      );
    }
  }

  Future<void> _act(
    String act, {
    Map<String, dynamic> extra = const {},
    String? confirmTitle,
    String? confirmSub,
    bool silent = false,
  }) async {
    if (confirmTitle != null) {
      final ok = await _confirm(confirmTitle, confirmSub ?? 'Подтвердите действие');
      if (ok != true || !mounted) return;
    }

    if (!silent) HapticFeedback.lightImpact();

    try {
      await widget.api.action(act, extra);
      if (!silent && mounted) _toast('Готово', C_GOOD);

      if (act == 'open' || act == 'minimize' || act == 'mouse_abs' || act == 'msg') {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (!disposed && tab <= 1) _grabFrame();
        });
      }
    } catch (e) {
      if (!mounted) return;
      var msg = e.toString().replaceAll('Exception: ', '');
      if (msg.toLowerCase().contains('unknown action')) {
        msg = 'Обновите PCBot.exe на ПК';
      }
      _toast(msg, C_PINK);
    }
  }

  void _toast(String msg, Color color) {
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 10),
            Expanded(child: Text(msg, style: const TextStyle(color: C_TEXT, fontWeight: FontWeight.w600))),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: C_CARD,
        duration: const Duration(milliseconds: 1500),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(13),
          side: BorderSide(color: color.withAlpha(70)),
        ),
      ),
    );
  }

  Future<bool?> _confirm(String title, String sub) {
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: C_SURFACE,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 36, height: 4, decoration: BoxDecoration(color: C_LINE, borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 18),
            Text(title, style: const TextStyle(color: C_TEXT, fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(sub, textAlign: TextAlign.center, style: const TextStyle(color: C_MUTED, fontSize: 13)),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: C_LINE),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('Отмена', style: TextStyle(color: C_TEXT, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: C_PINK,
                        foregroundColor: C_BG,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('Подтвердить', style: TextStyle(fontWeight: FontWeight.w800)),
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

  void _moveMouse(double dx, double dy) {
    mdx += dx * 2.0;
    mdy += dy * 2.0;
    mouseTimer ??= Timer(const Duration(milliseconds: 80), () {
      final x = mdx.round();
      final y = mdy.round();
      mdx = 0;
      mdy = 0;
      mouseTimer = null;
      if (x != 0 || y != 0) {
        widget.api.action('mouse_move', {'dx': x, 'dy': y}).catchError((_) {});
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C_BG,
      appBar: _appBar(),
      body: SafeArea(
        child: tab == 0
            ? _homeTab()
            : tab == 1
                ? _screenTab()
                : tab == 2
                    ? _inputTab()
                    : _moreTab(),
      ),
      bottomNavigationBar: _bottomBar(),
    );
  }

  PreferredSizeWidget _appBar() {
    return AppBar(
      backgroundColor: C_BG,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 18,
      title: Row(
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: onlineV,
            builder: (_, ok, __) => Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: ok ? C_GOOD : C_PINK,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.pcName,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: C_TEXT, fontSize: 16, fontWeight: FontWeight.w800),
                ),
                ValueListenableBuilder<int>(
                  valueListenable: pingV,
                  builder: (_, ms, __) => Text(
                    '${widget.api.host.startsWith('100.') ? '4G / Tailscale' : 'Wi-Fi'} · ${ms > 0 ? '$ms мс' : '...'}',
                    style: const TextStyle(color: C_MUTED, fontSize: 10, fontFamily: 'monospace'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Обновить',
          icon: const Icon(Icons.refresh, color: C_ACCENT, size: 21),
          onPressed: () {
            _fetchStatus();
            _grabFrame(width: 960, quality: 62);
          },
        ),
        IconButton(
          tooltip: 'Отключиться',
          icon: const Icon(Icons.power_settings_new, color: C_MUTED, size: 21),
          onPressed: () async {
            final ok = await _confirm('Отключиться от ПК?', 'Потом снова понадобится код');
            if (ok == true) _logout();
          },
        ),
      ],
    );
  }

  Widget _bottomBar() {
    final items = [
      [Icons.dashboard, 'Главная'],
      [Icons.image, 'Экран'],
      [Icons.touch_app, 'Ввод'],
      [Icons.more_horiz, 'Ещё'],
    ];

    return Container(
      decoration: const BoxDecoration(color: C_SURFACE, border: Border(top: BorderSide(color: C_LINE))),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: Row(
            children: List.generate(items.length, (i) {
              final active = tab == i;
              return Expanded(
                child: InkWell(
                  onTap: () => _setTab(i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(items[i][0] as IconData, size: 21, color: active ? C_ACCENT : C_MUTED),
                      const SizedBox(height: 3),
                      Text(
                        items[i][1] as String,
                        style: TextStyle(
                          color: active ? C_TEXT : C_MUTED,
                          fontSize: 11,
                          fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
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

  Widget _homeTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      children: [
        _statStrip(),
        const SizedBox(height: 12),
        _screenCard(height: 185),
        const SizedBox(height: 12),
        _messageCard(),
        const SizedBox(height: 12),
        _quickGrid(),
        const SizedBox(height: 12),
        _mediaBar(),
      ],
    );
  }

  Widget _screenTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      children: [
        _screenCard(height: 330),
        const SizedBox(height: 12),
        windowCard(
          title: 'Как показывать экран',
          child: const Text(
            'Пауза — не тратит трафик. Авто — лёгкие кадры раз в 1.5 секунды. LIVE — плавный режим без тяжёлого видеопотока. HD — один чёткий кадр с увеличением.',
            style: TextStyle(color: C_MUTED, fontSize: 13, height: 1.45),
          ),
        ),
        const SizedBox(height: 12),
        windowCard(
          title: 'Таймер выключения',
          child: Row(
            children: [
              timerPill('15 мин', () => _act('timer', extra: {'minutes': 15})),
              const SizedBox(width: 6),
              timerPill('30 мин', () => _act('timer', extra: {'minutes': 30})),
              const SizedBox(width: 6),
              timerPill('1 час', () => _act('timer', extra: {'minutes': 60})),
              const SizedBox(width: 6),
              timerPill('Сброс', () => _act('timer', extra: {'minutes': 0}), color: C_PINK),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statStrip() {
    return ValueListenableBuilder<Map<String, dynamic>?>(
      valueListenable: statV,
      builder: (_, s, __) {
        final cpu = dnum(s, 'cpu');
        final ram = dnum(s, 'ram');
        final disk = dnum(s, 'disk');
        return Row(
          children: [
            miniStat('CPU', cpu, cpu > 85 ? C_PINK : C_ACCENT),
            const SizedBox(width: 8),
            miniStat('RAM', ram, ram > 85 ? C_PINK : C_VIOLET),
            const SizedBox(width: 8),
            miniStat('DISK', disk, disk > 90 ? C_PINK : C_GOOD),
          ],
        );
      },
    );
  }

  Widget _screenCard({required double height}) {
    return windowCard(
      title: 'Экран ПК',
      trailing: ValueListenableBuilder<String>(
        valueListenable: shotInfoV,
        builder: (_, info, __) => Text(
          info,
          style: const TextStyle(color: C_MUTED, fontSize: 10, fontFamily: 'monospace'),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ValueListenableBuilder<ScreenMode>(
            valueListenable: modeV,
            builder: (_, m, __) => Row(
              children: [
                modeChip('Пауза', m == ScreenMode.pause, C_MUTED, () => modeV.value = ScreenMode.pause),
                const SizedBox(width: 6),
                modeChip('Авто', m == ScreenMode.auto, C_ACCENT, () => modeV.value = ScreenMode.auto),
                const SizedBox(width: 6),
                modeChip('LIVE', m == ScreenMode.live, C_PINK, () => modeV.value = ScreenMode.live),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Container(
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(
              color: C_BG,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: C_LINE),
            ),
            child: ValueListenableBuilder<Shot?>(
              valueListenable: shotV,
              builder: (_, current, __) {
                if (current == null) {
                  return const Center(
                    child: CircularProgressIndicator(color: C_ACCENT, strokeWidth: 2),
                  );
                }

                return LayoutBuilder(
                  builder: (ctx, con) {
                    final box = con.biggest;
                    return GestureDetector(
                      onTapUp: (d) {
                        final rect = containRect(box, current.aspect);
                        if (!rect.contains(d.localPosition)) return;

                        if (tapV.value) {
                          final rx = ((d.localPosition.dx - rect.left) / rect.width).clamp(0.0, 1.0);
                          final ry = ((d.localPosition.dy - rect.top) / rect.height).clamp(0.0, 1.0);
                          _act('mouse_abs', extra: {'rx': rx, 'ry': ry, 'click': true}, silent: true);
                        } else {
                          _openFullscreen(current);
                        }
                      },
                      child: Image.memory(
                        current.bytes,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                      ),
                    );
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ValueListenableBuilder<bool>(
                  valueListenable: tapV,
                  builder: (_, enabled, __) => InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      tapV.value = !tapV.value;
                    },
                    child: Container(
                      height: 40,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: enabled ? C_ACCENT.withAlpha(26) : C_CARD,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: enabled ? C_ACCENT.withAlpha(90) : C_LINE),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.touch_app, size: 16, color: enabled ? C_ACCENT : C_MUTED),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              enabled ? 'Тап = клик по ПК' : 'Тап = открыть HD',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: enabled ? C_ACCENT : C_MUTED,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              smallBtn('HD', _openHd, color: C_TEXT, width: 58),
              const SizedBox(width: 6),
              smallBtn('Обновить', () => _grabFrame(width: 960, quality: 62), color: C_ACCENT, width: 92),
            ],
          ),
        ],
      ),
    );
  }

  void _openFullscreen(Shot initial) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullscreenScreen(
          initial: initial,
          onRefresh: _highShot,
        ),
      ),
    );
  }

  Widget _messageCard() {
    return windowCard(
      title: 'Прямо на компьютер',
      child: Column(
        children: [
          TextField(
            controller: sayC,
            style: const TextStyle(color: C_TEXT, fontSize: 14),
            decoration: inputDeco('Напишите текст…'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 44,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      final t = sayC.text.trim();
                      if (t.isEmpty) return _toast('Введите текст', C_AMBER);
                      _act('say', extra: {'text': t});
                      sayC.clear();
                    },
                    icon: const Icon(Icons.record_voice_over, size: 18),
                    label: const Text('Сказать', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: C_CARD,
                      foregroundColor: C_ACCENT,
                      elevation: 0,
                      side: const BorderSide(color: C_LINE),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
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
                      final t = sayC.text.trim();
                      if (t.isEmpty) return _toast('Введите текст', C_AMBER);
                      _act('msg', extra: {'text': t});
                      sayC.clear();
                    },
                    icon: const Icon(Icons.chat_bubble_outline, size: 18),
                    label: const Text('Окно', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: C_CARD,
                      foregroundColor: C_PINK,
                      elevation: 0,
                      side: const BorderSide(color: C_LINE),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _quickGrid() {
    return windowCard(
      title: 'Быстрые действия',
      child: GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.18,
        children: [
          quickTile(Icons.lock, 'Блок', C_VIOLET, () => _act('lock')),
          quickTile(Icons.remove_red_eye, 'Экран выкл', C_ACCENT, () => _act('screen_off')),
          quickTile(Icons.desktop_windows, 'Свернуть', C_GOOD, () => _act('minimize')),
          quickTile(Icons.bedtime, 'Сон', C_AMBER, () => _act(
            'sleep',
            confirmTitle: 'Усыпить ПК?',
            confirmSub: 'Разбудить с телефона не получится',
          )),
          quickTile(Icons.refresh, 'Перезапуск', C_PINK, () => _act(
            'restart',
            confirmTitle: 'Перезагрузить ПК?',
            confirmSub: 'Несохранённые данные пропадут',
          )),
          quickTile(Icons.power_settings_new, 'Выключить', C_PINK, () => _act(
            'shutdown',
            confirmTitle: 'Выключить ПК?',
            confirmSub: 'Компьютер выключится через 5 секунд',
          )),
        ],
      ),
    );
  }

  Widget _mediaBar() {
    return windowCard(
      title: 'Звук и медиа',
      child: Row(
        children: [
          mediaBtn(Icons.skip_previous, () => _act('prev')),
          mediaBtn(Icons.volume_down, () => _act('volume_down')),
          mediaBtn(Icons.play_arrow, () => _act('playpause'), accent: true),
          mediaBtn(Icons.volume_up, () => _act('volume_up')),
          mediaBtn(Icons.volume_off, () => _act('mute'), color: C_AMBER),
          mediaBtn(Icons.skip_next, () => _act('next')),
        ],
      ),
    );
  }

  Widget _inputTab() {
    final keys = ['Space', 'Enter', 'Esc', 'Tab', 'Alt+Tab', 'Alt+F4', 'F11', 'Win+D'];

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      children: [
        windowCard(
          title: 'Тачпад',
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onPanUpdate: (d) => _moveMouse(d.delta.dx, d.delta.dy),
                      onTap: () => _act('mouse_click', silent: true),
                      onLongPress: () {
                        HapticFeedback.mediumImpact();
                        _act('mouse_rclick', silent: true);
                      },
                      child: Container(
                        height: 220,
                        decoration: BoxDecoration(
                          color: C_BG,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: C_LINE),
                        ),
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.touch_app, size: 34, color: C_ACCENT),
                            SizedBox(height: 8),
                            Text('Тап — ЛКМ', style: TextStyle(color: C_TEXT, fontWeight: FontWeight.w700)),
                            SizedBox(height: 3),
                            Text('Удержание — ПКМ', style: TextStyle(color: C_MUTED, fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onVerticalDragUpdate: (d) {
                      if (d.delta.dy.abs() > 2) {
                        widget.api
                            .action('mouse_scroll', {'delta': d.delta.dy < 0 ? 120 : -120})
                            .catchError((_) {});
                      }
                    },
                    child: Container(
                      width: 42,
                      height: 220,
                      decoration: BoxDecoration(
                        color: C_CARD,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: C_LINE),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Icon(Icons.arrow_upward, color: C_MUTED, size: 18),
                          RotatedBox(
                            quarterTurns: 3,
                            child: Text('СКРОЛЛ', style: TextStyle(color: C_MUTED, fontSize: 10, fontWeight: FontWeight.w800)),
                          ),
                          Icon(Icons.arrow_downward, color: C_MUTED, size: 18),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  padBtn('ЛКМ', () => _act('mouse_click', silent: true)),
                  const SizedBox(width: 8),
                  padBtn('2× ЛКМ', () => _act('mouse_dclick', silent: true)),
                  const SizedBox(width: 8),
                  padBtn('ПКМ', () => _act('mouse_rclick', silent: true)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        windowCard(
          title: 'Горячие клавиши',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: keys
                .map(
                  (k) => InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: () => _act('key', extra: {'key': k}),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: C_CARD,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: C_LINE),
                      ),
                      child: Text(k, style: const TextStyle(color: C_TEXT, fontFamily: 'monospace', fontSize: 12)),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 12),
        windowCard(
          title: 'Печать текста',
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: typeC,
                  style: const TextStyle(color: C_TEXT, fontSize: 14),
                  decoration: inputDeco('Текст для ПК…'),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 48,
                width: 50,
                child: ElevatedButton(
                  onPressed: () {
                    final t = typeC.text;
                    if (t.isEmpty) return;
                    _act('type_text', extra: {'text': t});
                    typeC.clear();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: C_ACCENT,
                    foregroundColor: C_BG,
                    elevation: 0,
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                  ),
                  child: const Icon(Icons.send, size: 19),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _moreTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      children: [
        if (custom.isNotEmpty) ...[
          windowCard(
            title: 'Мои кнопки',
            child: launchWrap(custom, (t) => _act('open', extra: {'target': t})),
          ),
          const SizedBox(height: 12),
        ],
        if (programs.isNotEmpty) ...[
          windowCard(
            title: 'Программы',
            child: launchWrap(programs, (t) => _act('open', extra: {'target': t})),
          ),
          const SizedBox(height: 12),
        ],
        if (sites.isNotEmpty) ...[
          windowCard(
            title: 'Сайты',
            child: launchWrap(sites, (t) => _act('open', extra: {'target': t})),
          ),
          const SizedBox(height: 12),
        ],
        windowCard(
          title: 'Процессы',
          trailing: TextButton(
            onPressed: _fetchApps,
            child: const Text('Обновить', style: TextStyle(color: C_ACCENT, fontSize: 12)),
          ),
          child: appsLoading
              ? const Padding(
                  padding: EdgeInsets.all(18),
                  child: Center(child: CircularProgressIndicator(color: C_ACCENT, strokeWidth: 2)),
                )
              : apps.isEmpty
                  ? const Text(
                      'Нажмите «Обновить», чтобы увидеть запущенные программы.',
                      style: TextStyle(color: C_MUTED, fontSize: 13),
                    )
                  : Column(
                      children: List.generate(apps.length, (i) {
                        final a = apps[i];
                        final name = (a['name'] ?? '').toString();
                        final mb = a['mb'] ?? 0;
                        return Column(
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.memory, size: 17, color: C_ACCENT),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    name,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: C_TEXT, fontSize: 13, fontWeight: FontWeight.w600),
                                  ),
                                ),
                                Text('$mb МБ', style: const TextStyle(color: C_MUTED, fontSize: 11)),
                                IconButton(
                                  icon: const Icon(Icons.close, color: C_PINK, size: 18),
                                  onPressed: () async {
                                    await _act(
                                      'kill',
                                      extra: {'target': name},
                                      confirmTitle: 'Закрыть $name?',
                                      confirmSub: 'Несохранённые данные пропадут',
                                    );
                                    _fetchApps();
                                  },
                                ),
                              ],
                            ),
                            if (i < apps.length - 1) const Divider(height: 12, color: C_LINE),
                          ],
                        );
                      }),
                    ),
        ),
        const SizedBox(height: 12),
        ValueListenableBuilder<Map<String, dynamic>?>(
          valueListenable: statV,
          builder: (_, s, __) => windowCard(
            title: 'Информация',
            child: Column(
              children: [
                infoRow('Компьютер', widget.pcName),
                const SizedBox(height: 8),
                infoRow('Канал', widget.api.host.startsWith('100.') ? '4G / Tailscale' : 'Wi-Fi'),
                const SizedBox(height: 8),
                infoRow('Работает', sstr(s, 'uptime')),
                const SizedBox(height: 8),
                infoRow('Свободно', '${sstr(s, 'free_gb')} ГБ'),
                if (s?['battery'] != null) ...[
                  const SizedBox(height: 8),
                  infoRow('Батарея', '${s!['battery']}%'),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// ПОЛНЫЙ ЭКРАН HD
// ============================================================================

class FullscreenScreen extends StatefulWidget {
  final Shot initial;
  final Future<Shot> Function() onRefresh;

  const FullscreenScreen({
    super.key,
    required this.initial,
    required this.onRefresh,
  });

  @override
  State<FullscreenScreen> createState() => _FullscreenScreenState();
}

class _FullscreenScreenState extends State<FullscreenScreen> {
  late Shot current = widget.initial;
  bool busy = false;

  Future<void> _reload() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final s = await widget.onRefresh();
      if (mounted) setState(() => current = s);
    } catch (_) {}
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C_BG,
      appBar: AppBar(
        backgroundColor: C_BG,
        surfaceTintColor: Colors.transparent,
        title: const Text('HD экран · зум пальцами', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: C_ACCENT, strokeWidth: 2))
                : const Icon(Icons.refresh, color: C_ACCENT),
            onPressed: _reload,
          ),
        ],
      ),
      body: InteractiveViewer(
        minScale: 1,
        maxScale: 5,
        child: Center(child: Image.memory(current.bytes, fit: BoxFit.contain, gaplessPlayback: true)),
      ),
    );
  }
}

// ============================================================================
// ЛЁГКИЕ КОМПОНЕНТЫ
// ============================================================================

Widget windowCard({
  required String title,
  required Widget child,
  Widget? trailing,
}) {
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: C_SURFACE,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: C_LINE),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Row(
              children: [
                dot(C_LINE),
                const SizedBox(width: 4),
                dot(C_LINE),
                const SizedBox(width: 4),
                dot(C_ACCENT),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(title, style: const TextStyle(color: C_TEXT, fontSize: 14, fontWeight: FontWeight.w800)),
            ),
            if (trailing != null) trailing,
          ],
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

Widget dot(Color color) => Container(
      width: 6,
      height: 6,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );

Widget introLine(String mark, String title, String sub) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: C_CARD,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: C_LINE),
        ),
        child: Text(mark, style: const TextStyle(color: C_ACCENT, fontWeight: FontWeight.w800, fontSize: 12)),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(color: C_TEXT, fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 2),
            Text(sub, style: const TextStyle(color: C_MUTED, fontSize: 12, height: 1.35)),
          ],
        ),
      ),
    ],
  );
}

class fieldLabel extends StatelessWidget {
  final String text;
  const fieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(color: C_MUTED, fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1),
    );
  }
}

InputDecoration inputDeco(String hint) => InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: C_MUTED.withAlpha(110)),
      filled: true,
      fillColor: C_BG,
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: C_LINE)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: C_LINE)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: const BorderSide(color: C_ACCENT)),
    );

Widget miniStat(String label, double value, Color color) {
  final v = value.clamp(0.0, 100.0);
  return Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: C_SURFACE,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: C_LINE),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label, style: const TextStyle(color: C_MUTED, fontSize: 9, fontWeight: FontWeight.w800)),
              const Spacer(),
              Text('${v.round()}%',
                  style: const TextStyle(color: C_TEXT, fontSize: 12, fontWeight: FontWeight.w800, fontFamily: 'monospace')),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: v / 100, minHeight: 4, color: color, backgroundColor: C_CARD),
          ),
        ],
      ),
    ),
  );
}

Widget modeChip(String text, bool active, Color color, VoidCallback onTap) {
  return InkWell(
    borderRadius: BorderRadius.circular(10),
    onTap: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: active ? color.withAlpha(30) : C_CARD,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: active ? color : C_LINE),
      ),
      child: Text(text, style: TextStyle(color: active ? color : C_MUTED, fontSize: 11, fontWeight: FontWeight.w800)),
    ),
  );
}

Widget smallBtn(String text, VoidCallback onTap, {Color color = C_TEXT, double width = 58}) {
  return SizedBox(
    width: width,
    height: 40,
    child: ElevatedButton(
      onPressed: onTap,
      style: ElevatedButton.styleFrom(
        backgroundColor: C_CARD,
        foregroundColor: color,
        elevation: 0,
        side: const BorderSide(color: C_LINE),
        padding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
    ),
  );
}

Widget quickTile(IconData icon, String label, Color color, VoidCallback onTap) {
  return InkWell(
    borderRadius: BorderRadius.circular(18),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: C_SURFACE,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: C_LINE),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: color.withAlpha(28), borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, size: 19, color: color),
          ),
          const SizedBox(height: 6),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: C_TEXT, fontSize: 11, fontWeight: FontWeight.w700)),
        ],
      ),
    ),
  );
}

Widget mediaBtn(IconData icon, VoidCallback onTap, {bool accent = false, Color color = C_TEXT}) {
  return Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        height: 42,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: accent ? C_ACCENT : C_CARD,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 20, color: accent ? C_BG : color),
      ),
    ),
  );
}

Widget padBtn(String label, VoidCallback onTap) {
  return Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: C_CARD,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C_LINE),
        ),
        child: Text(label, style: const TextStyle(color: C_TEXT, fontWeight: FontWeight.w800, fontSize: 12)),
      ),
    ),
  );
}

Widget timerPill(String label, VoidCallback onTap, {Color color = C_TEXT}) {
  return Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: C_CARD,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: C_LINE),
        ),
        child: Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
      ),
    ),
  );
}

Widget launchWrap(List<String> items, void Function(String) onTap) {
  return Wrap(
    spacing: 8,
    runSpacing: 8,
    children: items.take(12).map((e) {
      return InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onTap(e),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: C_CARD,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: C_LINE),
          ),
          child: Text(e, style: const TextStyle(color: C_TEXT, fontSize: 12, fontWeight: FontWeight.w700)),
        ),
      );
    }).toList(),
  );
}

Widget infoRow(String k, String v) {
  return Row(
    children: [
      Text(k, style: const TextStyle(color: C_MUTED, fontSize: 13)),
      const Spacer(),
      Flexible(
        child: Text(
          v,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: C_TEXT, fontSize: 13, fontWeight: FontWeight.w700, fontFamily: 'monospace'),
        ),
      ),
    ],
  );
}

Rect containRect(Size box, double aspect) {
  if (box.width <= 0 || box.height <= 0 || aspect <= 0) return Rect.zero;
  final boxAspect = box.width / box.height;
  double w;
  double h;
  if (boxAspect > aspect) {
    h = box.height;
    w = h * aspect;
  } else {
    w = box.width;
    h = w / aspect;
  }
  return Rect.fromLTWH((box.width - w) / 2, (box.height - h) / 2, w, h);
}
