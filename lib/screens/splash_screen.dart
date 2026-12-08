import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

/// Het LeliCloud-opstartscherm (zelfde animatie als op de website, splash.js).
///
/// boot : de bollen ploppen op, de byte vliegt omhoog en het woord 'lelicloud' schuift erin.
/// login: de bollen zakken in elkaar en "Welkom terug, Dylan" wordt ontcijferd.
/// Het scherm blijft staan tot [until] klaar is (minimaal ~3 seconden) en gaat dan naar [next].
/// Staat 'minder beweging' aan op de telefoon, dan is het een rustig, kort scherm.
class SplashScreen extends StatefulWidget {
  final bool login;
  final String? name;
  final Future<void>? until;
  final WidgetBuilder next;
  const SplashScreen({super.key, this.login = false, this.name, this.until, required this.next});

  static const navy = Color(0xFF0B1530);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _intro; // de opbouw
  late final AnimationController _wait; // ademen tijdens het wachten
  late final AnimationController _exit; // weg drijven
  late final Ticker _ticker; // achtergrond
  final _field = _Field();
  ui.Image? _word;
  bool _calm = false;
  bool _waiting = false;
  bool _started = false;
  String _hello = '';

  int get _minMs => _calm ? 600 : (widget.login ? 2900 : 3100);

  @override
  void initState() {
    super.initState();
    _intro = AnimationController(vsync: this, duration: Duration(milliseconds: widget.login ? 2900 : 3100));
    _wait = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
    _exit = AnimationController(vsync: this, duration: const Duration(milliseconds: 760));
    _ticker = createTicker((d) => setState(() => _field.t = d.inMicroseconds / 1e6))..start();
    _loadWord();
  }

  Future<void> _loadWord() async {
    final data = await rootBundle.load('assets/splash_word.png');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    if (mounted) setState(() => _word = frame.image);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _calm = MediaQuery.of(context).disableAnimations;
    _run();
  }

  Future<void> _run() async {
    if (_calm) {
      _intro.value = 1;
      if (widget.login) _hello = _fullHello;
    } else {
      _intro.forward();
      // golfjes in de achtergrond op de momenten dat de byte aankomt
      Future.delayed(Duration(milliseconds: widget.login ? 1150 : 1710), () => _field.wave(.6));
      if (widget.login) Future.delayed(const Duration(milliseconds: 900), _decode);
    }
    final min = Future.delayed(Duration(milliseconds: _minMs));
    final ready = (widget.until ?? Future.value()).timeout(const Duration(seconds: 10), onTimeout: () {}).catchError((_) {});
    var done = false;
    Future.wait([min, ready]).then((_) => done = true);
    await min;
    if (!done && !_calm && mounted) {
      setState(() => _waiting = true);
      _wait.repeat();
    }
    await Future.wait([min, ready]);
    _wait.stop();
    if (!mounted) return;
    _field.wave(.7);
    await _exit.forward();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      pageBuilder: (c, _, __) => widget.next(c),
      transitionDuration: const Duration(milliseconds: 250),
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  String get _fullHello => widget.name == null || widget.name!.isEmpty ? 'Welkom terug' : 'Welkom terug, ${widget.name}';

  /// "Welkom terug" verschijnt als ontcijferde tekst, letter voor letter.
  Future<void> _decode() async {
    final text = _fullHello;
    const glyphs = r'01<>/\{}[]#%&*+=ABCDEFabcdef';
    final rnd = math.Random();
    final show = List.generate(text.length, (i) => i * 30);
    final doneAt = List.generate(text.length, (i) => 320 + i * 42 + rnd.nextInt(220));
    final end = doneAt.reduce(math.max);
    final sw = Stopwatch()..start();
    while (mounted && sw.elapsedMilliseconds < end) {
      final t = sw.elapsedMilliseconds;
      final b = StringBuffer();
      for (var i = 0; i < text.length; i++) {
        if (t < show[i]) break;
        b.write(text[i] == ' ' || t >= doneAt[i] ? text[i] : glyphs[rnd.nextInt(glyphs.length)]);
      }
      setState(() => _hello = b.toString());
      await Future.delayed(const Duration(milliseconds: 45));
    }
    if (mounted) setState(() => _hello = text);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _intro.dispose();
    _wait.dispose();
    _exit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final w = math.min(size.width * .78, 460.0);
    final name = widget.name;
    final helloStyle = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: const ['Menlo', 'Courier New', 'Courier'],
      fontSize: 17,
      color: const Color(0xFFC7D2EA),
      decoration: TextDecoration.none,
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: SplashScreen.navy),
      child: Material(
        color: SplashScreen.navy,
        child: AnimatedBuilder(
          animation: Listenable.merge([_intro, _wait, _exit]),
          builder: (_, __) {
            final ex = Curves.easeIn.transform(_exit.value);
            return Stack(fit: StackFit.expand, children: [
              if (!_calm) CustomPaint(painter: _FieldPainter(_field)),
              Opacity(
                opacity: (1 - _exit.value * 1.3).clamp(0.0, 1.0),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  SizedBox(
                    width: w,
                    height: w * 100 / 538.49,
                    child: CustomPaint(
                      painter: _LogoPainter(
                        t: _intro.value * _intro.duration!.inMilliseconds,
                        login: widget.login,
                        calm: _calm,
                        word: _word,
                        breathe: _waiting ? _wait.value : null,
                        exit: ex,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    height: 26,
                    child: widget.login
                        ? Text.rich(
                            TextSpan(style: helloStyle, children: [
                              TextSpan(text: _hello.length <= 14 || name == null ? _hello : _hello.substring(0, 14)),
                              if (name != null && _hello.length > 14)
                                TextSpan(text: _hello.substring(14), style: const TextStyle(color: Color(0xFFF1F5FF), fontWeight: FontWeight.w600)),
                              if (_hello.length < _fullHello.length)
                                const WidgetSpan(alignment: PlaceholderAlignment.baseline, baseline: TextBaseline.alphabetic,
                                    child: SizedBox(width: 10, height: 3, child: ColoredBox(color: Color(0xFF06B6D4)))),
                            ]),
                          )
                        : null,
                  ),
                ]),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- het logo

double _seg(double t, double start, double dur) => ((t - start) / dur).clamp(0.0, 1.0);

/// scale 0 → 1.18 → .94 → 1 (het 'ploppen')
double _pop(double p, {bool big = false}) {
  if (p <= 0) return 0;
  if (p < .55) return Curves.easeOut.transform(p / .55) * (big ? 1.14 : 1.18);
  if (p < .78) return (big ? 1.14 : 1.18) + ((p - .55) / .23) * (.94 - (big ? 1.14 : 1.18));
  return .94 + ((p - .78) / .22) * .06;
}

class _LogoPainter extends CustomPainter {
  final double t; // ms sinds start
  final bool login;
  final bool calm;
  final ui.Image? word;
  final double? breathe;
  final double exit;
  _LogoPainter({required this.t, required this.login, required this.calm, required this.word, required this.breathe, required this.exit});

  static const _cBlue = Color(0xFF1D4ED8), _cMid = Color(0xFF1571D7), _cLight = Color(0xFF0E93D5), _cCyan = Color(0xFF06B6D4);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 538.49; // svg-eenheden → pixels
    // In de boot-animatie staat het beeldmerk eerst in het midden en schuift dan naar links
    final slide = login || calm ? 1.0 : Curves.easeInOutCubic.transform(_seg(t, 2200, 760));
    final shift = (1 - slide) * .34724 * size.width;
    canvas.save();
    canvas.translate(shift, 0);
    canvas.scale(s);

    // ---- woordmerk (schuift onder een 'masker' vandaan)
    if (word != null) {
      double wx, wOpacity;
      if (calm) {
        wx = 0;
        wOpacity = 1;
      } else if (login) {
        final p = Curves.easeOutCubic.transform(_seg(t, 560, 500));
        wx = -24 * (1 - p);
        wOpacity = p;
      } else {
        wx = -355 * (1 - slide);
        wOpacity = t >= 2200 ? 1 : 0;
      }
      wx += exit * 24;
      wOpacity *= (1 - exit * 2).clamp(0.0, 1.0);
      if (wOpacity > 0) {
        canvas.save();
        canvas.clipRect(const Rect.fromLTWH(185.52, -20, 1200, 140));
        final paint = Paint()
          ..filterQuality = FilterQuality.high
          ..color = Color.fromRGBO(0, 0, 0, wOpacity);
        canvas.drawImageRect(word!, Rect.fromLTWH(0, 0, word!.width.toDouble(), word!.height.toDouble()),
            Rect.fromLTWH(185.52 + wx, 0, 538.49 - 185.52, 100), paint);
        canvas.restore();
      }
    }

    // ---- beeldmerk (in de coördinaten van het logo: scale 1.61, translate -14 -10)
    canvas.scale(1.61);
    canvas.translate(-14, -10);
    final ex = exit;

    void part(Offset c, double scaleX, double scaleY, double dy, double opacity, void Function(Paint) draw, Color color, {Offset? origin}) {
      if (opacity <= 0 || scaleX <= 0 || scaleY <= 0) return;
      final o = origin ?? c;
      canvas.save();
      canvas.translate(o.dx, o.dy + dy);
      canvas.scale(scaleX, scaleY);
      canvas.translate(-o.dx, -o.dy);
      draw(Paint()..color = color.withOpacity(opacity.clamp(0.0, 1.0)));
      canvas.restore();
    }

    double br(int i) => breathe == null ? 1 : 1 + .06 * math.sin(((breathe! - i * .157) % 1) * math.pi);

    // bollen: [middelpunt, straal, kleur, start (boot), groot]
    final bubs = [
      (const Offset(34, 52), 18.0, _cBlue, 150.0, false),
      (const Offset(90, 50), 20.0, _cLight, 330.0, false),
      (const Offset(62, 40), 28.0, _cMid, 560.0, true),
    ];

    // onderkant (rechthoek) groeit vanuit het midden
    final baseP = calm ? 1.0 : Curves.easeOutCubic.transform(_seg(t, login ? 420.0 : 470.0, 420));
    part(const Offset(62, 60), baseP, 1, -ex * 170, 1 - ex, (p) => canvas.drawRect(const Rect.fromLTWH(34, 50, 56, 20), p), _cMid,
        origin: const Offset(62, 70));

    for (var i = 0; i < 3; i++) {
      final b = bubs[i];
      double sc, dy = 0, op = 1;
      if (calm) {
        sc = 1;
      } else if (login) {
        final p = _seg(t, 80 + i * 130.0, 640);
        final e = Curves.easeInOutCubic.transform(p);
        dy = -120 * (1 - e);
        sc = .7 + .3 * e;
        op = math.min(1, p * 1.5);
      } else {
        sc = _pop(_seg(t, b.$4, b.$5 ? 620.0 : 520.0), big: b.$5);
        // even in elkaar veren als de byte aankomt
        final sq = _seg(t, 1790 + i * 90.0, 420);
        if (sq > 0 && sq < 1) sc *= 1 + .06 * math.sin(sq * math.pi);
        op = sc > 0 ? 1 : 0;
      }
      sc *= br(i);
      final up = ex * (140 + i * 30);
      part(b.$1, sc * (1 + ex * .4), sc * (1 + ex * .4), dy - up, op * (1 - ex), (p) => canvas.drawCircle(b.$1, b.$2, p), b.$3);
    }

    // de byte: vliegt vanuit de wolk omhoog naar zijn plek (een upload)
    const dotC = Offset(108, 20);
    double dx = 0, ddy = 0, ds = 1, dop = 1;
    if (!calm) {
      final p = _seg(t, login ? 650.0 : 1150.0, 620);
      if (p <= 0) {
        dop = 0;
      } else if (p < .3) {
        final q = p / .3;
        dx = -44 + 14 * q; ddy = 30 - 24 * q; ds = .4 + .4 * q; dop = q;
      } else if (p < .7) {
        final q = (p - .3) / .4;
        dx = -30 + 24 * q; ddy = 6 - 20 * q; ds = .8 + .35 * q;
      } else {
        final q = (p - .7) / .3;
        dx = -6 + 6 * q; ddy = -14 + 14 * q; ds = 1.15 - .15 * q;
      }
      if (breathe != null) {
        final q = breathe!;
        if (q < .45) { ddy = -10 * q / .45; dop = 1 - q / .45; }
        else if (q < .5) { dop = 0; }
        else { final r = (q - .5) / .5; dx = -30 * (1 - r); ddy = 14 * (1 - r); ds = .5 + .5 * r; dop = r; }
      }
    }
    // gloed na aankomst
    final glow = calm ? 0.0 : math.max(0.0, 1 - (_seg(t, (login ? 650.0 : 1150.0) + 560, 900) - .25).abs() * 2.2);
    canvas.save();
    canvas.translate(dx + ex * 40, ddy - ex * 260);
    final dc = Color.lerp(_cCyan, const Color(0xFFA5F3FC), glow * .8)!;
    if (glow > 0 && dop > 0) {
      canvas.drawCircle(dotC, 6 * ds + 4, Paint()
        ..color = const Color(0xFF22D3EE).withOpacity(.5 * glow * dop)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    }
    if (dop > 0) canvas.drawCircle(dotC, 6 * ds, Paint()..color = dc.withOpacity((dop * (1 - ex)).clamp(0.0, 1.0)));
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LogoPainter o) => true;
}

// ---------------------------------------------------------------- achtergrond: drijvende stippen met golven

class _Field {
  double t = 0;
  final waves = <(double, double)>[]; // (starttijd, kracht)
  final seeds = List.generate(4000, (i) => math.Random(i).nextDouble() * 6.283);
  void wave(double power) => waves.add((t, power));
}

class _FieldPainter extends CustomPainter {
  final _Field f;
  _FieldPainter(this.f);

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 28.0;
    final t = f.t;
    f.waves.removeWhere((w) => t - w.$1 > 1.6);
    final cols = (size.width / cell).ceil() + 1, rows = (size.height / cell).ceil() + 3;
    final drift = (t * 14) % cell;
    final ox = (size.width - (cols - 1) * cell) / 2, oy = (size.height - (rows - 1) * cell) / 2 - drift + cell;
    final center = Offset(size.width / 2, size.height / 2 - 20);
    final blue = Paint(), cyan = Paint();
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final i = (y * cols + x) % f.seeds.length;
        final px = ox + x * cell + math.sin(t * .8 + f.seeds[i]) * 2, py = oy + y * cell;
        var a = .05 + .035 * math.sin(t * 1.5 + f.seeds[i]);
        var boost = 0.0;
        for (final w in f.waves) {
          final age = t - w.$1;
          if (age < 0) continue;
          final d = (Offset(px, py) - center).distance;
          final band = (d - age * 900) / 70;
          boost += math.exp(-band * band) * w.$2 * math.max(0, 1 - age / 1.6);
        }
        a += boost;
        if (a < .01) continue;
        final p = boost > .08 ? (cyan..color = Color.fromRGBO(34, 211, 238, math.min(a, .9))) : (blue..color = Color.fromRGBO(59, 130, 246, a.clamp(0.0, 1.0)));
        canvas.drawCircle(Offset(px, py), 2.4 + boost * 2.6, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FieldPainter o) => true;
}
