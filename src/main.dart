import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'hd.dart';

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
const kDanger = Color(0xFF201018);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  PaintingBinding.instance.imageCache.maximumSize = 4;
  runApp(const PcControlApp());
}

// ---------- общие функции ----------
double asDouble(Map<String, dynamic>? m, String k) {
  final v = m?[k];
  return v is num ? v.toDouble() : 0.0;
}

String asStr(Map<String, dynamic>? m, String k, [String fallback = '—']) {
  final s = (m?[k] ?? '').toString();
  return s.isEmpty ? fallback : s;
}

String _errorText(Object e) {
  if (e is TimeoutException) return 'ПК не отвечает';
  final s = e.toString().replaceAll('Exception: ', '');
  if (s.contains('Socket') || s.contains('Client')) return 'Нет связи с ПК';
  if (s.contains('unknown action')) return 'Обнови PCBot.exe на ПК';
  return s;
}

TextStyle _bold(Color color, double size) =>
    TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w800);

TextStyle _soft(double size) =>
    TextStyle(color: kMuted, fontSize: size, height: 1.4);

BoxDecoration _box(Color color, Color line, double radius) => BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: line),
    );

Widget _row(List<Widget> items) => Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: items[i]),
        ],
      ],
    );

InputDecoration appInputDeco(String hint) {
  OutlineInputBorder line(Color c) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: c),
      );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: kMuted.withAlpha(130), fontSize: 13),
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

// ---------- связь с ПК ----------
class Shot {
  final Uint8List bytes;
  final double aspect;
  Shot(this.bytes, this.aspect);
}

class Api {
  static final http.Client _client = http.Client();
  final String host;
  final int port;
  String token;

  Api(this.host, this.port, this.token);

  String get baseUrl => 'http://$host:$port';
  Map<String, String> get headers => {'X-Token': token};

  Future<http.Response> _get(String path, int seconds) => _client
      .get(Uri.parse('$baseUrl$path'), headers: headers)
      .timeout(Duration(seconds: seconds));

  Map<String, dynamic> _json(http.Response r) {
    var data = <String, dynamic>{};
    try {
      data = Map<String, dynamic>.from(jsonDecode(utf8.decode(r.bodyBytes)) as Map);
    } catch (_) {}
    if (r.statusCode == 401) throw Exception('unauthorized');
    if (r.statusCode != 200) {
      throw Exception(asStr(data, 'error', 'Ошибка ${r.statusCode}'));
    }
    return data;
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
    final r = await _client
        .post(
          Uri.parse('$baseUrl$path'),
          headers: {'X-Token': token, 'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 7));
    return _json(r);
  }

  Future<Map<String, dynamic>> pair(String code) =>
      _post('/api/pair', {'code': code, 'device': 'Android'});

  Future<Map<String, dynamic>> status() async => _json(await _get('/api/status', 5));

  Future<Map<String, dynamic>> programs() async =>
      _json(await _get('/api/programs', 5));

  Future<List<Map<String, dynamic>>> apps() async {
    final list = _json(await _get('/api/apps', 8))['apps'];
    if (list is! List) return [];
    return [for (final e in list) Map<String, dynamic>.from(e as Map)];
  }

  Future<Shot> screenshot() async {
    final r = await _get('/api/screenshot?w=760&q=55&cursor=1', 10);
    if (r.statusCode != 200) throw Exception('Экран недоступен');
    final w = double.tryParse(r.headers['x-w'] ?? '') ?? 16.0;
    final h = double.tryParse(r.headers['x-h'] ?? '') ?? 9.0;
    return Shot(r.bodyBytes, h > 0 ? w / h : 16 / 9);
  }

  Future<void> action(String act, [Map<String, dynamic> extra = const {}]) async {
    await _post('/api/action', {'action': act, ...extra});
  }
}

// ---------- всплывающие сообщения ----------
class TopToast {
  static OverlayEntry? _entry;
  static Timer? _timer;

  static void dismiss() {
    _timer?.cancel();
    _entry?.remove();
    _entry = null;
  }

  static void show(
    BuildContext context,
    String title, {
    String? sub,
    Color color = kCyan,
    IconData icon = Icons.check_circle_rounded,
  }) {
    dismiss();
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    final entry = OverlayEntry(
      builder: (ctx) => Positioned(
        top: MediaQuery.of(ctx).padding.top + 10,
        left: 16,
        right: 16,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: 1),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (_, t, child) => Transform.translate(
            offset: Offset(0, -60 * (1 - t)),
            child: child,
          ),
          child: Material(
            color: Colors.transparent,
            child: GestureDetector(
              onTap: dismiss,
              child: Container(
                padding: const EdgeInsets.all(13),
                decoration: _box(kCardHi, color.withAlpha(150), 18),
                child: Row(
                  children: [
                    Icon(icon, color: color, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: _bold(kText, 13)),
                          if (sub != null) Text(sub, style: _soft(11)),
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
    );
    _entry = entry;
    overlay.insert(entry);
    _timer = Timer(const Duration(milliseconds: 2200), dismiss);
  }
}

Future<bool> askPopup(
  BuildContext context,
  String title,
  String sub, {
  String ok = 'Подтвердить',
  bool cancel = true,
  Color color = kPink,
  IconData icon = Icons.warning_amber_rounded,
}) async {
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: cancel,
    builder: (ctx) => Dialog(
      backgroundColor: kSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: color.withAlpha(120)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 42),
            const SizedBox(height: 14),
            Text(title, textAlign: TextAlign.center, style: _bold(kText, 19)),
            const SizedBox(height: 6),
            Text(sub, textAlign: TextAlign.center, style: _soft(13)),
            const SizedBox(height: 20),
            _row([
              if (cancel)
                PressBtn(text: 'Отмена', onTap: () => Navigator.pop(ctx, false)),
              PressBtn(
                text: ok,
                color: kBg,
                fill: color,
                onTap: () => Navigator.pop(ctx, true),
              ),
            ]),
          ],
        ),
      ),
    ),
  );
  return result ?? false;
}

// ---------- кнопка и карточка ----------
class PressBtn extends StatelessWidget {
  final String text;
  final IconData? icon;
  final Color color;
  final Color fill;
  final Color line;
  final double height;
  final bool vertical;
  final VoidCallback? onTap;

  const PressBtn({
    super.key,
    this.text = '',
    this.icon,
    this.color = kText,
    this.fill = kCard,
    this.line = kLine,
    this.height = 46,
    this.vertical = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: fill,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: line),
      ),
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: height,
          child: Center(
            child: Flex(
              direction: vertical ? Axis.vertical : Axis.horizontal,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) Icon(icon, color: color, size: vertical ? 25 : 19),
                if (icon != null && text.isNotEmpty) const SizedBox(width: 7, height: 7),
                if (text.isNotEmpty)
                  Flexible(
                    child: Text(
                      text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _bold(vertical && fill == kCard ? kText : color, 12),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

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
    final extra = trailing;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _box(kSurface, kLine, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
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
              if (extra != null) extra,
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

// ---------- запуск и приветствие ----------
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
  bool? seen;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    if (mounted) setState(() => seen = p.getBool('seen_intro_v5') ?? false);
  }

  Future<void> _start() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('seen_intro_v5', true);
    if (mounted) setState(() => seen = true);
  }

  Widget _point(IconData icon, Color color, String title, String sub) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: _box(color.withAlpha(28), color.withAlpha(90), 13),
              child: Icon(icon, color: color, size: 21),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: _bold(kText, 14)),
                  Text(sub, style: _soft(12)),
                ],
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (seen == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: kCyan)),
      );
    }
    if (seen == true) return const PairScreen();
    return AuroraPage(
      children: [
        const AppLogo(),
        const SizedBox(height: 18),
        Text('Добро пожаловать', textAlign: TextAlign.center, style: _bold(kText, 29)),
        const SizedBox(height: 6),
        Text('Твой компьютер в телефоне',
            textAlign: TextAlign.center, style: _bold(kCyan, 13)),
        const SizedBox(height: 24),
        PcCard(
          title: 'Что умеет',
          child: Column(
            children: [
              _point(Icons.hd_rounded, kPink, 'HD-экран', 'Трансляция и клики на весь экран'),
              _point(Icons.touch_app_rounded, kCyan, 'Мышь и клавиатура',
                  'Тачпад, клавиши и печать текста'),
              _point(Icons.bolt_rounded, kAmber, 'Сценарии и питание',
                  'Звук, программы, таймер и выключение'),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PcCard(
          title: 'Как подключиться',
          accent: kPink,
          child: Text(
            'На ПК нажми правой кнопкой на значок PC Bot у часов и выбери '
            '«Код подключения». Для мобильного интернета включи Tailscale '
            'на ПК и телефоне.',
            style: _soft(13),
          ),
        ),
        const SizedBox(height: 22),
        PressBtn(text: 'Начать', color: kBg, fill: kPink, height: 54, onTap: _start),
      ],
    );
  }
}

class AuroraPage extends StatelessWidget {
  final List<Widget> children;
  const AuroraPage({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1B1440), kBg, Color(0xFF08242A)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AppLogo extends StatelessWidget {
  const AppLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 80,
        height: 80,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(25),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF7C5CFF), Color(0xFF191530), Color(0xFF22D3EE)],
          ),
        ),
        child: const Icon(Icons.desktop_windows_rounded, color: Colors.white, size: 40),
      ),
    );
  }
}

// ---------- подключение ----------
class PairScreen extends StatefulWidget {
  const PairScreen({super.key});

  @override
  State<PairScreen> createState() => _PairScreenState();
}

class _PairScreenState extends State<PairScreen> {
  final hostC = TextEditingController();
  final portC = TextEditingController(text: '8766');
  final codeC = TextEditingController();
  String token = '';
  String error = '';
  bool loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    hostC.dispose();
    portC.dispose();
    codeC.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      hostC.text = p.getString('host') ?? '';
      portC.text = p.getString('port') ?? '8766';
      token = p.getString('token') ?? '';
    });
    if (token.isNotEmpty && hostC.text.isNotEmpty) await _connect(saved: true);
  }

  void _open(Api api, String name) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(builder: (_) => HomeScreen(api: api, pcName: name)),
    );
  }

  Future<void> _connect({bool saved = false}) async {
    if (loading) return;
    final host = hostC.text.trim().replaceAll(',', '.');
    final code = codeC.text;
    if (host.isEmpty || (!saved && code.length != 6)) {
      setState(() => error = 'Введи адрес ПК и 6 цифр кода');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      loading = true;
      error = '';
    });
    try {
      final port = int.tryParse(portC.text.trim()) ?? 8766;
      final api = Api(host, port, saved ? token : '');
      final info = saved ? await api.status() : await api.pair(code);
      final name = asStr(info, 'name', 'PC');
      if (!saved) {
        api.token = asStr(info, 'token', '');
        final p = await SharedPreferences.getInstance();
        await p.setString('host', host);
        await p.setString('port', '$port');
        await p.setString('token', api.token);
        if (!mounted) return;
        await askPopup(context, 'ПК подключён', '$name запомнен. Код больше не нужен.',
            ok: 'Открыть пульт', cancel: false, color: kGreen, icon: Icons.bolt_rounded);
      }
      if (mounted) _open(api, name);
      return;
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        if (e.toString().contains('unauthorized')) {
          token = '';
          error = 'Нужен новый код с экрана ПК';
        } else {
          error = _errorText(e);
        }
      });
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final digits = (data?.text ?? '').replaceAll(RegExp('[^0-9]'), '');
    if (!mounted) return;
    setState(() => codeC.text = digits.length > 6 ? digits.substring(0, 6) : digits);
  }

  Widget _cell(int i) {
    final code = codeC.text;
    final filled = i < code.length;
    final next = i == code.length;
    return Expanded(
      child: Container(
        height: 56,
        margin: EdgeInsets.only(left: i == 0 ? 0 : (i == 3 ? 16 : 6)),
        alignment: Alignment.center,
        decoration: _box(
          filled ? kCyan.withAlpha(24) : kBg,
          filled ? kCyan : (next ? kPink : kLine),
          14,
        ),
        child: Text(filled ? code[i] : '', style: _bold(kCyan, 25)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AuroraPage(
      children: [
        const AppLogo(),
        const SizedBox(height: 16),
        Text('Подключение к ПК', textAlign: TextAlign.center, style: _bold(kText, 26)),
        const SizedBox(height: 4),
        Text('Адрес и код показаны на экране компьютера',
            textAlign: TextAlign.center, style: _soft(13)),
        const SizedBox(height: 20),
        if (token.isNotEmpty) ...[
          PressBtn(
            text: 'Войти в сохранённый ПК',
            icon: Icons.bolt_rounded,
            color: kGreen,
            line: kGreen.withAlpha(120),
            height: 52,
            onTap: loading ? null : () => _connect(saved: true),
          ),
          const SizedBox(height: 12),
        ],
        PcCard(
          title: 'Адрес компьютера',
          accent: kPurple,
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: hostC,
                  keyboardType: TextInputType.url,
                  style: _bold(kText, 14),
                  decoration: appInputDeco('100.x.x.x или 192.168.x.x'),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 78,
                child: TextField(
                  controller: portC,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: _bold(kCyan, 14),
                  decoration: appInputDeco('8766'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PcCard(
          title: 'Код с экрана ПК',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Stack(
                children: [
                  Row(children: [for (var i = 0; i < 6; i++) _cell(i)]),
                  Positioned.fill(
                    child: Opacity(
                      opacity: 0,
                      child: TextField(
                        controller: codeC,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _row([
                PressBtn(
                  text: 'Вставить',
                  icon: Icons.content_paste_rounded,
                  color: kCyan,
                  height: 40,
                  onTap: _paste,
                ),
                PressBtn(
                  text: 'Стереть',
                  icon: Icons.close_rounded,
                  color: kMuted,
                  height: 40,
                  onTap: () => setState(() => codeC.clear()),
                ),
              ]),
              const SizedBox(height: 14),
              PressBtn(
                text: loading ? 'Подключаюсь…' : 'Подключиться',
                color: kBg,
                fill: codeC.text.length == 6 ? kCyan : kPink,
                height: 54,
                onTap: loading ? null : () => _connect(),
              ),
              if (error.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(error, textAlign: TextAlign.center, style: _bold(kPink, 13)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text('adreson · adm.ryn', textAlign: TextAlign.center, style: _soft(11)),
      ],
    );
  }
}

// ---------- главный экран ----------
class HomeScreen extends StatefulWidget {
  final Api api;
  final String pcName;
  const HomeScreen({super.key, required this.api, required this.pcName});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final statV = ValueNotifier<Map<String, dynamic>?>(null);
  final pingV = ValueNotifier<int>(0); // -1: нет связи
  final shotV = ValueNotifier<Shot?>(null);
  final sayC = TextEditingController();
  final typeC = TextEditingController();

  int tab = 0;
  int tick = 0;
  bool autoShot = false;
  bool active = true;
  bool grabbing = false;
  bool checking = false;
  bool leaving = false;
  bool appsLoading = false;
  Map<String, dynamic> launch = {};
  List<Map<String, dynamic>> apps = [];
  Timer? timer;
  Timer? mouseTimer;
  Offset mouse = Offset.zero;
  double scroll = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _status();
    _programs();
    _grab();
    timer = Timer.periodic(const Duration(milliseconds: 1500), (_) {
      if (!active) return;
      tick++;
      if (tick.isEven) _status();
      if (autoShot && tab == 0) _grab();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    active = state == AppLifecycleState.resumed;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    timer?.cancel();
    mouseTimer?.cancel();
    statV.dispose();
    pingV.dispose();
    shotV.dispose();
    sayC.dispose();
    typeC.dispose();
    super.dispose();
  }

  Future<void> _status() async {
    if (checking) return;
    checking = true;
    final sw = Stopwatch()..start();
    try {
      final s = await widget.api.status();
      if (!mounted) return;
      statV.value = s;
      pingV.value = sw.elapsedMilliseconds;
    } catch (e) {
      if (!mounted) return;
      pingV.value = -1;
      if (e.toString().contains('unauthorized')) await _logout();
    } finally {
      checking = false;
    }
  }

  Future<void> _programs() async {
    try {
      final r = await widget.api.programs();
      if (mounted) setState(() => launch = r);
    } catch (_) {}
  }

  Future<void> _grab() async {
    if (grabbing) return;
    grabbing = true;
    try {
      final s = await widget.api.screenshot();
      if (mounted) shotV.value = s;
    } catch (_) {
    } finally {
      grabbing = false;
    }
  }

  Future<void> _loadApps() async {
    if (appsLoading) return;
    setState(() => appsLoading = true);
    var list = apps;
    try {
      list = await widget.api.apps();
    } catch (e) {
      if (mounted) {
        TopToast.show(context, _errorText(e), color: kPink, icon: Icons.error_rounded);
      }
    }
    if (!mounted) return;
    setState(() {
      apps = list;
      appsLoading = false;
    });
  }

  Future<void> _logout() async {
    if (leaving) return;
    leaving = true;
    final p = await SharedPreferences.getInstance();
    await p.remove('token');
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute<void>(builder: (_) => const PairScreen()),
      (_) => false,
    );
  }

  Future<void> _act(
    String act, {
    Map<String, dynamic> extra = const {},
    String? label,
    bool silent = false,
    String? ask,
  }) async {
    if (ask != null) {
      final ok = await askPopup(context, ask, 'Несохранённые данные могут пропасть.');
      if (!ok || !mounted) return;
    }
    if (!silent) HapticFeedback.lightImpact();
    try {
      await widget.api.action(act, extra);
      if (!mounted || silent) return;
      TopToast.show(context, label ?? 'Готово', color: kGreen);
    } catch (e) {
      if (!mounted) return;
      TopToast.show(context, _errorText(e), color: kPink, icon: Icons.error_rounded);
    }
  }

  void _setTab(int i) {
    HapticFeedback.selectionClick();
    setState(() => tab = i);
    if (i == 3) _loadApps();
  }

  void _moveMouse(Offset delta) {
    mouse += delta * 2;
    mouseTimer ??= Timer(const Duration(milliseconds: 50), () {
      mouseTimer = null;
      final d = mouse;
      mouse = Offset.zero;
      _act('mouse_move', extra: {'dx': d.dx.round(), 'dy': d.dy.round()}, silent: true);
    });
  }

  void _scrollBy(double dy) {
    scroll += dy;
    if (scroll.abs() < 14) return;
    _act('mouse_scroll', extra: {'delta': scroll < 0 ? 120 : -120}, silent: true);
    scroll = 0;
  }

  void _sendText(String act, String label) {
    final text = sayC.text.trim();
    if (text.isEmpty) {
      TopToast.show(context, 'Сначала напиши текст',
          color: kAmber, icon: Icons.info_rounded);
      return;
    }
    sayC.clear();
    _act(act, extra: {'text': text}, label: label);
  }

  // ----- каркас -----
  Widget _page(List<Widget> cards) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final c in cards)
              Padding(padding: const EdgeInsets.only(bottom: 12), child: c),
          ],
        ),
      );

  Widget _body() {
    switch (tab) {
      case 1:
        return HdTab(api: widget.api, act: _act);
      case 2:
        return _page(_inputCards());
      case 3:
        return _page(_appCards());
      default:
        return _page(_deckCards());
    }
  }

  Widget _navItem(int i, IconData icon, String name) {
    final on = tab == i;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _setTab(i),
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: _box(
            on ? kCyan.withAlpha(26) : kSurface,
            on ? kCyan.withAlpha(100) : kSurface,
            14,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 21, color: on ? kCyan : kMuted),
              const SizedBox(height: 2),
              Text(name, style: _bold(on ? kText : kMuted, 11)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final net = widget.api.host.startsWith('100.') ? 'Tailscale' : 'Wi-Fi';
    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBg,
        surfaceTintColor: Colors.transparent,
        title: ValueListenableBuilder<int>(
          valueListenable: pingV,
          builder: (_, ms, __) => Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: ms < 0 ? kPink : kGreen,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.pcName,
                        overflow: TextOverflow.ellipsis, style: _bold(kText, 16)),
                    Text(ms < 0 ? 'Нет связи' : '$net · $ms мс', style: _soft(11)),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.power_settings_new_rounded, color: kPink),
            onPressed: () async {
              final ok = await askPopup(
                  context, 'Отключиться от ПК?', 'Для входа понадобится новый код.');
              if (ok) await _logout();
            },
          ),
        ],
      ),
      body: SafeArea(child: _body()),
      bottomNavigationBar: Container(
        color: kSurface,
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              _navItem(0, Icons.dashboard_rounded, 'Пульт'),
              _navItem(1, Icons.hd_rounded, 'HD'),
              _navItem(2, Icons.touch_app_rounded, 'Ввод'),
              _navItem(3, Icons.apps_rounded, 'Софт'),
            ],
          ),
        ),
      ),
    );
  }

  // ----- Пульт -----
  Widget _meter(String name, double value, Color color) => Container(
        padding: const EdgeInsets.all(11),
        decoration: _box(kSurface, kLine, 16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text(name, style: _bold(kMuted, 10))),
                Text('${value.round()}%', style: _bold(kText, 13)),
              ],
            ),
            const SizedBox(height: 7),
            LinearProgressIndicator(
              value: (value / 100).clamp(0.0, 1.0).toDouble(),
              minHeight: 4,
              color: value > 88 ? kPink : color,
              backgroundColor: kCard,
            ),
          ],
        ),
      );

  Widget _preview() => PcCard(
        title: 'Экран ПК',
        accent: kPink,
        child: Column(
          children: [
            Container(
              height: 190,
              width: double.infinity,
              decoration: _box(kBg, kLine, 14),
              child: ValueListenableBuilder<Shot?>(
                valueListenable: shotV,
                builder: (_, s, __) {
                  if (s == null) {
                    return Center(child: Text('Кадра пока нет', style: _soft(12)));
                  }
                  return LayoutBuilder(
                    builder: (_, con) => GestureDetector(
                      onTapUp: (d) async {
                        final r = containRect(con.biggest, s.aspect);
                        if (!r.contains(d.localPosition)) return;
                        await _act('mouse_abs', label: 'Клик', extra: {
                          'rx': (d.localPosition.dx - r.left) / r.width,
                          'ry': (d.localPosition.dy - r.top) / r.height,
                          'click': true,
                        });
                        await Future<void>.delayed(const Duration(milliseconds: 350));
                        if (mounted) await _grab();
                      },
                      child: Image.memory(
                        s.bytes,
                        width: con.maxWidth,
                        height: con.maxHeight,
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            _row([
              PressBtn(text: 'Кадр', icon: Icons.refresh_rounded, color: kCyan, onTap: _grab),
              PressBtn(
                text: autoShot ? 'Авто: вкл' : 'Авто: выкл',
                color: autoShot ? kGreen : kMuted,
                onTap: () => setState(() => autoShot = !autoShot),
              ),
              PressBtn(
                text: 'HD',
                icon: Icons.fullscreen_rounded,
                color: kBg,
                fill: kPink,
                onTap: () => _setTab(1),
              ),
            ]),
          ],
        ),
      );

  Widget _media(IconData icon, String act, String label, [Color color = kText]) =>
      PressBtn(icon: icon, color: color, onTap: () => _act(act, label: label));

  Widget _power(IconData icon, Color color, String name, String act,
          {String? ask, bool danger = false}) =>
      PressBtn(
        text: name,
        icon: icon,
        color: color,
        fill: danger ? kDanger : kCard,
        line: danger ? kPink.withAlpha(90) : kLine,
        height: 82,
        vertical: true,
        onTap: () => _act(act, label: name, ask: ask),
      );

  Widget _timerBtn(String name, int minutes) => PressBtn(
        text: name,
        onTap: () => _act('timer', extra: {'minutes': minutes}, label: 'Таймер: $name'),
      );

  List<Widget> _deckCards() => [
        HeroCard(stat: statV),
        ValueListenableBuilder<Map<String, dynamic>?>(
          valueListenable: statV,
          builder: (_, s, __) => _row([
            _meter('CPU', asDouble(s, 'cpu'), kCyan),
            _meter('RAM', asDouble(s, 'ram'), kPurple),
            _meter('ДИСК', asDouble(s, 'disk'), kGreen),
          ]),
        ),
        _preview(),
        ScenesCard(api: widget.api),
        PcCard(
          title: 'Голос и окно на ПК',
          accent: kAmber,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (final t in ['Меня слышно?', 'Пора отдыхать', 'Го в игру!'])
                    ActionChip(
                      label: Text(t, style: _bold(kMuted, 11)),
                      backgroundColor: kCard,
                      side: const BorderSide(color: kLine),
                      onPressed: () => sayC.text = t,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: sayC,
                style: const TextStyle(color: kText),
                decoration: appInputDeco('Напиши сообщение…'),
              ),
              const SizedBox(height: 10),
              _row([
                PressBtn(
                  text: 'Сказать',
                  icon: Icons.record_voice_over_rounded,
                  color: kBg,
                  fill: kCyan,
                  onTap: () => _sendText('say', 'Озвучено'),
                ),
                PressBtn(
                  text: 'Окно',
                  icon: Icons.chat_bubble_rounded,
                  color: kBg,
                  fill: kPink,
                  onTap: () => _sendText('msg', 'Окно показано'),
                ),
              ]),
            ],
          ),
        ),
        PcCard(
          title: 'Звук и медиа',
          accent: kPurple,
          child: _row([
            _media(Icons.skip_previous_rounded, 'prev', 'Предыдущий трек'),
            _media(Icons.volume_down_rounded, 'volume_down', 'Тише'),
            _media(Icons.play_arrow_rounded, 'playpause', 'Пауза / Плей', kPink),
            _media(Icons.volume_up_rounded, 'volume_up', 'Громче'),
            _media(Icons.volume_off_rounded, 'mute', 'Звук переключён', kAmber),
            _media(Icons.skip_next_rounded, 'next', 'Следующий трек'),
          ]),
        ),
        PcCard(
          title: 'Система',
          accent: kAmber,
          child: Column(
            children: [
              _row([
                _power(Icons.lock_rounded, kPurple, 'Блок', 'lock'),
                _power(Icons.visibility_off_rounded, kCyan, 'Экран выкл', 'screen_off'),
                _power(Icons.layers_clear_rounded, kGreen, 'Свернуть', 'minimize'),
              ]),
              const SizedBox(height: 8),
              _row([
                _power(Icons.bedtime_rounded, kAmber, 'Сон', 'sleep', ask: 'Усыпить ПК?'),
                _power(Icons.restart_alt_rounded, kPink, 'Рестарт', 'restart',
                    ask: 'Перезагрузить ПК?', danger: true),
                _power(Icons.power_settings_new_rounded, kPink, 'Выключить', 'shutdown',
                    ask: 'Выключить ПК?', danger: true),
              ]),
            ],
          ),
        ),
        PcCard(
          title: 'Таймер выключения',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _row([
                _timerBtn('15 мин', 15),
                _timerBtn('30 мин', 30),
                _timerBtn('1 час', 60),
                _timerBtn('2 часа', 120),
              ]),
              const SizedBox(height: 8),
              PressBtn(
                text: 'Отменить таймер',
                color: kPink,
                onTap: () =>
                    _act('timer', extra: {'minutes': 0}, label: 'Таймер отменён'),
              ),
            ],
          ),
        ),
      ];

  // ----- Ввод -----
  List<Widget> _inputCards() => [
        PcCard(
          title: 'Тачпад',
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Listener(
                      onPointerMove: (e) => _moveMouse(e.delta),
                      child: GestureDetector(
                        // эти два жеста не дают странице прокручиваться
                        onVerticalDragUpdate: (_) {},
                        onHorizontalDragUpdate: (_) {},
                        onTap: () => _act('mouse_click', silent: true),
                        onLongPress: () => _act('mouse_rclick', label: 'Правый клик'),
                        child: Container(
                          height: 250,
                          alignment: Alignment.center,
                          decoration: _box(kBg, kLine, 16),
                          child: Text(
                            'Тап: клик\nДва тапа: двойной клик\nУдержание: правая кнопка',
                            textAlign: TextAlign.center,
                            style: _soft(12),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onVerticalDragUpdate: (d) => _scrollBy(d.delta.dy),
                    child: Container(
                      width: 48,
                      height: 250,
                      decoration: _box(kCard, kLine, 16),
                      child: const Icon(Icons.unfold_more_rounded, color: kCyan),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _row([
                PressBtn(text: 'ЛКМ', onTap: () => _act('mouse_click', silent: true)),
                PressBtn(text: '2× клик', onTap: () => _act('mouse_dclick', silent: true)),
                PressBtn(text: 'ПКМ', onTap: () => _act('mouse_rclick', silent: true)),
              ]),
            ],
          ),
        ),
        PcCard(
          title: 'Печать текста',
          accent: kPink,
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: typeC,
                  style: const TextStyle(color: kText),
                  decoration: appInputDeco('Вставится туда, где курсор'),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 54,
                child: PressBtn(
                  icon: Icons.send_rounded,
                  color: kBg,
                  fill: kCyan,
                  onTap: () {
                    final text = typeC.text;
                    if (text.isEmpty) return;
                    typeC.clear();
                    _act('type_text', extra: {'text': text}, label: 'Напечатано');
                  },
                ),
              ),
            ],
          ),
        ),
        PcCard(
          title: 'Клавиши',
          accent: kPurple,
          child: Column(
            children: [
              for (final line in [
                ['Enter', 'Esc', 'Space'],
                ['Tab', 'Backspace', 'F11'],
                ['Alt+Tab', 'Alt+F4', 'Win+D'],
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _row([
                    for (final k in line)
                      PressBtn(
                        text: k,
                        onTap: () => _act('key', extra: {'key': k}, label: 'Нажато: $k'),
                      ),
                  ]),
                ),
            ],
          ),
        ),
      ];

  // ----- Софт -----
  Widget? _launchCard(String key, String title, IconData icon, Color color) {
    final list = launch[key];
    if (list is! List || list.isEmpty) return null;
    return PcCard(
      title: title,
      accent: color,
      child: Wrap(
        spacing: 8,
        children: [
          for (final e in list)
            ActionChip(
              avatar: Icon(icon, size: 16, color: color),
              label: Text('$e', style: _bold(kText, 12)),
              backgroundColor: kCard,
              side: const BorderSide(color: kLine),
              onPressed: () => _act('open', extra: {'target': '$e'}, label: 'Открыто: $e'),
            ),
        ],
      ),
    );
  }

  Widget _process(Map<String, dynamic> a) {
    final name = asStr(a, 'name');
    return Row(
      children: [
        const Icon(Icons.memory_rounded, size: 18, color: kCyan),
        const SizedBox(width: 10),
        Expanded(
          child: Text(name, overflow: TextOverflow.ellipsis, style: _bold(kText, 13)),
        ),
        Text('${asStr(a, 'mb')} МБ', style: _soft(11)),
        IconButton(
          icon: const Icon(Icons.close_rounded, color: kPink, size: 20),
          onPressed: () async {
            await _act('kill',
                extra: {'target': name}, label: 'Закрыто: $name', ask: 'Закрыть $name?');
            if (mounted) await _loadApps();
          },
        ),
      ],
    );
  }

  List<Widget> _appCards() {
    final cards = <Widget?>[
      _launchCard('buttons', 'Мои кнопки', Icons.star_rounded, kAmber),
      _launchCard('programs', 'Программы', Icons.rocket_launch_rounded, kCyan),
      _launchCard('sites', 'Сайты', Icons.public_rounded, kPurple),
    ];
    return [
      for (final c in cards)
        if (c != null) c,
      PcCard(
        title: 'Запущенные программы',
        accent: kPink,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PressBtn(
              text: appsLoading ? 'Загружаю…' : 'Обновить',
              icon: Icons.refresh_rounded,
              color: kCyan,
              height: 40,
              onTap: _loadApps,
            ),
            const SizedBox(height: 6),
            for (final a in apps) _process(a),
          ],
        ),
      ),
    ];
  }
}
// КОНЕЦ ФАЙЛА
