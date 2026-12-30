import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'main.dart';

typedef Act = Future<void> Function(String act,
    {Map<String, dynamic> extra, String? label, bool silent});

TextStyle _t(Color c, double s) =>
    TextStyle(color: c, fontSize: s, fontWeight: FontWeight.w800);

BoxDecoration _b(Color c, Color line) => BoxDecoration(
      color: c,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: line),
    );

// ---------- поток кадров ----------
class ScreenStream {
  static const levels = [[640, 42], [854, 50], [1120, 56], [1440, 64], [1800, 72]];
  final Api api;
  final frame = ValueNotifier<ui.Image?>(null);
  final info = ValueNotifier<String>('Подключаюсь…');
  final http.Client _client = http.Client();
  bool auto = true, paused = false, _closed = false;
  int level = 2, _good = 0;

  ScreenStream(this.api) {
    _loop();
  }

  void close() {
    _closed = true;
    _client.close();
    frame.value?.dispose();
  }

  void _adapt(int net) {
    if (!auto) return;
    if (net > 260) {
      _good = 0;
      if (level > 0) level--;
    } else if (net < 110 && ++_good > 10) {
      _good = 0;
      if (level < levels.length - 1) level++;
    }
  }

  Future<void> _loop() async {
    var last = '';
    var count = 0;
    final second = Stopwatch()..start();
    while (!_closed) {
      if (paused) {
        await Future.delayed(const Duration(milliseconds: 250));
        continue;
      }
      try {
        final l = levels[level];
        final sw = Stopwatch()..start();
        final r = await _client
            .get(
              Uri.parse('${api.baseUrl}/api/frame?w=${l[0]}&q=${l[1]}&last=$last'),
              headers: api.headers,
            )
            .timeout(const Duration(seconds: 8));
        if (_closed) return;
        if (r.statusCode == 404) {
          info.value = 'Обнови PCBot.exe на ПК';
          await Future.delayed(const Duration(seconds: 3));
          continue;
        }
        if (r.statusCode == 204) {
          info.value = 'Картинка не меняется';
          continue;
        }
        if (r.statusCode != 200) throw Exception('кадр');
        final server = int.tryParse(r.headers['x-ms'] ?? '') ?? 0;
        final net = sw.elapsedMilliseconds - server;
        final codec = await ui.instantiateImageCodec(r.bodyBytes);
        final next = (await codec.getNextFrame()).image;
        codec.dispose();
        if (_closed) {
          next.dispose();
          return;
        }
        last = r.headers['x-id'] ?? '';
        final old = frame.value;
        frame.value = next;
        old?.dispose();
        _adapt(net);
        count++;
        if (second.elapsedMilliseconds > 1000) {
          final fps = count * 1000 ~/ second.elapsedMilliseconds;
          info.value = '$fps к/с · $net мс · ${next.width}p';
          count = 0;
          second.reset();
        }
      } catch (_) {
        if (_closed) return;
        info.value = 'Нет связи с экраном';
        await Future.delayed(const Duration(seconds: 1));
      }
    }
  }
}

class LiveImage extends StatelessWidget {
  final ScreenStream stream;
  const LiveImage(this.stream, {super.key});

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ValueListenableBuilder<ui.Image?>(
        valueListenable: stream.frame,
        builder: (_, im, __) => im == null
            ? const Center(child: CircularProgressIndicator(color: kCyan))
            : RawImage(image: im, fit: BoxFit.contain, filterQuality: FilterQuality.low),
      ),
    );
  }
}

// ---------- вкладка HD ----------
class HdTab extends StatefulWidget {
  final Api api;
  final Act act;
  const HdTab({super.key, required this.api, required this.act});

  @override
  State<HdTab> createState() => _HdTabState();
}

class _HdTabState extends State<HdTab> with WidgetsBindingObserver {
  late final ScreenStream stream = ScreenStream(widget.api);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    stream.paused = state != AppLifecycleState.resumed;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    stream.close();
    super.dispose();
  }

  void _full() => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => HdFullscreen(stream: stream, act: widget.act)),
      );

  Widget _quality(String name, int? level) {
    final on = level == null ? stream.auto : !stream.auto && stream.level == level;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          stream.auto = level == null;
          if (level != null) stream.level = level;
        }),
        child: Container(
          height: 40,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          alignment: Alignment.center,
          decoration: _b(on ? kCyan.withAlpha(35) : kCard, on ? kCyan : kLine),
          child: Text(name, style: _t(on ? kCyan : kMuted, 12)),
        ),
      ),
    );
  }

  Widget _hint(IconData icon, Color color, String title, String sub) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: _b(color.withAlpha(28), color.withAlpha(80)),
              child: Icon(icon, color: color, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: _t(kText, 13)),
                  Text(sub, style: const TextStyle(color: kMuted, fontSize: 12)),
                ],
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
      children: [
        PcCard(
          title: 'HD-трансляция',
          accent: kPink,
          trailing: ValueListenableBuilder<String>(
            valueListenable: stream.info,
            builder: (_, v, __) =>
                Text(v, style: const TextStyle(color: kMuted, fontSize: 11)),
          ),
          child: Column(
            children: [
              GestureDetector(
                onTap: _full,
                child: Container(
                  height: 205,
                  width: double.infinity,
                  decoration: _b(kBg, kLine),
                  child: LiveImage(stream),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _full,
                  icon: const Icon(Icons.fullscreen_rounded),
                  label: const Text('На весь экран'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kPink,
                    foregroundColor: kBg,
                    textStyle: _t(kBg, 15),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(children: [
                _quality('Авто', null),
                _quality('Лёгкое', 0),
                _quality('HD', 3),
                _quality('Макс', 4),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 12),
        PcCard(
          title: 'Жесты на весь экран',
          accent: kPurple,
          child: Column(
            children: [
              _hint(Icons.touch_app_rounded, kCyan, 'Тап', 'Клик. Два быстрых тапа: двойной клик'),
              _hint(Icons.ads_click_rounded, kPink, 'Удержание', 'Правая кнопка мыши'),
              _hint(Icons.zoom_in_rounded, kAmber, 'Два пальца', 'Приблизить, затем двигать одним'),
              _hint(Icons.keyboard_rounded, kGreen, 'Панель справа', 'Прокрутка, текст, Enter, Esc'),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------- полный экран ----------
class HdFullscreen extends StatefulWidget {
  final ScreenStream stream;
  final Act act;
  const HdFullscreen({super.key, required this.stream, required this.act});

  @override
  State<HdFullscreen> createState() => _HdFullscreenState();
}

class _HdFullscreenState extends State<HdFullscreen> {
  final ring = ValueNotifier<Offset?>(null);
  Offset last = Offset.zero;
  DateTime lastAt = DateTime(2000);
  Timer? ringTimer;
  bool panel = true;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    ringTimer?.cancel();
    SystemChrome.setPreferredOrientations([]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  Future<void> _press(Offset pos, Size box, {bool right = false}) async {
    final im = widget.stream.frame.value;
    if (im == null) return;
    final r = containRect(box, im.width / im.height);
    if (!r.contains(pos)) return;
    var p = pos;
    final now = DateTime.now();
    // второй быстрый тап бьёт в ту же точку, иначе Windows не увидит двойной клик
    if (now.difference(lastAt).inMilliseconds < 400 && (p - last).distance < 30) p = last;
    last = p;
    lastAt = now;
    ring.value = p;
    ringTimer?.cancel();
    ringTimer = Timer(const Duration(milliseconds: 260), () => ring.value = null);
    HapticFeedback.selectionClick();
    await widget.act('mouse_abs', silent: true, extra: {
      'rx': (p.dx - r.left) / r.width,
      'ry': (p.dy - r.top) / r.height,
      'click': !right,
    });
    if (right) await widget.act('mouse_rclick', silent: true);
  }

  Future<void> _type() async {
    var value = '';
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        scrollable: true,
        title: Text('Напечатать на ПК', style: _t(kText, 16)),
        content: TextField(
          autofocus: true,
          style: const TextStyle(color: kText),
          decoration: appInputDeco('Текст…'),
          onChanged: (v) => value = v,
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, value),
            child: Text('Отправить', style: _t(kCyan, 14)),
          ),
        ],
      ),
    );
    if (text != null && text.isNotEmpty) {
      await widget.act('type_text', extra: {'text': text}, silent: true);
    }
  }

  void _key(String k) => widget.act('key', extra: {'key': k}, silent: true);
  void _scroll(int d) => widget.act('mouse_scroll', extra: {'delta': d}, silent: true);

  Widget _tool(IconData icon, VoidCallback onTap, [Color color = kText]) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44,
          height: 42,
          margin: const EdgeInsets.only(bottom: 5),
          decoration: _b(const Color(0xCC171C28), kLine),
          child: Icon(icon, color: color, size: 21),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              maxScale: 6,
              child: LayoutBuilder(
                builder: (_, con) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) => _press(d.localPosition, con.biggest),
                  onLongPressStart: (d) =>
                      _press(d.localPosition, con.biggest, right: true),
                  child: Stack(
                    children: [
                      Positioned.fill(child: LiveImage(widget.stream)),
                      ValueListenableBuilder<Offset?>(
                        valueListenable: ring,
                        builder: (_, p, __) => p == null
                            ? const SizedBox.shrink()
                            : Positioned(
                                left: p.dx - 14,
                                top: p.dy - 14,
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: kCyan, width: 3),
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 8,
            top: 8,
            bottom: 8,
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _tool(panel ? Icons.chevron_right_rounded : Icons.menu_rounded,
                      () => setState(() => panel = !panel), kCyan),
                  if (panel) ...[
                    _tool(Icons.keyboard_arrow_up_rounded, () => _scroll(360)),
                    _tool(Icons.keyboard_arrow_down_rounded, () => _scroll(-360)),
                    _tool(Icons.keyboard_rounded, _type, kGreen),
                    _tool(Icons.keyboard_return_rounded, () => _key('Enter')),
                    _tool(Icons.backspace_rounded, () => _key('Backspace')),
                    _tool(Icons.undo_rounded, () => _key('Esc'), kAmber),
                    _tool(Icons.close_rounded, () => Navigator.pop(context), kPink),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------- новые карточки для «Пульта» ----------
class HeroCard extends StatefulWidget {
  final ValueNotifier<Map<String, dynamic>?> stat;
  const HeroCard({super.key, required this.stat});

  @override
  State<HeroCard> createState() => _HeroCardState();
}

class _HeroCardState extends State<HeroCard> {
  final cpu = <double>[], ram = <double>[];

  @override
  void initState() {
    super.initState();
    widget.stat.addListener(_add);
  }

  @override
  void dispose() {
    widget.stat.removeListener(_add);
    super.dispose();
  }

  void _add() {
    if (!mounted) return;
    setState(() {
      cpu.add(asDouble(widget.stat.value, 'cpu'));
      ram.add(asDouble(widget.stat.value, 'ram'));
      if (cpu.length > 40) {
        cpu.removeAt(0);
        ram.removeAt(0);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final h = now.hour;
    final hello = h < 5
        ? 'Доброй ночи'
        : h < 12
            ? 'Доброе утро'
            : h < 18
                ? 'Добрый день'
                : 'Добрый вечер';
    final s = widget.stat.value;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: kPurple.withAlpha(90)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A1F57), kSurface, Color(0xFF0D3035)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(hello, style: _t(kText, 20))),
              Text('$h:${now.minute.toString().padLeft(2, '0')}', style: _t(kCyan, 26)),
            ],
          ),
          Text('ПК работает ${asStr(s, 'uptime')} · свободно ${asStr(s, 'free_gb')} ГБ',
              style: const TextStyle(color: kMuted, fontSize: 12)),
          const SizedBox(height: 14),
          SizedBox(
            height: 60,
            width: double.infinity,
            child: CustomPaint(painter: _Graph(List.of(cpu), List.of(ram))),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Text('Процессор', style: _t(kCyan, 11)),
            const SizedBox(width: 14),
            Text('Память', style: _t(kPurple, 11)),
          ]),
        ],
      ),
    );
  }
}

class _Graph extends CustomPainter {
  final List<double> cpu, ram;
  _Graph(this.cpu, this.ram);

  void _line(Canvas c, Size s, List<double> v, Color color) {
    if (v.length < 2) return;
    final path = Path();
    for (var i = 0; i < v.length; i++) {
      final x = s.width * i / (v.length - 1);
      final y = s.height * (1 - v[i].clamp(0.0, 100.0) / 100);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    c.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5);
  }

  @override
  void paint(Canvas canvas, Size size) {
    _line(canvas, size, ram, kPurple);
    _line(canvas, size, cpu, kCyan);
  }

  @override
  bool shouldRepaint(_Graph old) => true;
}

class ScenesCard extends StatefulWidget {
  final Api api;
  const ScenesCard({super.key, required this.api});

  @override
  State<ScenesCard> createState() => _ScenesCardState();
}

class _ScenesCardState extends State<ScenesCard> {
  bool busy = false;

  Future<void> _run(String name, List<String> steps) async {
    if (busy) return;
    busy = true;
    HapticFeedback.mediumImpact();
    try {
      for (final s in steps) {
        if (s == 'quiet') {
          for (var i = 0; i < 10; i++) {
            await widget.api.action('volume_down');
          }
        } else if (s == 'timer') {
          await widget.api.action('timer', {'minutes': 60});
        } else if (s == 'F11') {
          await widget.api.action('key', {'key': 'F11'});
        } else {
          await widget.api.action(s);
        }
      }
      if (mounted) TopToast.show(context, 'Сценарий: $name', color: kGreen);
    } catch (_) {
      if (mounted) {
        TopToast.show(context, 'Сценарий не выполнен',
            color: kPink, icon: Icons.error_rounded);
      }
    }
    busy = false;
  }

  Widget _scene(IconData icon, Color color, String name, String sub, List<String> steps) =>
      Expanded(
        child: GestureDetector(
          onTap: () => _run(name, steps),
          child: Container(
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.all(13),
            decoration: _b(color.withAlpha(24), color.withAlpha(90)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: color, size: 24),
                const SizedBox(height: 10),
                Text(name, style: _t(kText, 14)),
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: kMuted, fontSize: 11)),
              ],
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return PcCard(
      title: 'Сценарии',
      accent: kGreen,
      child: Column(
        children: [
          Row(children: [
            _scene(Icons.directions_walk_rounded, kCyan, 'Ухожу', 'Тишина и блокировка',
                ['quiet', 'lock']),
            _scene(Icons.nightlight_round, kPurple, 'Ночь', 'Выключение через час',
                ['quiet', 'timer', 'screen_off']),
          ]),
          Row(children: [
            _scene(Icons.movie_rounded, kAmber, 'Кино', 'F11 и громче',
                ['F11', 'volume_up', 'volume_up']),
            _scene(Icons.visibility_off_rounded, kPink, 'Спрятать', 'Свернуть и без звука',
                ['minimize', 'quiet']),
          ]),
        ],
      ),
    );
  }
}
// КОНЕЦ ФАЙЛА
