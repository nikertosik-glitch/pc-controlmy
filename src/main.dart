import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

const bg = Color(0xFF000000);
const card = Color(0xFF121218);
const hover = Color(0xFF24242E);
const pink = Color(0xFFFF6B81);
const cyan = Color(0xFF5EE6D0);
const green = Color(0xFF8FF07A);
const muted = Color(0xFF8A8A8A);

void main() => runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: bg, useMaterial3: true),
      home: PairScreen(),
    ));

class Api {
  String host;
  int port;
  String token;
  Api(this.host, this.port, this.token);
  String get base => "http://$host:$port";

  Future<Map> pair(String code) async {
    final r = await http
        .post(Uri.parse("$base/api/pair"),
            headers: {"Content-Type": "application/json"},
            body: jsonEncode({"code": code, "device": "Android"}))
        .timeout(const Duration(seconds: 7));
    if (r.statusCode != 200) {
      throw Exception(jsonDecode(r.body)['error'] ?? 'Неверный код');
    }
    return jsonDecode(r.body);
  }

  Future<Map> status() async {
    final r = await http
        .get(Uri.parse("$base/api/status"), headers: {"X-Token": token})
        .timeout(const Duration(seconds: 6));
    if (r.statusCode == 401) throw Exception("unauthorized");
    return jsonDecode(r.body);
  }

  Future<Uint8List> screenshot() async {
    final r = await http
        .get(Uri.parse("$base/api/screenshot"), headers: {"X-Token": token})
        .timeout(const Duration(seconds: 12));
    return r.bodyBytes;
  }

  Future<List> programs() async {
    final r = await http
        .get(Uri.parse("$base/api/programs"), headers: {"X-Token": token})
        .timeout(const Duration(seconds: 6));
    return jsonDecode(r.body)['items'] ?? [];
  }

  Future<void> action(String a, [Map extra = const {}]) async {
    final r = await http
        .post(Uri.parse("$base/api/action"),
            headers: {"X-Token": token, "Content-Type": "application/json"},
            body: jsonEncode({"action": a, ...extra}))
        .timeout(const Duration(seconds: 6));
    if (r.statusCode != 200) throw Exception(jsonDecode(r.body)['error']);
  }
}

class PairScreen extends StatefulWidget {
  @override
  State<PairScreen> createState() => _PairState();
}

class _PairState extends State<PairScreen> {
  final hostC = TextEditingController();
  final portC = TextEditingController(text: "8766");
  final codeC = TextEditingController();
  String err = "";
  bool loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    hostC.text = p.getString("host") ?? "";
    portC.text = p.getString("port") ?? "8766";
    final t = p.getString("token") ?? "";
    if (t.isNotEmpty && hostC.text.isNotEmpty) {
      _trySaved(hostC.text, int.tryParse(portC.text) ?? 8766, t);
    }
  }

  Future<void> _trySaved(String h, int p, String t) async {
    try {
      final api = Api(h, p, t);
      final s = await api.status();
      if (mounted) _open(api, s['name']);
    } catch (_) {}
  }

  void _open(Api api, String name) => Navigator.pushReplacement(
      context, MaterialPageRoute(builder: (_) => HomeScreen(api: api, pcName: name)));

  Future<void> connect() async {
    if (hostC.text.trim().isEmpty) {
      setState(() => err = "Введи IP с экрана ПК или отсканируй QR");
      return;
    }
    setState(() {
      loading = true;
      err = "";
    });
    try {
      final port = int.tryParse(portC.text.trim()) ?? 8766;
      final api = Api(hostC.text.trim(), port, "");
      if (codeC.text.trim().isNotEmpty) {
        final res = await api.pair(codeC.text.trim().replaceAll(" ", ""));
        api.token = res['token'];
        final p = await SharedPreferences.getInstance();
        await p.setString("host", api.host);
        await p.setString("port", api.port.toString());
        await p.setString("token", api.token);
        if (mounted) _open(api, res['name']);
      } else {
        final p = await SharedPreferences.getInstance();
        api.token = p.getString("token") ?? "";
        final s = await api.status();
        if (mounted) _open(api, s['name']);
      }
    } catch (e) {
      setState(() => err = e.toString().replaceAll("Exception: ", ""));
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(children: [
        Positioned.fill(
            child: Container(
                decoration: BoxDecoration(
                    gradient: RadialGradient(
                        center: const Alignment(-0.8, -0.8),
                        radius: 1.2,
                        colors: [const Color(0xFF7C5CFF).withOpacity(0.4), Colors.transparent])))),
        Positioned.fill(
            child: Container(
                decoration: BoxDecoration(
                    gradient: RadialGradient(
                        center: const Alignment(0.9, 0.8),
                        radius: 1.2,
                        colors: [const Color(0xFF22D3EE).withOpacity(0.3), Colors.transparent])))),
        SafeArea(
            child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(children: [
                  const SizedBox(height: 20),
                  Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                          color: card,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: pink, width: 2)),
                      child: const Icon(Icons.computer, size: 40, color: pink)),
                  const SizedBox(height: 16),
                  const Text("PC CONTROL",
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
                  const Text("adreson · adm.ryn",
                      style: TextStyle(color: pink, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  const Text("Твой компьютер в кармане", style: TextStyle(color: muted)),
                  const SizedBox(height: 24),
                  Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                          color: card,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: hover)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text("IP АДРЕС ПК",
                            style: TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        TextField(
                            controller: hostC,
                            style: const TextStyle(fontFamily: "monospace"),
                            decoration: InputDecoration(
                                hintText: "100.x.x.x или 192.168.x.x",
                                filled: true,
                                fillColor: bg,
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
                        const SizedBox(height: 12),
                        Row(children: [
                          Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            const Text("ПОРТ",
                                style: TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            TextField(
                                controller: portC,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                    filled: true,
                                    fillColor: bg,
                                    border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)))
                          ])),
                          const SizedBox(width: 12),
                          Expanded(
                              child: Padding(
                                  padding: const EdgeInsets.only(top: 20),
                                  child: ElevatedButton.icon(
                                      onPressed: () async {
                                        final res = await Navigator.push(
                                            context, MaterialPageRoute(builder: (_) => Scanner()));
                                        if (res is String) {
                                          final parts = res.split(":");
                                          if (parts.length == 3) {
                                            hostC.text = parts[0];
                                            portC.text = parts[1];
                                            codeC.text = parts[2];
                                            connect();
                                          }
                                        }
                                      },
                                      icon: const Icon(Icons.qr_code_scanner),
                                      label: const Text("СКАН QR"),
                                      style: ElevatedButton.styleFrom(
                                          backgroundColor: hover,
                                          foregroundColor: cyan,
                                          padding: const EdgeInsets.symmetric(vertical: 16),
                                          shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(14)))))),
                        ]),
                        const SizedBox(height: 16),
                        const Text("КОД С ЭКРАНА ПК",
                            style: TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        TextField(
                            controller: codeC,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: 8, color: cyan),
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                                hintText: "000 000",
                                hintStyle: TextStyle(color: muted.withOpacity(0.3), letterSpacing: 4),
                                filled: true,
                                fillColor: bg,
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: const BorderSide(color: pink, width: 1.5)))),
                        const SizedBox(height: 20),
                        SizedBox(
                            width: double.infinity,
                            height: 54,
                            child: ElevatedButton(
                                onPressed: loading ? null : connect,
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: pink,
                                    foregroundColor: bg,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                                child: loading
                                    ? const CircularProgressIndicator(color: bg)
                                    : const Text("ПОДКЛЮЧИТЬСЯ  →",
                                        style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)))),
                        if (err.isNotEmpty)
                          Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Center(
                                  child: Text(err,
                                      style: const TextStyle(color: pink), textAlign: TextAlign.center))),
                        const SizedBox(height: 12),
                        const Center(
                            child: Text("Код живет 5 минут. Потом приложение запомнит ПК само",
                                style: TextStyle(color: muted, fontSize: 11), textAlign: TextAlign.center)),
                      ]))
                ])))
      ]),
    );
  }
}

class Scanner extends StatefulWidget {
  @override
  State<Scanner> createState() => _ScannerState();
}

class _ScannerState extends State<Scanner> {
  bool done = false;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(backgroundColor: bg, title: const Text("Наведи на QR-код на ПК")),
      body: MobileScanner(onDetect: (cap) {
        if (done) return;
        final code = cap.barcodes.isNotEmpty ? cap.barcodes.first.rawValue : null;
        if (code != null) {
          done = true;
          Navigator.pop(context, code);
        }
      }));
}

class HomeScreen extends StatefulWidget {
  final Api api;
  final String pcName;
  HomeScreen({required this.api, required this.pcName});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  Map? stat;
  Uint8List? shot;
  List progs = [];
  Timer? t1, t2, _mouseT;
  double _dx = 0, _dy = 0;
  bool autoShot = true;
  final typeC = TextEditingController();

  @override
  void initState() {
    super.initState();
    _poll();
    _shot();
    _loadProgs();
    t1 = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
    t2 = Timer.periodic(const Duration(seconds: 4), (_) {
      if (autoShot) _shot();
    });
  }

  @override
  void dispose() {
    t1?.cancel();
    t2?.cancel();
    _mouseT?.cancel();
    super.dispose();
  }

  Future<void> _poll() async {
    try {
      final s = await widget.api.status();
      if (mounted) setState(() => stat = s);
    } catch (e) {
      if (e.toString().contains("unauthorized")) _logout();
    }
  }

  Future<void> _shot() async {
    try {
      final b = await widget.api.screenshot();
      if (mounted) setState(() => shot = b);
    } catch (_) {}
  }

  Future<void> _loadProgs() async {
    try {
      final p = await widget.api.programs();
      if (mounted) setState(() => progs = p);
    } catch (_) {}
  }

  Future<void> _logout() async {
    final p = await SharedPreferences.getInstance();
    await p.clear();
    if (mounted) {
      Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => PairScreen()), (_) => false);
    }
  }

  void _moveMouse(double dx, double dy) {
    _dx += dx * 2;
    _dy += dy * 2;
    _mouseT ??= Timer(const Duration(milliseconds: 90), () {
      final x = _dx.round(), y = _dy.round();
      _dx = 0;
      _dy = 0;
      _mouseT = null;
      if (x != 0 || y != 0) widget.api.action("mouse_move", {"dx": x, "dy": y}).catchError((_) {});
    });
  }

  Future<void> _act(String a, {Map extra = const {}, String? confirm}) async {
    if (confirm != null &&
        await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(backgroundColor: card, title: Text(confirm), actions: [
                      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Отмена")),
                      TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text("Да", style: TextStyle(color: pink)))
                    ])) !=
            true) return;
    HapticFeedback.lightImpact();
    try {
      await widget.api.action(a, extra);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text("✓ Готово"), duration: Duration(seconds: 1), backgroundColor: card));
      }
      _shot();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Ошибка: $e"), backgroundColor: pink));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          backgroundColor: bg,
          title: Row(children: [
            Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                    color: green, shape: BoxShape.circle, boxShadow: [BoxShadow(color: green, blurRadius: 8)])),
            const SizedBox(width: 8),
            Expanded(child: Text(widget.pcName, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900))),
          ]),
          actions: [IconButton(icon: const Icon(Icons.logout, color: pink), onPressed: _logout)]),
      body: RefreshIndicator(
          onRefresh: () async {
            await _poll();
            await _shot();
          },
          child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(children: [
                if (stat != null)
                  Row(
                      children: ["CPU", "RAM", "DISK"].map((k) {
                    final v = (({
                          "CPU": stat!['cpu'],
                          "RAM": stat!['ram'],
                          "DISK": stat!['disk']
                        }[k] ??
                        0) as num)
                        .toDouble();
                    return Expanded(
                        child: Container(
                            margin: EdgeInsets.only(right: k != "DISK" ? 8 : 0),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(20)),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(k, style: const TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 6),
                              Text("${v.toStringAsFixed(0)}%",
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                              const SizedBox(height: 8),
                              LinearProgressIndicator(value: v / 100, color: v > 90 ? pink : cyan, backgroundColor: hover)
                            ])));
                  }).toList()),
                if (stat != null)
                  Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(14)),
                      child: Row(children: [
                        const Icon(Icons.access_time, color: muted, size: 16),
                        const SizedBox(width: 6),
                        Text("Работает: ${stat!['uptime']} • Свободно: ${stat!['free_gb']} ГБ",
                            style: const TextStyle(color: muted, fontSize: 12))
                      ])),
                const SizedBox(height: 16),
                Container(
                    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(24)),
                    padding: const EdgeInsets.all(10),
                    child: Column(children: [
                      ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: shot == null
                              ? Container(
                                  height: 180,
                                  color: bg,
                                  child: const Center(child: CircularProgressIndicator(color: pink)))
                              : GestureDetector(
                                  onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                          builder: (_) => Scaffold(
                                              backgroundColor: bg,
                                              appBar: AppBar(backgroundColor: bg),
                                              body: Center(child: InteractiveViewer(child: Image.memory(shot!)))))),
                                  child: Image.memory(shot!, fit: BoxFit.cover))),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(
                            child: ElevatedButton.icon(
                                onPressed: _shot,
                                icon: const Icon(Icons.refresh),
                                label: const Text("ОБНОВИТЬ"),
                                style: ElevatedButton.styleFrom(
                                    backgroundColor: hover,
                                    foregroundColor: cyan,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))),
                        const SizedBox(width: 8),
                        const Text("Авто", style: TextStyle(color: muted, fontSize: 12)),
                        Switch(value: autoShot, activeColor: pink, onChanged: (v) => setState(() => autoShot = v))
                      ])
                    ])),
                const SizedBox(height: 16),
                GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 1.15,
                    children: [
                      _btn("🔒", "Блок", () => _act("lock")),
                      _btn("🌑", "Экран\nвыкл", () => _act("screen_off")),
                      _btn("🪟", "Свернуть", () => _act("minimize")),
                      _btn("😴", "Сон", () => _act("sleep", confirm: "Усыпить ПК?"), color: hover),
                      _btn("🔄", "Перезапуск", () => _act("restart", confirm: "Перезагрузить?"),
                          color: const Color(0xFF3A1420), tColor: pink),
                      _btn("⛔", "Выкл", () => _act("shutdown", confirm: "Выключить ПК?"),
                          color: const Color(0xFF3A1420), tColor: pink),
                    ]),
                const SizedBox(height: 12),
                Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(20)),
                    child: Row(children: [
                      _circle(Icons.volume_down, () => _act("volume_down")),
                      _circle(Icons.volume_off, () => _act("mute")),
                      _circle(Icons.play_arrow, () => _act("playpause")),
                      _circle(Icons.volume_up, () => _act("volume_up")),
                    ])),
                const SizedBox(height: 16),
                if (progs.isNotEmpty)
                  SizedBox(
                      width: double.infinity,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text("ПРОГРАММЫ И САЙТЫ",
                            style: TextStyle(color: muted, fontWeight: FontWeight.bold, fontSize: 11)),
                        const SizedBox(height: 8),
                        Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: progs
                                .take(14)
                                .map((e) => ActionChip(
                                    label: Text(e.toString(), style: const TextStyle(fontSize: 12)),
                                    backgroundColor: card,
                                    side: const BorderSide(color: hover),
                                    onPressed: () => _act("open", extra: {"target": e})))
                                .toList())
                      ])),
                const SizedBox(height: 16),
                Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(20)),
                    child: Column(children: [
                      const Text("МЫШЬ И КЛАВИАТУРА",
                          style: TextStyle(color: muted, fontWeight: FontWeight.bold, fontSize: 11)),
                      const SizedBox(height: 12),
                      Container(
                          height: 140,
                          decoration: BoxDecoration(
                              color: bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: hover)),
                          child: GestureDetector(
                              onPanUpdate: (d) => _moveMouse(d.delta.dx, d.delta.dy),
                              onTap: () => _act("mouse_click"),
                              child: const Center(
                                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                Icon(Icons.touch_app, color: muted),
                                SizedBox(height: 6),
                                Text("Води пальцем — мышь двигается\nТап — клик",
                                    textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 12))
                              ])))),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                            child: TextField(
                                controller: typeC,
                                decoration: InputDecoration(
                                    hintText: "Напечатать на ПК...",
                                    filled: true,
                                    fillColor: bg,
                                    border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none)))),
                        const SizedBox(width: 8),
                        ElevatedButton(
                            onPressed: () {
                              if (typeC.text.isNotEmpty) {
                                _act("type_text", extra: {"text": typeC.text});
                                typeC.clear();
                              }
                            },
                            style: ElevatedButton.styleFrom(
                                backgroundColor: pink,
                                foregroundColor: bg,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                padding: const EdgeInsets.all(16)),
                            child: const Icon(Icons.send))
                      ])
                    ]))
              ]))),
    );
  }

  Widget _btn(String emoji, String label, VoidCallback tap, {Color color = card, Color tColor = Colors.white}) =>
      GestureDetector(
          onTap: tap,
          child: Container(
              decoration: BoxDecoration(
                  color: color, borderRadius: BorderRadius.circular(20), border: Border.all(color: hover)),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(emoji, style: const TextStyle(fontSize: 24)),
                const SizedBox(height: 6),
                Text(label,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: tColor, fontWeight: FontWeight.bold, fontSize: 12))
              ])));

  Widget _circle(IconData icon, VoidCallback tap) => Expanded(
      child: GestureDetector(
          onTap: tap,
          child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              height: 48,
              decoration: BoxDecoration(color: hover, borderRadius: BorderRadius.circular(14)),
              child: Icon(icon, color: Colors.white))));
}
