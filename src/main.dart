import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const kBg = Color(0xFF0B0B0F);
const kCard = Color(0xFF14141B);
const kLine = Color(0xFF24242F);
const kAcc = Color(0xFF6FE3CF);
const kDanger = Color(0xFFFF6B81);
const kSub = Color(0xFF8B8B99);
const kText = Color(0xFFF2F2F5);

void main() => runApp(const PcApp());

class PcApp extends StatelessWidget {
  const PcApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'PC Control',
      theme: ThemeData.dark(useMaterial3: true).copyWith(scaffoldBackgroundColor: kBg),
      home: const PairScreen(),
    );
  }
}

class Api {
  Api(this.host, this.port, this.token);
  String host;
  int port;
  String token;
  String get base => 'http://$host:$port';

  Future<Map<String, dynamic>> pair(String code) async {
    final r = await http
        .post(Uri.parse('$base/api/pair'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'code': code, 'device': 'Android app'}))
        .timeout(const Duration(seconds: 7));
    final b = jsonDecode(r.body);
    if (r.statusCode != 200) throw Exception(b['error'] ?? 'Ошибка ${r.statusCode}');
    return Map<String, dynamic>.from(b);
  }

  Future<Map<String, dynamic>> status() async {
    final r = await http
        .get(Uri.parse('$base/api/status'), headers: {'X-Token': token})
        .timeout(const Duration(seconds: 5));
    if (r.statusCode == 401) throw Exception('unauthorized');
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return Map<String, dynamic>.from(jsonDecode(r.body));
  }

  Future<Uint8List> screenshot() async {
    final r = await http
        .get(Uri.parse('$base/api/screenshot?w=900&q=60&cursor=1'), headers: {'X-Token': token})
        .timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) throw Exception('HTTP ${r.statusCode}');
    return r.bodyBytes;
  }

  Future<List<dynamic>> programs() async {
    final r = await http
        .get(Uri.parse('$base/api/programs'), headers: {'X-Token': token})
        .timeout(const Duration(seconds: 5));
    if (r.statusCode != 200) return [];
    return (jsonDecode(r.body)['items'] ?? []) as List;
  }

  Future<void> action(String a, [Map<String, dynamic> extra = const {}]) async {
    final r = await http
        .post(Uri.parse('$base/api/action'),
            headers: {'X-Token': token, 'Content-Type': 'application/json'},
            body: jsonEncode({'action': a, ...extra}))
        .timeout(const Duration(seconds: 6));
    if (r.statusCode != 200) {
      throw Exception(jsonDecode(r.body)['error'] ?? 'HTTP ${r.statusCode}');
    }
  }
}

class PairScreen extends StatefulWidget {
  const PairScreen({super.key});
  @override
  State<PairScreen> createState() => _PairScreenState();
}

class _PairScreenState extends State<PairScreen> {
  final hostC = TextEditingController();
  final portC = TextEditingController(text: '8766');
  final codeC = TextEditingController();
  bool busy = false;
  String error = '';

  @override
  void initState() {
    super.initState();
    _auto();
  }

  @override
  void dispose() {
    hostC.dispose();
    portC.dispose();
    codeC.dispose();
    super.dispose();
  }

  Future<void> _auto() async {
    final p = await SharedPreferences.getInstance();
    hostC.text = p.getString('host') ?? '';
    portC.text = p.getString('port') ?? '8766';
    final token = p.getString('token') ?? '';
    if (token.isNotEmpty && hostC.text.isNotEmpty) {
      setState(() => busy = true);
      try {
        final api = Api(hostC.text, int.tryParse(portC.text) ?? 8766, token);
        final s = await api.status();
        if (mounted) _open(api, (s['name'] ?? 'ПК').toString());
        return;
      } catch (_) {}
      if (mounted) setState(() => busy = false);
    }
  }

  void _open(Api api, String name) {
    Navigator.pushReplacement(context,
        MaterialPageRoute(builder: (_) => HomeScreen(api: api, pcName: name)));
  }

  Future<void> _connect() async {
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final host = hostC.text.trim();
      if (host.isEmpty) throw Exception('Введи адрес ПК (с экрана ПК: 100.x.x.x:8766)');
      final api = Api(host, int.tryParse(portC.text) ?? 8766, '');
      final code = codeC.text.trim().replaceAll(' ', '');
      if (code.length != 6) throw Exception('Код — 6 цифр с экрана ПК');
      final res = await api.pair(code);
      api.token = res['token'];
      final p = await SharedPreferences.getInstance();
      await p.setString('host', host);
      await p.setString('port', portC.text);
      await p.setString('token', api.token);
      if (mounted) _open(api, (res['name'] ?? 'ПК').toString());
    } catch (e) {
      setState(() => error = e.toString().replaceAll('Exception: ', ''));
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String hint) => InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Color(0xFF4A4A55)),
          filled: true,
          fillColor: kCard,
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: kLine)),
          enabledBorder: const OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
              borderSide: BorderSide(color: kLine)),
        );

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('PC Control',
                      style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: kText)),
                  const SizedBox(height: 4),
                  const Text('Твой компьютер в кармане',
                      style: TextStyle(color: kSub)),
                  const SizedBox(height: 24),
                  TextField(
                      controller: hostC,
                      style: const TextStyle(fontFamily: 'monospace', color: kText),
                      decoration: deco('IP ПК: 100.x.x.x или 192.168.x.x')),
                  const SizedBox(height: 10),
                  TextField(
                      controller: portC,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(fontFamily: 'monospace', color: kSub),
                      decoration: deco('8766')),
                  const SizedBox(height: 10),
                  TextField(
                    controller: codeC,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 28,
                        letterSpacing: 8,
                        fontWeight: FontWeight.w800,
                        color: kAcc),
                    decoration: deco('000000'),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: busy ? null : _connect,
                      style: FilledButton.styleFrom(
                          backgroundColor: kAcc,
                          foregroundColor: const Color(0xFF06231E),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16))),
                      child: busy
                          ? const SizedBox(
                              width: 20, height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Подключить',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ),
                  if (error.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(error,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: kDanger)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.api, required this.pcName});
  final Api api;
  final String pcName;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic>? stat;
  Uint8List? shot;
  List<dynamic> programs = [];
  Timer? t1, t2;
  bool alive = true;
  final typeC = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAll();
    t1 = Timer.periodic(const Duration(seconds: 2), (_) => _status());
    t2 = Timer.periodic(const Duration(seconds: 2), (_) => _shot());
  }

  @override
  void dispose() {
    alive = false;
    t1?.cancel();
    t2?.cancel();
    typeC.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    await _status();
    await _shot();
    try {
      final p = await widget.api.programs();
      if (mounted) setState(() => programs = p);
    } catch (_) {}
  }

  Future<void> _status() async {
    try {
      final s = await widget.api.status();
      if (mounted) setState(() => stat = s);
    } catch (e) {
      if (e.toString().contains('unauthorized')) _logout();
    }
  }

  Future<void> _shot() async {
    try {
      final b = await widget.api.screenshot();
      if (mounted) setState(() => shot = b);
    } catch (_) {}
  }

  Future<void> _logout() async {
    final p = await SharedPreferences.getInstance();
    await p.remove('token');
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(context,
        MaterialPageRoute(builder: (_) => const PairScreen()), (_) => false);
  }

  Future<void> _act(String a, [Map<String, dynamic> extra = const {}]) async {
    try {
      await widget.api.action(a, extra);
      if (mounted) _snack('Готово');
    } catch (e) {
      if (mounted) _snack(e.toString().replaceAll('Exception: ', ''), true);
    }
  }

  void _snack(String msg, [bool danger = false]) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg,
          style: TextStyle(color: danger ? kDanger : kText)),
      behavior: SnackBarBehavior.floating,
      backgroundColor: kCard,
      duration: const Duration(seconds: 1),
    ));
  }

  Future<void> _confirm(String text, Future<void> Function() run) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: kCard,
        title: Text(text, style: const TextStyle(color: kText)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Отмена', style: TextStyle(color: kSub))),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Да', style: TextStyle(color: kDanger))),
        ],
      ),
    );
    if (ok == true) await run();
  }

  @override
  Widget build(BuildContext context) {
    Widget metric(String label, dynamic v) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: kCard,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: kLine)),
            child: Column(
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 10, color: kSub, letterSpacing: 1)),
                const SizedBox(height: 4),
                Text('${((v ?? 0) as num).toStringAsFixed(0)}%',
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        fontFamily: 'monospace',
                        color: kText)),
              ],
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(
        backgroundColor: kBg,
        title: Text(widget.pcName,
            style: const TextStyle(fontWeight: FontWeight.w800, color: kText)),
        actions: [
          IconButton(
              icon: const Icon(Icons.logout_rounded, color: kSub),
              onPressed: _logout),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Row(children: [
            metric('CPU', stat?['cpu']),
            const SizedBox(width: 8),
            metric('RAM', stat?['ram']),
            const SizedBox(width: 8),
            metric('DISK', stat?['disk']),
          ]),
          const SizedBox(height: 12),
          Container(
            height: 180,
            clipBehavior: Clip.hardEdge,
            decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: kLine)),
            child: shot == null
                ? const Center(
                    child: CircularProgressIndicator(color: kAcc))
                : InteractiveViewer(
                    child: Image.memory(shot!,
                        fit: BoxFit.contain, gaplessPlayback: true)),
          ),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            IconButton(onPressed: () => _act('prev'), icon: const Icon(Icons.skip_previous_rounded)),
            IconButton(onPressed: () => _act('volume_down'), icon: const Icon(Icons.volume_down_rounded)),
            IconButton(
                onPressed: () => _act('playpause'),
                icon: const Icon(Icons.play_arrow_rounded, size: 36, color: kAcc)),
            IconButton(onPressed: () => _act('volume_up'), icon: const Icon(Icons.volume_up_rounded)),
            IconButton(onPressed: () => _act('mute'), icon: const Icon(Icons.volume_off_rounded, color: kDanger)),
            IconButton(onPressed: () => _act('next'), icon: const Icon(Icons.skip_next_rounded)),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ActionChip(
                label: const Text('🔒 Блок'),
                backgroundColor: kCard,
                onPressed: () => _act('lock')),
            ActionChip(
                label: const Text('🪟 Свернуть'),
                backgroundColor: kCard,
                onPressed: () => _act('minimize')),
            ActionChip(
                label: const Text('🌑 Экран выкл'),
                backgroundColor: kCard,
                onPressed: () => _act('screen_off')),
            ActionChip(
                label: const Text('😴 Сон'),
                backgroundColor: kCard,
                onPressed: () => _confirm('Усыпить ПК?', () => _act('sleep'))),
            ActionChip(
                label: const Text('🔄 Рестарт'),
                backgroundColor: kCard,
                onPressed: () =>
                    _confirm('Перезагрузить?', () => _act('restart'))),
            ActionChip(
                label: const Text('⛔ Выкл'),
                backgroundColor: kCard,
                onPressed: () => _confirm('Выключить ПК?', () => _act('shutdown'))),
          ]),
          const SizedBox(height: 12),
          if (programs.isNotEmpty) ...[
            const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text('ПРОГРАММЫ / САЙТЫ',
                    style: TextStyle(color: kSub, letterSpacing: 1, fontSize: 11))),
            Wrap(spacing: 8, runSpacing: 8,
                children: programs
                    .map((e) => ActionChip(
                        label: Text('$e'),
                        backgroundColor: kCard,
                        onPressed: () => _act('open', {'target': '$e'})))
                    .toList()),
            const SizedBox(height: 12),
          ],
          Row(children: [
            Expanded(
                child: TextField(
                    controller: typeC,
                    style: const TextStyle(color: kText),
                    decoration: InputDecoration(
                        hintText: 'Напечатать на ПК',
                        hintStyle: const TextStyle(color: Color(0xFF4A4A55)),
                        filled: true,
                        fillColor: kCard,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14))))),
            const SizedBox(width: 8),
            IconButton.filled(
                onPressed: () {
                  final t = typeC.text.trim();
                  if (t.isNotEmpty) {
                    _act('type_text', {'text': t});
                    typeC.clear();
                  }
                },
                icon: const Icon(Icons.send_rounded)),
          ]),
        ],
      ),
    );
  }
}
