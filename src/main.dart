import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// ============================================================================
// PC CONTROL · AURORA OBSIDIAN EDITION
// Лёгкий, быстрый и красивый пульт управления ПК (0 blur, 60 FPS на слабых ТВ/телефонах)
// ============================================================================

const kBg = Color(0xFF07080D);
const kSurface = Color(0xFF10131C);
const kCard = Color(0xFF171C28);
const kCardHi = Color(0xFF1F2536);
const kLine = Color(0xFF293247);
const kText = Color(0xFFF4F6FB);
const kMuted = Color(0xFF8C96AD);

const kCyan = Color(0xFF5EE6D0);
const kPink = Color(0xFFFF6B81);
const kPurple = Color(0xFF9D7BFF);
const kGreen = Color(0xFF8FF07A);
const kAmber = Color(0xFFFFC857);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: kBg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const PcControlApp());
}

double asDouble(Map<String, dynamic>? m, String k) {
  final v = m?[k];
  return v is num ? v.toDouble() : 0.0;
}

String asStr(Map<String, dynamic>? m, String k, [String fallback = '—']) {
  final v = m?[k];
  if (v == null) return fallback;
  final s = v.toString();
  return s.isEmpty ? fallback : s;
}

// ============================================================================
// МОДЕЛИ И API
// ============================================================================

class Shot {
  final Uint8List bytes;
  final double aspect;
  const Shot(this.bytes, this.aspect);
}

class Api {
  final String host;
  final int port;
  String token;

  Api(this.host, this.port, this.token);

  String get baseUrl => 'http://$host:$port';
  Map<String, String> get headers => {'X-Token': token};

  Future<Map<String, dynamic>> pair(String code) async {
    final r = await http
        .post(
          Uri.parse('$baseUrl/api/pair'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'code': code, 'device': 'Android'}),
        )
        .timeout(const Duration(seconds: 7));

    Map<String, dynamic> body = {};
    try {
      body = Map<String, dynamic>.from(jsonDecode(r.body) as Map);
    } catch (_) {}

    if (r.statusCode != 200) {
      throw Exception(body['error'] ?? 'Неверный или просроченный код');
    }
    return body;
  }

  Future<Map<String, dynamic>> status() async {
    final r = await http
        .get(Uri.parse('$baseUrl/api/status'), headers: headers)
        .timeout(const Duration(seconds: 5));

    if (r.statusCode == 401) throw Exception('unauthorized');
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return Map<String, dynamic>.from(jsonDecode(r.body) as Map);
  }

  Future<Shot> screenshot({int width = 720, int quality = 52}) async {
    final r = await http
        .get(
          Uri.parse('$baseUrl/api/screenshot?w=$width&q=$quality&cursor=1'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 10));

    if (r.statusCode == 401) throw Exception('unauthorized');
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');

    final w = double.tryParse(r.headers['x-w'] ?? '') ?? 16.0;
    final h = double.tryParse(r.headers['x-h'] ?? '') ?? 9.0;
    return Shot(r.bodyBytes, h <= 0 ? 16 / 9 : w / h);
  }

  Future<Map<String, dynamic>> programs() async {
    final r = await http
        .get(Uri.parse('$baseUrl/api/programs'), headers: headers)
        .timeout(const Duration(seconds: 5));

    if (r.statusCode != 200) return {};
    return Map<String, dynamic>.from(jsonDecode(r.body) as Map);
  }

  Future<List<Map<String, dynamic>>> apps() async {
    final r = await http
        .get(Uri.parse('$baseUrl/api/apps'), headers: headers)
        .timeout(const Duration(seconds: 5));

    if (r.statusCode != 200) return [];
    final data = Map<String, dynamic>.from(jsonDecode(r.body) as Map);
    final list = data['apps'] as List?;
    if (list == null) return [];
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> action(String act, [Map<String, dynamic> extra = const {}]) async {
    final payload = <String, dynamic>{'action': act};
    payload.addAll(extra);

    final r = await http
        .post(
          Uri.parse('$baseUrl/api/action'),
          headers: {'X-Token': token, 'Content-Type': 'application/json'},
          body: jsonEncode(payload),
        )
        .timeout(const Duration(seconds: 6));

    if (r.statusCode != 200) {
      String msg = 'Ошибка ${r.statusCode}';
      try {
        msg = (Map<String, dynamic>.from(jsonDecode(r.body) as Map)['error'] ?? msg).toString();
      } catch (_) {}
      throw Exception(msg);
    }
  }
}

// ============================================================================
// ВСПЛЫВАЮЩИЙ ОСТРОВОК-УВЕДОМЛЕНИЕ И КРАСИВЫЕ МОДАЛЬНЫЕ ОКНА
// ============================================================================

class TopToast {
  static OverlayEntry? _entry;
  static Timer? _timer;

  static void show(
    BuildContext context,
    String title, {
    String? sub,
    Color color = kCyan,
    IconData icon = Icons.check_circle_rounded,
  }) {
    _timer?.cancel();
    _entry?.remove();
    _entry = null;

    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;

    final entry = OverlayEntry(
      builder: (_) => _ToastBanner(
        title: title,
        sub: sub,
        color: color,
        icon: icon,
        onTap: dismiss,
      ),
    );

    _entry = entry;
    overlay.insert(entry);
    _timer = Timer(const Duration(milliseconds: 2100), dismiss);
  }

  static void dismiss() {
    _timer?.cancel();
    _timer = null;
    _entry?.remove();
    _entry = null;
  }
}

class _ToastBanner extends StatelessWidget {
  final String title;
  final String? sub;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  const _ToastBanner({
    required this.title,
    this.sub,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.of(context).padding.top + 10;
    return Positioned(
      top: topPad,
      left: 16,
      right: 16,
      child: Material(
        color: Colors.transparent,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 210),
          curve: Curves.easeOutCubic,
          builder: (_, t, child) => Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, -18 * (1 - t)),
              child: child,
            ),
          ),
          child: GestureDetector(
            onTap: onTap,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    color: kCardHi,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: color.withAlpha(130), width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0x99000000),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: color.withAlpha(32),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, color: color, size: 18),
                      ),
                      const SizedBox(width: 11),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: kText,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            if (sub != null && sub!.isNotEmpty)
                              Text(
                                sub!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: kMuted, fontSize: 11),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<bool?> showCoolPopup(
  BuildContext context, {
  required String title,
  required String sub,
  String okText = 'Подтвердить',
  String? cancelText = 'Отмена',
  Color color = kPink,
  IconData icon = Icons.warning_amber_rounded,
}) {
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: cancelText != null,
    barrierLabel: 'popup',
    barrierColor: const Color(0xC2000000),
    transitionDuration: const Duration(milliseconds: 180),
    pageBuilder: (ctx, a1, a2) {
      return Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: 340,
            margin: const EdgeInsets.symmetric(horizontal: 22),
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            decoration: BoxDecoration(
              color: kSurface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: color.withAlpha(115), width: 1.2),
              boxShadow: [
                BoxShadow(color: color.withAlpha(32), blurRadius: 24),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: color.withAlpha(28),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: color.withAlpha(90)),
                  ),
                  child: Icon(icon, color: color, size: 28),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: kText,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  sub,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kMuted, fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    if (cancelText != null) ...[
                      Expanded(
                        child: SizedBox(
                          height: 46,
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: kLine),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: Text(
                              cancelText,
                              style: const TextStyle(color: kText, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: SizedBox(
                        height: 46,
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: color,
                            foregroundColor: kBg,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            okText,
                            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    },
    transitionBuilder: (_, anim, __, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

// ============================================================================
// ФИРМЕННЫЙ ЛОГОТИП МОНИТОРА С АВРОРОЙ (КАК НА ПК)
// ============================================================================

class AuroraLogo extends StatelessWidget {
  final double size;
  const AuroraLogo({super.key, this.size = 76});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.30),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF7C5CFF), Color(0xFF191530), Color(0xFF22D3EE)],
        ),
        border: Border.all(color: kCyan.withAlpha(110), width: 1.2),
        boxShadow: [
          BoxShadow(color: kPurple.withAlpha(45), blurRadius: 18),
        ],
      ),
      child: CustomPaint(painter: _MonitorLogoPainter()),
    );
  }
}

class _MonitorLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * 0.055
      ..strokeCap = StrokeCap.round;

    final fill = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final scr = RRect.fromRectAndRadius(
      Rect.fromLTWH(s.width * 0.20, s.height * 0.24, s.width * 0.60, s.height * 0.42),
      Radius.circular(s.width * 0.08),
    );
    canvas.drawRRect(scr, stroke);

    canvas.drawRect(
      Rect.fromLTWH(s.width * 0.46, s.height * 0.66, s.width * 0.08, s.height * 0.09),
      fill,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(s.width * 0.33, s.height * 0.74, s.width * 0.34, s.height * 0.055),
        Radius.circular(s.width * 0.03),
      ),
      fill,
    );

    final center = Offset(s.width * 0.50, s.height * 0.455);
    final r = s.width * 0.095;
    final pwrStroke = Paint()
      ..color = kCyan
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * 0.042
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r),
      -math.pi * 0.30,
      math.pi * 1.60,
      false,
      pwrStroke,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - r * 1.15),
      Offset(center.dx, center.dy - r * 0.15),
      pwrStroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ============================================================================
// КОРНЕВОЕ ПРИЛОЖЕНИЕ И ПРИВЕТСТВИЕ
// ============================================================================

class PcControlApp extends StatelessWidget {
  const PcControlApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PC Control',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: kBg,
        colorScheme: const ColorScheme.dark(
          primary: kCyan,
          secondary: kPink,
          surface: kSurface,
        ),
      ),
      home: const Gate(),
    );
  }
}

class Gate extends StatefulWidget {
  const Gate({super.key});

  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  bool loading = true;
  bool showIntro = true;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final p = await SharedPreferences.getInstance();
    showIntro = !(p.getBool('seen_intro_v5') ?? false);
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        backgroundColor: kBg,
        body: Center(child: CircularProgressIndicator(color: kCyan, strokeWidth: 2)),
      );
    }
    return showIntro ? const IntroScreen() : const PairScreen();
  }
}

class IntroScreen extends StatelessWidget {
  const IntroScreen({super.key});

  Future<void> _finish(BuildContext context) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('seen_intro_v5', true);
    if (!context.mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const PairScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF141028), kBg, Color(0xFF081B1E)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 22),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Column(
                  children: [
                    const AuroraLogo(size: 84),
                    const SizedBox(height: 16),
                    const Text(
                      'Добро пожаловать',
                      style: TextStyle(
                        color: kText,
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'PC Control · твой компьютер в телефоне',
                      style: TextStyle(
                        color: kCyan,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Быстрый и лёгкий пульт управления Windows по Wi-Fi или мобильному интернету.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: kMuted, fontSize: 13, height: 1.4),
                    ),
                    const SizedBox(height: 22),
                    PcCard(
                      title: 'Возможности пульта',
                      accent: kCyan,
                      child: Column(
                        children: const [
                          _StepRow(
                            badge: '01',
                            color: kCyan,
                            title: 'Живой экран и клики',
                            sub: 'Режимы Пауза, Авто, LIVE, чёткий HD-зум и нажатия прямо по картинке монитора.',
                          ),
                          SizedBox(height: 12),
                          _StepRow(
                            badge: '02',
                            color: kPurple,
                            title: 'Мышь, клавиатура и софт',
                            sub: 'Плавный тачпад со скроллом, горячие клавиши, запуск программ и закрытие процессов.',
                          ),
                          SizedBox(height: 12),
                          _StepRow(
                            badge: '03',
                            color: kPink,
                            title: 'Голос, окна и питание',
                            sub: 'Озвучка любого текста из колонок ПК, всплывающие окна на экран, таймер и выключение.',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    PcCard(
                      title: 'Как подключиться за 10 секунд',
                      accent: kPink,
                      child: Column(
                        children: const [
                          _StepRow(
                            badge: '1',
                            color: kPink,
                            title: 'Открой код на компьютере',
                            sub: 'Нажми правой кнопкой по иконке PC Bot в трее → «Код подключения (телефон)».',
                          ),
                          SizedBox(height: 12),
                          _StepRow(
                            badge: '2',
                            color: kGreen,
                            title: 'Введи IP и 6 цифр кода',
                            sub: 'Для 4G включи Tailscale на ПК и телефоне (IP будет 100.x.x.x). Приложение запомнит ПК.',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: () => _finish(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: kPink,
                          foregroundColor: kBg,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'Перейти к подключению  →',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Создатель: adreson · Discord: adm.ryn',
                      style: TextStyle(color: kMuted, fontSize: 11),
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

class _StepRow extends StatelessWidget {
  final String badge;
  final Color color;
  final String title;
  final String sub;

  const _StepRow({
    required this.badge,
    required this.color,
    required this.title,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withAlpha(28),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: color.withAlpha(90)),
          ),
          child: Text(
            badge,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w900,
              fontFamily: 'monospace',
            ),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: kText,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                style: const TextStyle(color: kMuted, fontSize: 12, height: 1.35),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// ЭКРАН ПОДКЛЮЧЕНИЯ В СТИЛЕ ОКНА НА ПК (6 СВЕТЯЩИХСЯ ЯЧЕЕК КОДА)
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
  final codeFocus = FocusNode();

  String savedToken = '';
  bool loading = false;
  String err = '';

  @override
  void initState() {
    super.initState();
    codeFocus.addListener(_onFocus);
    _loadSaved();
  }

  void _onFocus() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    codeFocus.removeListener(_onFocus);
    codeFocus.dispose();
    hostC.dispose();
    portC.dispose();
    codeC.dispose();
    super.dispose();
  }

  Future<void> _loadSaved() async {
    final p = await SharedPreferences.getInstance();
    hostC.text = p.getString('host') ?? '';
    portC.text = p.getString('port') ?? '8766';
    savedToken = p.getString('token') ?? '';
    if (mounted) setState(() {});

    if (savedToken.isNotEmpty && hostC.text.isNotEmpty) {
      _quickLogin(silent: true);
    }
  }

  Future<void> _quickLogin({bool silent = false}) async {
    final host = hostC.text.trim();
    if (host.isEmpty || savedToken.isEmpty) return;

    setState(() {
      loading = true;
      if (!silent) err = '';
    });

    try {
      final port = int.tryParse(portC.text.trim()) ?? 8766;
      final api = Api(host, port, savedToken);
      final s = await api.status();
      final name = asStr(s, 'name', 'PC');
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => HomeScreen(api: api, pcName: name)),
      );
      return;
    } catch (e) {
      if (!silent && mounted) {
        final msg = e.toString().contains('unauthorized')
            ? 'Токен устарел — введи новый 6-значный код с ПК'
            : 'ПК не отвечает. Проверь PCBot.exe и Tailscale / Wi-Fi';
        setState(() => err = msg);
        TopToast.show(context, 'Не удалось войти', sub: msg, color: kPink, icon: Icons.error_rounded);
      }
    }

    if (mounted) setState(() => loading = false);
  }

  Future<void> _pairWithCode() async {
    final host = hostC.text.trim();
    final code = codeC.text.trim();

    if (host.isEmpty) {
      setState(() => err = 'Укажи IP-адрес компьютера');
      TopToast.show(context, 'Укажи IP-адрес ПК', color: kAmber, icon: Icons.info_rounded);
      return;
    }

    if (code.length < 6) {
      if (savedToken.isNotEmpty && code.isEmpty) {
        await _quickLogin(silent: false);
        return;
      }
      setState(() => err = 'Введи все 6 цифр кода с экрана ПК');
      TopToast.show(context, 'Введи 6 цифр кода', color: kAmber, icon: Icons.info_rounded);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      loading = true;
      err = '';
    });

    try {
      final port = int.tryParse(portC.text.trim()) ?? 8766;
      final api = Api(host, port, '');
      final res = await api.pair(code);
      api.token = (res['token'] ?? '').toString();
      final name = asStr(res, 'name', 'PC');

      final p = await SharedPreferences.getInstance();
      await p.setString('host', host);
      await p.setString('port', port.toString());
      await p.setString('token', api.token);
      savedToken = api.token;

      if (!mounted) return;
      setState(() => loading = false);
      HapticFeedback.mediumImpact();

      await showCoolPopup(
        context,
        title: 'ПК подключён!',
        sub: 'Компьютер «$name» привязан к телефону.\nВ следующий раз вход выполнится автоматически.',
        okText: 'Открыть пульт  →',
        cancelText: null,
        color: kCyan,
        icon: Icons.bolt_rounded,
      );

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => HomeScreen(api: api, pcName: name)),
      );
      return;
    } catch (e) {
      final msg = e.toString().replaceAll('Exception: ', '');
      if (mounted) {
        setState(() => err = msg);
        TopToast.show(context, 'Ошибка подключения', sub: msg, color: kPink, icon: Icons.error_rounded);
      }
    }

    if (mounted) setState(() => loading = false);
  }

  Future<void> _pasteCode() async {
    final data = await Clipboard.getData('text/plain');
    final raw = (data?.text ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (raw.isEmpty) {
      if (mounted) {
        TopToast.show(context, 'В буфере нет цифр', color: kAmber, icon: Icons.info_rounded);
      }
      return;
    }
    codeC.text = raw.length > 6 ? raw.substring(0, 6) : raw;
    setState(() {});
    if (mounted) {
      TopToast.show(context, 'Код вставлен', color: kCyan, icon: Icons.content_paste_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF141028), kBg, Color(0xFF071A1E)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: () => Navigator.pushReplacement(
                            context,
                            MaterialPageRoute(builder: (_) => const IntroScreen()),
                          ),
                          icon: const Icon(Icons.info_rounded, size: 16, color: kMuted),
                          label: const Text(
                            'Как это работает',
                            style: TextStyle(color: kMuted, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                    const AuroraLogo(size: 76),
                    const SizedBox(height: 14),
                    const Text(
                      'Код подключения',
                      style: TextStyle(
                        color: kText,
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Введи адрес и 6 цифр с экрана компьютера',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: kMuted, fontSize: 13),
                    ),
                    const SizedBox(height: 20),

                    if (savedToken.isNotEmpty && hostC.text.isNotEmpty) ...[
                      InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: loading ? null : () => _quickLogin(silent: false),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: kGreen.withAlpha(20),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: kGreen.withAlpha(110)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: kGreen.withAlpha(32),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(Icons.bolt_rounded, color: kGreen, size: 20),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Привязанный ПК сохранён',
                                      style: TextStyle(
                                        color: kText,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      'Нажми для входа к ${hostC.text}:${portC.text}',
                                      style: const TextStyle(
                                        color: kGreen,
                                        fontSize: 11,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.arrow_forward_rounded, color: kGreen, size: 18),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    PcCard(
                      title: 'Сеть компьютера',
                      accent: kPurple,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: hostC,
                                  style: const TextStyle(
                                    color: kText,
                                    fontFamily: 'monospace',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  decoration: appInputDeco('100.x.x.x или 192.168.x.x'),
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
                                    color: kCyan,
                                    fontFamily: 'monospace',
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                  decoration: appInputDeco('8766'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              _HintChip(
                                label: 'Tailscale 100.',
                                onTap: () {
                                  if (!hostC.text.startsWith('100.')) {
                                    hostC.text = '100.';
                                    setState(() {});
                                  }
                                },
                              ),
                              const SizedBox(width: 6),
                              _HintChip(
                                label: 'Wi-Fi 192.168.',
                                onTap: () {
                                  if (!hostC.text.startsWith('192.168.')) {
                                    hostC.text = '192.168.';
                                    setState(() {});
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    PcCard(
                      title: '6-значный код с экрана ПК',
                      accent: kCyan,
                      trailing: const Text(
                        '5 МИН',
                        style: TextStyle(
                          color: kCyan,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          fontFamily: 'monospace',
                        ),
                      ),
                      child: Column(
                        children: [
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              FocusScope.of(context).requestFocus(codeFocus);
                              SystemChannels.textInput.invokeMethod('TextInput.show');
                            },
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Opacity(
                                  opacity: 0.0,
                                  child: SizedBox(
                                    height: 58,
                                    child: TextField(
                                      controller: codeC,
                                      focusNode: codeFocus,
                                      keyboardType: TextInputType.number,
                                      maxLength: 6,
                                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                      onChanged: (_) {
                                        HapticFeedback.selectionClick();
                                        setState(() {});
                                      },
                                      decoration: const InputDecoration(
                                        counterText: '',
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                                IgnorePointer(
                                  child: Row(
                                    children: List.generate(7, (idx) {
                                      if (idx == 3) {
                                        return const Padding(
                                          padding: EdgeInsets.symmetric(horizontal: 4),
                                          child: Text(
                                            '•',
                                            style: TextStyle(
                                              color: kPink,
                                              fontSize: 20,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        );
                                      }
                                      final dIdx = idx > 3 ? idx - 1 : idx;
                                      final txt = codeC.text;
                                      final has = dIdx < txt.length;
                                      final active = codeFocus.hasFocus &&
                                          (dIdx == txt.length || (txt.length == 6 && dIdx == 5));
                                      final ch = has ? txt[dIdx] : '';

                                      return Expanded(
                                        child: Container(
                                          height: 56,
                                          margin: const EdgeInsets.symmetric(horizontal: 3),
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: has ? kCyan.withAlpha(20) : kBg,
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(
                                              color: active
                                                  ? kPink
                                                  : (has ? kCyan.withAlpha(155) : kLine),
                                              width: active ? 1.8 : 1.2,
                                            ),
                                          ),
                                          child: Text(
                                            ch,
                                            style: const TextStyle(
                                              color: kCyan,
                                              fontSize: 24,
                                              fontWeight: FontWeight.w900,
                                              fontFamily: 'monospace',
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 36,
                                  child: OutlinedButton.icon(
                                    onPressed: _pasteCode,
                                    icon: const Icon(Icons.content_paste_rounded, size: 15, color: kCyan),
                                    label: const Text(
                                      'Вставить',
                                      style: TextStyle(color: kCyan, fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: kCard,
                                      side: const BorderSide(color: kLine),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SizedBox(
                                  height: 36,
                                  child: OutlinedButton.icon(
                                    onPressed: () {
                                      codeC.clear();
                                      setState(() {});
                                    },
                                    icon: const Icon(Icons.backspace_outlined, size: 15, color: kMuted),
                                    label: const Text(
                                      'Стереть',
                                      style: TextStyle(color: kMuted, fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      backgroundColor: kCard,
                                      side: const BorderSide(color: kLine),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: ElevatedButton(
                              onPressed: loading ? null : _pairWithCode,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: codeC.text.length == 6 ? kCyan : kPink,
                                foregroundColor: kBg,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: loading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(color: kBg, strokeWidth: 2.4),
                                    )
                                  : Text(
                                      codeC.text.length == 6
                                          ? 'Привязать и войти  →'
                                          : 'Подключиться  →',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                            ),
                          ),
                          if (err.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: kPink.withAlpha(24),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: kPink.withAlpha(90)),
                              ),
                              child: Text(
                                err,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: kPink,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Создатель: adreson · Discord: adm.ryn',
                      style: TextStyle(color: kMuted, fontSize: 11),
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

class _HintChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _HintChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: kCard,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: kLine),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: kMuted,
            fontSize: 11,
            fontFamily: 'monospace',
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// ГЛАВНЫЙ ПУЛЬТ УПРАВЛЕНИЯ ПК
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
  final shotInfoV = ValueNotifier<String>('Пауза · экономный режим');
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

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        TopToast.show(
          context,
          'Пульт подключён',
          sub: widget.pcName,
          color: kGreen,
          icon: Icons.bolt_rounded,
        );
      }
    });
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
    if (i == 3 && apps.isEmpty) _fetchApps();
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
          width: m == ScreenMode.live ? 640 : 820,
          quality: m == ScreenMode.live ? 45 : 58,
        );
        await Future.delayed(
          Duration(milliseconds: m == ScreenMode.live ? 250 : 1400),
        );
      } else {
        await Future.delayed(const Duration(milliseconds: 350));
      }
    }
    loopRunning = false;
  }

  Future<void> _grabFrame({int width = 760, int quality = 54}) async {
    if (disposed || grabbing) return;
    grabbing = true;
    final sw = Stopwatch()..start();

    try {
      final s = await widget.api.screenshot(width: width, quality: quality);
      if (disposed) return;
      shotV.value = s;
      shotInfoV.value = '${(s.bytes.length / 1024).round()} КБ · ${sw.elapsedMilliseconds} мс';
    } catch (_) {
      if (!disposed) shotInfoV.value = 'Экран недоступен';
    } finally {
      grabbing = false;
    }
  }

  Future<Shot> _highShot() async {
    final s = await widget.api.screenshot(width: 1440, quality: 80);
    if (!disposed) {
      shotV.value = s;
      shotInfoV.value = 'HD · ${(s.bytes.length / 1024).round()} КБ';
    }
    return s;
  }

  Future<void> _openHd() async {
    TopToast.show(context, 'Загружаю HD-кадр…', color: kCyan, icon: Icons.hd_rounded);
    try {
      final s = await _highShot();
      if (!disposed && mounted) _openFullscreen(s);
    } catch (_) {
      if (mounted) {
        TopToast.show(context, 'Не удалось получить HD-кадр', color: kPink, icon: Icons.error_rounded);
      }
    }
  }

  List<String> _listOf(dynamic v) {
    if (v is List) return v.map((e) => e.toString()).toList();
    if (v is Map) return v.keys.map((e) => e.toString()).toList();
    return [];
  }

  Future<void> _fetchPrograms() async {
    try {
      final r = await widget.api.programs();
      if (disposed) return;
      setState(() {
        programs = _listOf(r['programs']);
        sites = _listOf(r['sites']);
        custom = _listOf(r['buttons']);
        if (programs.isEmpty && sites.isEmpty && custom.isEmpty) {
          programs = _listOf(r['items']);
        }
      });
    } catch (_) {}
  }

  Future<void> _fetchApps() async {
    if (appsLoading) return;
    setState(() => appsLoading = true);
    final list = await widget.api.apps();
    if (!disposed) {
      setState(() {
        apps = list.take(14).toList();
        appsLoading = false;
      });
    }
  }

  Future<void> _logout() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('token');
    TopToast.dismiss();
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
    String? label,
    String? confirmTitle,
    String? confirmSub,
    bool silent = false,
  }) async {
    if (confirmTitle != null) {
      final ok = await showCoolPopup(
        context,
        title: confirmTitle,
        sub: confirmSub ?? 'Подтвердите выполнение команды на компьютере.',
        okText: 'Выполнить',
      );
      if (ok != true || !mounted) return;
    }

    if (!silent) HapticFeedback.lightImpact();

    try {
      await widget.api.action(act, extra);
      if (!silent && mounted) {
        TopToast.show(
          context,
          label ?? 'Команда выполнена',
          color: kGreen,
          icon: Icons.check_circle_rounded,
        );
      }

      if (act == 'open' || act == 'minimize' || act == 'mouse_abs' || act == 'msg') {
        Future.delayed(const Duration(milliseconds: 350), () {
          if (!disposed && tab <= 1) _grabFrame();
        });
      }
    } catch (e) {
      if (!mounted) return;
      var msg = e.toString().replaceAll('Exception: ', '');
      if (msg.toLowerCase().contains('unknown action')) {
        msg = 'Обнови PCBot.exe на ПК';
      }
      TopToast.show(context, 'Ошибка', sub: msg, color: kPink, icon: Icons.error_rounded);
    }
  }

  void _moveMouse(double dx, double dy) {
    mdx += dx * 2.1;
    mdy += dy * 2.1;
    mouseTimer ??= Timer(const Duration(milliseconds: 75), () {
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
      backgroundColor: kBg,
      appBar: _buildAppBar(),
      body: SafeArea(
        child: tab == 0
            ? _buildDeckTab()
            : tab == 1
                ? _buildScreenTab()
                : tab == 2
                    ? _buildInputTab()
                    : _buildAppsTab(),
      ),
      bottomNavigationBar: _buildBottomDock(),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final isTailscale = widget.api.host.startsWith('100.');
    return AppBar(
      backgroundColor: kBg,
      surfaceTintColor: Colors.transparent,
      titleSpacing: 16,
      title: Row(
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: onlineV,
            builder: (_, ok, __) => Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: ok ? kGreen : kPink,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: (ok ? kGreen : kPink).withAlpha(130), blurRadius: 8),
                ],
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
                  style: const TextStyle(
                    color: kText,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                ValueListenableBuilder<int>(
                  valueListenable: pingV,
                  builder: (_, ms, __) => Text(
                    '${isTailscale ? "4G · TAILSCALE" : "WI-FI"} · ${ms > 0 ? "$ms мс" : "..."}',
                    style: const TextStyle(
                      color: kMuted,
                      fontSize: 10,
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Обновить экран и статус',
          icon: const Icon(Icons.refresh_rounded, color: kCyan, size: 22),
          onPressed: () {
            HapticFeedback.selectionClick();
            _fetchStatus();
            _grabFrame(width: 960, quality: 64);
            TopToast.show(context, 'Кадр обновлён', color: kCyan, icon: Icons.refresh_rounded);
          },
        ),
        IconButton(
          tooltip: 'Отключиться',
          icon: const Icon(Icons.power_settings_new_rounded, color: kPink, size: 21),
          onPressed: () async {
            final ok = await showCoolPopup(
              context,
              title: 'Отключиться от ПК?',
              sub: 'При следующем входе потребуется заново ввести 6-значный код с компьютера.',
              okText: 'Отключиться',
              icon: Icons.power_settings_new_rounded,
            );
            if (ok == true) _logout();
          },
        ),
      ],
    );
  }

  Widget _buildBottomDock() {
    final items = [
      (Icons.dashboard_rounded, 'Пульт'),
      (Icons.monitor_rounded, 'Экран'),
      (Icons.touch_app_rounded, 'Ввод'),
      (Icons.apps_rounded, 'Софт'),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: kSurface,
        border: Border(top: BorderSide(color: kLine)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: List.generate(items.length, (i) {
              final active = tab == i;
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => _setTab(i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      color: active ? kCyan.withAlpha(24) : Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: active ? kCyan.withAlpha(90) : Colors.transparent,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(items[i].$1, size: 20, color: active ? kCyan : kMuted),
                        const SizedBox(height: 2),
                        Text(
                          items[i].$2,
                          style: TextStyle(
                            color: active ? kText : kMuted,
                            fontSize: 11,
                            fontWeight: active ? FontWeight.w900 : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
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
  // ВКЛАДКА 1: ПУЛЬТ
  // --------------------------------------------------------------------------

  Widget _buildDeckTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
      children: [
        RepaintBoundary(child: _buildStatStrip()),
        const SizedBox(height: 12),
        RepaintBoundary(child: _buildScreenWindow(height: 195)),
        const SizedBox(height: 12),
        _buildDirectMessageCard(),
        const SizedBox(height: 12),
        _buildMediaCard(),
        const SizedBox(height: 12),
        _buildPowerGrid(),
      ],
    );
  }

  Widget _buildStatStrip() {
    return ValueListenableBuilder<Map<String, dynamic>?>(
      valueListenable: statV,
      builder: (_, s, __) {
        final cpu = asDouble(s, 'cpu');
        final ram = asDouble(s, 'ram');
        final disk = asDouble(s, 'disk');
        return Row(
          children: [
            _StatPill(label: 'CPU', val: cpu, color: cpu > 85 ? kPink : kCyan),
            const SizedBox(width: 8),
            _StatPill(label: 'RAM', val: ram, color: ram > 85 ? kPink : kPurple),
            const SizedBox(width: 8),
            _StatPill(label: 'DISK', val: disk, color: disk > 90 ? kPink : kGreen),
          ],
        );
      },
    );
  }

  Widget _buildScreenWindow({required double height}) {
    return PcCard(
      title: 'Монитор ПК',
      accent: kCyan,
      trailing: ValueListenableBuilder<String>(
        valueListenable: shotInfoV,
        builder: (_, info, __) => Text(
          info,
          style: const TextStyle(color: kMuted, fontSize: 10, fontFamily: 'monospace'),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: ValueListenableBuilder<ScreenMode>(
                  valueListenable: modeV,
                  builder: (_, m, __) => Row(
                    children: [
                      _ModePill(
                        text: 'Пауза',
                        active: m == ScreenMode.pause,
                        color: kMuted,
                        onTap: () {
                          modeV.value = ScreenMode.pause;
                          shotInfoV.value = 'Пауза · экономный режим';
                        },
                      ),
                      const SizedBox(width: 5),
                      _ModePill(
                        text: 'Авто',
                        active: m == ScreenMode.auto,
                        color: kCyan,
                        onTap: () => modeV.value = ScreenMode.auto,
                      ),
                      const SizedBox(width: 5),
                      _ModePill(
                        text: 'LIVE',
                        active: m == ScreenMode.live,
                        color: kPink,
                        onTap: () => modeV.value = ScreenMode.live,
                      ),
                    ],
                  ),
                ),
              ),
              _MiniBtn(
                label: 'HD',
                color: kCyan,
                onTap: _openHd,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            height: height,
            width: double.infinity,
            decoration: BoxDecoration(
              color: kBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kLine),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: ValueListenableBuilder<Shot?>(
                valueListenable: shotV,
                builder: (_, current, __) {
                  if (current == null) {
                    return const Center(
                      child: CircularProgressIndicator(color: kCyan, strokeWidth: 2),
                    );
                  }
                  return LayoutBuilder(
                    builder: (ctx, con) {
                      return GestureDetector(
                        onTapUp: (d) {
                          final rect = containRect(con.biggest, current.aspect);
                          if (!rect.contains(d.localPosition)) return;

                          if (tapV.value) {
                            final rx = ((d.localPosition.dx - rect.left) / rect.width).clamp(0.0, 1.0);
                            final ry = ((d.localPosition.dy - rect.top) / rect.height).clamp(0.0, 1.0);
                            _act(
                              'mouse_abs',
                              extra: {'rx': rx, 'ry': ry, 'click': true},
                              label: 'Клик по экрану',
                            );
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
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ValueListenableBuilder<bool>(
                  valueListenable: tapV,
                  builder: (_, clickOn, __) => InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      tapV.value = !clickOn;
                    },
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: clickOn ? kCyan.withAlpha(22) : kCard,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: clickOn ? kCyan.withAlpha(105) : kLine),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            clickOn ? Icons.ads_click_rounded : Icons.zoom_in_rounded,
                            size: 16,
                            color: clickOn ? kCyan : kMuted,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              clickOn ? 'Тап по экрану = Клик' : 'Тап по экрану = Зум HD',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: clickOn ? kCyan : kMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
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
              _MiniBtn(
                label: 'Обновить',
                color: kText,
                onTap: () => _grabFrame(width: 960, quality: 64),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDirectMessageCard() {
    final presets = [
      'Проверка связи, меня слышно?',
      'Подойди к телефону',
      'Пора отдыхать',
      'Го в игру!',
    ];

    return PcCard(
      title: 'Голос и всплывающее окно на ПК',
      accent: kPink,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: presets.map((p) {
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      sayC.text = p;
                      TopToast.show(
                        context,
                        'Фраза подставлена',
                        sub: 'Выбери «Сказать вслух» или «Окно на экран»',
                        color: kPurple,
                        icon: Icons.info_rounded,
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: kCard,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: kLine),
                      ),
                      child: Text(
                        p,
                        style: const TextStyle(
                          color: kMuted,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: sayC,
            style: const TextStyle(color: kText, fontSize: 14),
            decoration: appInputDeco('Напиши сообщение для компьютера…'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      final t = sayC.text.trim();
                      if (t.isEmpty) {
                        TopToast.show(context, 'Сначала напиши текст', color: kAmber, icon: Icons.info_rounded);
                        return;
                      }
                      _act('say', extra: {'text': t}, label: 'Озвучено на ПК');
                      sayC.clear();
                    },
                    icon: const Icon(Icons.record_voice_over_rounded, size: 17),
                    label: const Text(
                      'Сказать вслух',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kCyan,
                      foregroundColor: kBg,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      final t = sayC.text.trim();
                      if (t.isEmpty) {
                        TopToast.show(context, 'Сначала напиши текст', color: kAmber, icon: Icons.info_rounded);
                        return;
                      }
                      _act('msg', extra: {'text': t}, label: 'Окно выведено на экран ПК');
                      sayC.clear();
                    },
                    icon: const Icon(Icons.chat_bubble_rounded, size: 17),
                    label: const Text(
                      'Окно на экран',
                      style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPink,
                      foregroundColor: kBg,
                      elevation: 0,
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

  Widget _buildMediaCard() {
    return PcCard(
      title: 'Звук и медиаплеер',
      accent: kPurple,
      child: Row(
        children: [
          _MediaBtn(icon: Icons.skip_previous_rounded, onTap: () => _act('prev', label: 'Предыдущий трек')),
          _MediaBtn(icon: Icons.volume_down_rounded, onTap: () => _act('volume_down', label: 'Громкость −')),
          _MediaBtn(
            icon: Icons.play_arrow_rounded,
            accent: true,
            onTap: () => _act('playpause', label: 'Пауза / Плей'),
          ),
          _MediaBtn(icon: Icons.volume_up_rounded, onTap: () => _act('volume_up', label: 'Громкость +')),
          _MediaBtn(
            icon: Icons.volume_off_rounded,
            color: kAmber,
            onTap: () => _act('mute', label: 'Звук переключён'),
          ),
          _MediaBtn(icon: Icons.skip_next_rounded, onTap: () => _act('next', label: 'Следующий трек')),
        ],
      ),
    );
  }

  Widget _buildPowerGrid() {
    return PcCard(
      title: 'Система и питание',
      accent: kAmber,
      child: GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.08,
        children: [
          _PowerTile(
            icon: Icons.lock_rounded,
            label: 'Блок',
            color: kPurple,
            onTap: () => _act('lock', label: 'ПК заблокирован'),
          ),
          _PowerTile(
            icon: Icons.visibility_off_rounded,
            label: 'Экран выкл',
            color: kCyan,
            onTap: () => _act('screen_off', label: 'Монитор погашен'),
          ),
          _PowerTile(
            icon: Icons.layers_clear_rounded,
            label: 'Свернуть',
            color: kGreen,
            onTap: () => _act('minimize', label: 'Окна свёрнуты'),
          ),
          _PowerTile(
            icon: Icons.bedtime_rounded,
            label: 'Сон',
            color: kAmber,
            onTap: () => _act(
              'sleep',
              label: 'ПК переведён в сон',
              confirmTitle: 'Усыпить компьютер?',
              confirmSub: 'Разбудить спящий ПК с телефона не получится.',
            ),
          ),
          _PowerTile(
            icon: Icons.restart_alt_rounded,
            label: 'Рестарт',
            color: kPink,
            danger: true,
            onTap: () => _act(
              'restart',
              label: 'Перезагрузка запущена',
              confirmTitle: 'Перезагрузить ПК?',
              confirmSub: 'Все несохранённые данные в открытых программах пропадут.',
            ),
          ),
          _PowerTile(
            icon: Icons.power_settings_new_rounded,
            label: 'Выключить',
            color: kPink,
            danger: true,
            onTap: () => _act(
              'shutdown',
              label: 'Выключение через 5 сек',
              confirmTitle: 'Выключить компьютер?',
              confirmSub: 'ПК полностью выключится через 5 секунд.',
            ),
          ),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------------
  // ВКЛАДКА 2: БОЛЬШОЙ ЭКРАН И ТАЙМЕР
  // --------------------------------------------------------------------------

  Widget _buildScreenTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
      children: [
        RepaintBoundary(child: _buildScreenWindow(height: 335)),
        const SizedBox(height: 12),
        PcCard(
          title: 'Таймер автовыключения',
          accent: kAmber,
          child: Column(
            children: [
              Row(
                children: [
                  _TimerBtn(
                    label: '15 мин',
                    onTap: () => _act('timer', extra: {'minutes': 15}, label: 'Таймер: 15 минут'),
                  ),
                  const SizedBox(width: 6),
                  _TimerBtn(
                    label: '30 мин',
                    onTap: () => _act('timer', extra: {'minutes': 30}, label: 'Таймер: 30 минут'),
                  ),
                  const SizedBox(width: 6),
                  _TimerBtn(
                    label: '1 час',
                    onTap: () => _act('timer', extra: {'minutes': 60}, label: 'Таймер: 1 час'),
                  ),
                  const SizedBox(width: 6),
                  _TimerBtn(
                    label: '2 часа',
                    onTap: () => _act('timer', extra: {'minutes': 120}, label: 'Таймер: 2 часа'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: OutlinedButton.icon(
                  onPressed: () => _act('timer', extra: {'minutes': 0}, label: 'Таймер выключения отменён'),
                  icon: const Icon(Icons.close_rounded, size: 16, color: kPink),
                  label: const Text(
                    'Отменить таймер выключения',
                    style: TextStyle(color: kPink, fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: kCard,
                    side: BorderSide(color: kPink.withAlpha(90)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _openFullscreen(Shot initial) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullscreenScreen(
          initial: initial,
          onRefresh: _highShot,
          onDoubleTapAbs: (rx, ry) => _act(
            'mouse_abs',
            extra: {'rx': rx, 'ry': ry, 'click': true},
            label: 'Клик по HD-экрану',
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------------------------------
  // ВКЛАДКА 3: ТАЧПАД И КЛАВИАТУРА
  // --------------------------------------------------------------------------

  Widget _buildInputTab() {
    final keys = [
      'Space',
      'Enter',
      'Esc',
      'Tab',
      'Backspace',
      'Alt+Tab',
      'Alt+F4',
      'F11',
      'Win+D',
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
      children: [
        PcCard(
          title: 'Сенсорный тачпад',
          accent: kCyan,
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onPanUpdate: (d) => _moveMouse(d.delta.dx, d.delta.dy),
                      onTap: () => _act('mouse_click', silent: true),
                      onDoubleTap: () => _act('mouse_dclick', silent: true),
                      onLongPress: () {
                        HapticFeedback.mediumImpact();
                        _act('mouse_rclick', label: 'Правый клик');
                      },
                      child: Container(
                        height: 225,
                        decoration: BoxDecoration(
                          color: kBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: kLine),
                        ),
                        child: const Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.touch_app_rounded, size: 34, color: kCyan),
                            SizedBox(height: 8),
                            Text(
                              'ТАЧПАД',
                              style: TextStyle(
                                color: kText,
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.4,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Тап = ЛКМ · Двойной = 2× клик\nУдержание = ПКМ',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: kMuted, fontSize: 11, height: 1.35),
                            ),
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
                      width: 44,
                      height: 225,
                      decoration: BoxDecoration(
                        color: kCard,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: kLine),
                      ),
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Icon(Icons.keyboard_arrow_up_rounded, color: kCyan, size: 20),
                          RotatedBox(
                            quarterTurns: 3,
                            child: Text(
                              'СКРОЛЛ',
                              style: TextStyle(
                                color: kMuted,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.2,
                              ),
                            ),
                          ),
                          Icon(Icons.keyboard_arrow_down_rounded, color: kCyan, size: 20),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  _PadBtn(label: 'ЛКМ', onTap: () => _act('mouse_click', silent: true)),
                  const SizedBox(width: 8),
                  _PadBtn(label: '2× Клик', onTap: () => _act('mouse_dclick', silent: true)),
                  const SizedBox(width: 8),
                  _PadBtn(label: 'ПКМ', onTap: () => _act('mouse_rclick', silent: true)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PcCard(
          title: 'Горячие клавиши',
          accent: kPurple,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: keys.map((k) {
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _act('key', extra: {'key': k}, label: 'Клавиша: $k'),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                  decoration: BoxDecoration(
                    color: kCard,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: kLine),
                  ),
                  child: Text(
                    k,
                    style: const TextStyle(
                      color: kText,
                      fontFamily: 'monospace',
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        PcCard(
          title: 'Печать текста на ПК',
          accent: kPink,
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: typeC,
                  style: const TextStyle(color: kText, fontSize: 14),
                  decoration: appInputDeco('Текст вставится туда, где курсор…'),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 46,
                width: 50,
                child: ElevatedButton(
                  onPressed: () {
                    final t = typeC.text;
                    if (t.isEmpty) return;
                    _act('type_text', extra: {'text': t}, label: 'Текст напечатан');
                    typeC.clear();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kCyan,
                    foregroundColor: kBg,
                    elevation: 0,
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                  ),
                  child: const Icon(Icons.send_rounded, size: 19),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------------------------------
  // ВКЛАДКА 4: СОФТ, ПРОЦЕССЫ И ИНФО
  // --------------------------------------------------------------------------

  Widget _buildAppsTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
      children: [
        if (custom.isNotEmpty) ...[
          PcCard(
            title: 'Мои сценарии и кнопки',
            accent: kAmber,
            child: _LaunchChips(
              items: custom,
              icon: Icons.star_rounded,
              color: kAmber,
              onTap: (t) => _act('open', extra: {'target': t}, label: 'Запущено: $t'),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (programs.isNotEmpty) ...[
          PcCard(
            title: 'Программы',
            accent: kCyan,
            child: _LaunchChips(
              items: programs,
              icon: Icons.rocket_launch_rounded,
              color: kCyan,
              onTap: (t) => _act('open', extra: {'target': t}, label: 'Открыто: $t'),
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (sites.isNotEmpty) ...[
          PcCard(
            title: 'Сайты',
            accent: kPurple,
            child: _LaunchChips(
              items: sites,
              icon: Icons.public_rounded,
              color: kPurple,
              onTap: (t) => _act('open', extra: {'target': t}, label: 'Открыт сайт: $t'),
            ),
          ),
          const SizedBox(height: 12),
        ],
        PcCard(
          title: 'Запущенные процессы',
          accent: kPink,
          trailing: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: _fetchApps,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(
                'Обновить',
                style: TextStyle(color: kCyan, fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
          ),
          child: appsLoading
              ? const Padding(
                  padding: EdgeInsets.all(18),
                  child: Center(child: CircularProgressIndicator(color: kCyan, strokeWidth: 2)),
                )
              : apps.isEmpty
                  ? const Text(
                      'Нажми «Обновить», чтобы загрузить список активных программ.',
                      style: TextStyle(color: kMuted, fontSize: 12),
                    )
                  : Column(
                      children: List.generate(apps.length, (i) {
                        final a = apps[i];
                        final name = asStr(a, 'name');
                        final mb = a['mb'] ?? 0;
                        return Column(
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: kCard,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: const Icon(Icons.memory_rounded, size: 16, color: kCyan),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    name,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: kText,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$mb МБ',
                                  style: const TextStyle(
                                    color: kMuted,
                                    fontSize: 11,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close_rounded, color: kPink, size: 19),
                                  onPressed: () async {
                                    await _act(
                                      'kill',
                                      extra: {'target': name},
                                      label: 'Закрыто: $name',
                                      confirmTitle: 'Завершить $name?',
                                      confirmSub: 'Программа будет принудительно закрыта.',
                                    );
                                    _fetchApps();
                                  },
                                ),
                              ],
                            ),
                            if (i < apps.length - 1) const Divider(height: 10, color: kLine),
                          ],
                        );
                      }),
                    ),
        ),
        const SizedBox(height: 12),
        ValueListenableBuilder<Map<String, dynamic>?>(
          valueListenable: statV,
          builder: (_, s, __) => PcCard(
            title: 'О системе',
            accent: kGreen,
            child: Column(
              children: [
                _InfoLine(k: 'Имя ПК', v: widget.pcName),
                const SizedBox(height: 8),
                _InfoLine(k: 'Адрес', v: '${widget.api.host}:${widget.api.port}'),
                const SizedBox(height: 8),
                _InfoLine(k: 'Время работы', v: asStr(s, 'uptime')),
                const SizedBox(height: 8),
                _InfoLine(k: 'Свободно на диске', v: '${asStr(s, "free_gb")} ГБ'),
                if (s?['battery'] != null) ...[
                  const SizedBox(height: 8),
                  _InfoLine(k: 'Заряд батареи', v: '${s!["battery"]}%'),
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
// ПОЛНОЭКРАННЫЙ HD-ПРОСМОТР С ЗУМОМ И ДВОЙНЫМ ТАПОМ ДЛЯ КЛИКА
// ============================================================================

class FullscreenScreen extends StatefulWidget {
  final Shot initial;
  final Future<Shot> Function() onRefresh;
  final Future<void> Function(double rx, double ry) onDoubleTapAbs;

  const FullscreenScreen({
    super.key,
    required this.initial,
    required this.onRefresh,
    required this.onDoubleTapAbs,
  });

  @override
  State<FullscreenScreen> createState() => _FullscreenScreenState();
}

class _FullscreenScreenState extends State<FullscreenScreen> {
  late Shot current = widget.initial;
  bool busy = false;

  Future<void> _reload() async {
    if (busy || !mounted) return;
    setState(() => busy = true);
    try {
      final s = await widget.onRefresh();
      if (mounted) setState(() => current = s);
    } catch (_) {}
    if (mounted) setState(() => busy = false);
  }

  Future<void> _click(Offset p, Size box) async {
    final r = containRect(box, current.aspect);
    if (!r.contains(p)) return;
    await widget.onDoubleTapAbs(
      (p.dx - r.left) / r.width,
      (p.dy - r.top) / r.height,
    );
    await Future.delayed(const Duration(milliseconds: 350));
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: kBg,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'HD экран · 2× тап = клик',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh_rounded, color: busy ? kMuted : kCyan),
            onPressed: _reload,
          ),
        ],
      ),
      body: SizedBox.expand(
        child: InteractiveViewer(
          maxScale: 5.0,
          child: LayoutBuilder(
            builder: (_, con) => GestureDetector(
              onDoubleTap: () {},
              onDoubleTapDown: (d) => _click(d.localPosition, con.biggest),
              child: Image.memory(
                current.bytes,
                width: con.maxWidth,
                height: con.maxHeight,
                fit: BoxFit.contain,
                gaplessPlayback: true,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

BoxDecoration _box(Color color, Color line, double radius) => BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: line),
    );

TextStyle _bold(Color color, double size) =>
    TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w800);

class PcCard extends StatelessWidget {
  final String title;
  final Color accent;
  final Widget? trailing;
  final Widget child;

  const PcCard({
    super.key,
    required this.title,
    this.accent = kCyan,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _box(kSurface, kLine, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: _bold(kText, 13))),
              if (trailing != null) trailing!,
            ],
          ),
          const SizedBox(height: 10),
          Container(height: 1, color: kLine),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final double val;
  final Color color;
  const _StatPill({required this.label, required this.val, required this.color});

  @override
  Widget build(BuildContext context) {
    final v = val.clamp(0.0, 100.0).toDouble();
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        decoration: _box(kSurface, kLine, 16),
        child: Column(
          children: [
            Row(
              children: [
                Text(label, style: _bold(kMuted, 10)),
                const Spacer(),
                Text('${v.round()}%', style: _bold(kText, 13)),
              ],
            ),
            const SizedBox(height: 7),
            LinearProgressIndicator(
              value: v / 100,
              minHeight: 4,
              color: color,
              backgroundColor: kCard,
            ),
          ],
        ),
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  final String text;
  final bool active;
  final Color color;
  final VoidCallback onTap;
  const _ModePill({
    required this.text,
    required this.active,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: _box(active ? color.withAlpha(32) : kCard, active ? color : kLine, 10),
        child: Text(text, style: _bold(active ? color : kMuted, 11)),
      ),
    );
  }
}

class _MiniBtn extends StatelessWidget {
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _MiniBtn({required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
        decoration: _box(kCard, kLine, 11),
        child: Text(label, style: _bold(color, 11)),
      ),
    );
  }
}

class _MediaBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool accent;
  final Color color;
  const _MediaBtn({
    required this.icon,
    required this.onTap,
    this.accent = false,
    this.color = kText,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 44,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: _box(accent ? kPink : kCard, accent ? kPink : kLine, 13),
          child: Icon(icon, size: 21, color: accent ? kBg : color),
        ),
      ),
    );
  }
}

class _PowerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool danger;
  const _PowerTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: _box(
          danger ? const Color(0xFF201018) : kCard,
          danger ? kPink.withAlpha(90) : kLine,
          16,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 24, color: color),
            const SizedBox(height: 7),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _bold(danger ? kPink : kText, 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _PadBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _PadBtn({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 42,
          alignment: Alignment.center,
          decoration: _box(kCard, kLine, 12),
          child: Text(label, style: _bold(kText, 12)),
        ),
      ),
    );
  }
}

class _TimerBtn extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _TimerBtn({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => _PadBtn(label: label, onTap: onTap);
}

class _LaunchChips extends StatelessWidget {
  final List<String> items;
  final IconData icon;
  final Color color;
  final void Function(String) onTap;
  const _LaunchChips({
    required this.items,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final e in items)
          InkWell(
            onTap: () => onTap(e),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: _box(kCard, kLine, 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 15, color: color),
                  const SizedBox(width: 7),
                  Text(e, style: _bold(kText, 12)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _InfoLine extends StatelessWidget {
  final String k;
  final String v;
  const _InfoLine({required this.k, required this.v});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(k, style: const TextStyle(color: kMuted, fontSize: 12)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            v,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: _bold(kText, 12),
          ),
        ),
      ],
    );
  }
}

InputDecoration appInputDeco(String hint) {
  OutlineInputBorder line(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: c),
      );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: kMuted.withAlpha(115), fontSize: 13),
    filled: true,
    fillColor: kBg,
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
    enabledBorder: line(kLine),
    focusedBorder: line(kCyan),
  );
}

Rect containRect(Size box, double aspect) {
  if (box.width <= 0 || box.height <= 0 || aspect <= 0) return Rect.zero;
  final wide = box.width / box.height > aspect;
  final w = wide ? box.height * aspect : box.width;
  final h = wide ? box.height : box.width / aspect;
  return Rect.fromLTWH((box.width - w) / 2, (box.height - h) / 2, w, h);
}
// КОНЕЦ ФАЙЛА
