import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:just_audio/just_audio.dart';

// ---------------------------------------------------------------------------
// PIXELTUNE v1  (a Sollidd app)
// Pixel crew that falls to the dance line when you hit play, dances in time
// with the beat, and gets punched back up when you hit pause.
// ---------------------------------------------------------------------------

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PixeltuneApp());
}

class PixeltuneApp extends StatelessWidget {
  const PixeltuneApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pixeltune',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const PlayerScreen(),
    );
  }
}

// ---------------------------------------------------------------------------
// DEMO BEAT: builds a simple drum loop as a WAV file so we can test the
// dancing without needing any song files. Real songs come in the next step.
// ---------------------------------------------------------------------------

Uint8List buildBeatWav(int bpm) {
  const sampleRate = 22050;
  const bars = 8;
  final beatSamples = (sampleRate * 60 / bpm).round();
  final totalBeats = bars * 4;
  final total = beatSamples * totalBeats;
  final out = List<double>.filled(total, 0.0);
  final rnd = math.Random(7);

  for (var b = 0; b < totalBeats; b++) {
    final start = b * beatSamples;

    // Kick drum on every beat
    var phase = 0.0;
    final kickLen = (sampleRate * 0.25).round();
    for (var i = 0; i < kickLen && start + i < total; i++) {
      final t = i / sampleRate;
      final freq = 48 + 120 * math.exp(-t * 30);
      phase += 2 * math.pi * freq / sampleRate;
      out[start + i] += math.sin(phase) * math.exp(-t * 12) * 0.9;
    }

    // Snare on beats 2 and 4
    if (b % 4 == 1 || b % 4 == 3) {
      final len = (sampleRate * 0.15).round();
      for (var i = 0; i < len && start + i < total; i++) {
        final t = i / sampleRate;
        out[start + i] += (rnd.nextDouble() * 2 - 1) * math.exp(-t * 28) * 0.5;
      }
    }

    // Hi-hat on the off-beat
    final hatStart = start + beatSamples ~/ 2;
    final hatLen = (sampleRate * 0.05).round();
    for (var i = 0; i < hatLen && hatStart + i < total; i++) {
      final t = i / sampleRate;
      out[hatStart + i] +=
          (rnd.nextDouble() * 2 - 1) * math.exp(-t * 90) * 0.25;
    }
  }

  final data = ByteData(44 + total * 2);
  void tag(int offset, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(offset + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  data.setUint32(4, 36 + total * 2, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little); // PCM
  data.setUint16(22, 1, Endian.little); // mono
  data.setUint32(24, sampleRate, Endian.little);
  data.setUint32(28, sampleRate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  data.setUint32(40, total * 2, Endian.little);
  for (var i = 0; i < total; i++) {
    final v = math.max(-1.0, math.min(1.0, out[i]));
    data.setInt16(44 + i * 2, (v * 32767).round(), Endian.little);
  }
  return data.buffer.asUint8List();
}

// ---------------------------------------------------------------------------
// CREW + DANCE MOVES
// ---------------------------------------------------------------------------

enum Crew { darkslide, beatbreaka, djDanny }

/// How a character's body is posed at one moment. Units are sprite "pixels".
class Pose {
  const Pose({
    this.dx = 0,
    this.dy = 0,
    this.armL = 0,
    this.armR = 0,
    this.tilt = 0,
  });

  final double dx; // sideways shift
  final double dy; // up (negative) / down (positive)
  final double armL; // left arm up (negative) / down (positive)
  final double armR; // right arm up (negative) / down (positive)
  final double tilt; // lean in radians
}

/// Each crew member gets their own move. [beats] counts beats since the
/// song started (it keeps going up: 0.0, 0.5, 1.0, 1.5 ...).
Pose dancePose(Crew crew, double beats) {
  final idx = beats.floor();
  final phase = beats - idx;
  final even = idx.isEven;

  switch (crew) {
    case Crew.darkslide:
      // Bouncy hop, arms pump up on alternating beats
      final hop = math.sin(phase * math.pi); // 0 -> 1 -> 0 every beat
      return Pose(
        dy: -hop * 2.6,
        armL: even ? -4 * hop : 1,
        armR: even ? 1 : -4 * hop,
        tilt: even ? -0.04 : 0.04,
      );
    case Crew.beatbreaka:
      // Hard head-nod hit on the beat, shoulder lean, one arm pumping
      final hit = math.pow(1 - phase, 3).toDouble(); // 1 on the beat, fades out
      return Pose(
        dy: -(1 - hit) * 0.9,
        dx: even ? -0.5 : 0.5,
        tilt: even ? -0.06 : 0.06,
        armL: 1,
        armR: -3 * hit,
      );
    case Crew.djDanny:
      // Smooth chill sway over two beats, one hand up on the headphones
      final sway = math.sin(beats / 2 * 2 * math.pi);
      final bob = math.sin(phase * 2 * math.pi).abs();
      return Pose(
        dx: sway * 1.3,
        dy: -bob * 0.6,
        tilt: sway * 0.06,
        armL: -5 + bob,
        armR: 0,
      );
  }
}

// ---------------------------------------------------------------------------
// PIXEL SPRITES (drawn from rectangles, so no image files needed yet)
// Grid: 14 wide x 22 tall. These are placeholders to test the feel.
// ---------------------------------------------------------------------------

typedef RectFn = void Function(double x, double y, double w, double h, Color c);

class SpritePainter extends CustomPainter {
  SpritePainter(this.crew, this.pose, {this.punching = false});

  final Crew crew;
  final Pose pose;
  final bool punching;

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 14;
    final paint = Paint()..isAntiAlias = false;

    void r(double x, double y, double w, double h, Color c) {
      paint.color = c;
      canvas.drawRect(Rect.fromLTWH(x * u, y * u, w * u, h * u), paint);
    }

    canvas.save();
    // Pivot at the feet so leaning looks natural
    canvas.translate(size.width / 2 + pose.dx * u, size.height + pose.dy * u);
    canvas.rotate(pose.tilt);
    canvas.translate(-size.width / 2, -size.height);

    switch (crew) {
      case Crew.darkslide:
        _darkslide(r);
        break;
      case Crew.beatbreaka:
        _beatbreaka(r);
        break;
      case Crew.djDanny:
        _djDanny(r);
        break;
    }

    canvas.restore();
  }

  void _body(
    RectFn r, {
    required Color skin,
    required Color shirt,
    required Color shirtShade,
    required Color pants,
    required Color pantsShade,
    required Color shoes,
  }) {
    // legs (baggy)
    r(3, 14, 4, 5.5, pants);
    r(7, 14, 4, 5.5, pants);
    r(6.4, 14, 0.6, 5.5, pantsShade);
    r(10, 14, 1, 5.5, pantsShade);
    // shoes
    r(2.5, 19.5, 4.5, 2.5, shoes);
    r(7, 19.5, 4.5, 2.5, shoes);
    // torso
    r(3.5, 8, 7, 6.2, shirt);
    r(9.5, 8, 1, 6.2, shirtShade);
    // arms: sleeve + hand
    final lY = 8.5 + pose.armL;
    final rY = 8.5 + pose.armR;
    r(1.5, lY, 2, 3.5, shirt);
    r(1.5, lY + 3.5, 2, 2, skin);
    r(10.5, rY, 2, 3.5, shirt);
    r(10.5, rY + 3.5, 2, 2, skin);
    // head + eyes
    r(4.5, 2.5, 5, 5.5, skin);
    r(5.6, 4.6, 1, 1, const Color(0xFF1A1A1A));
    r(7.9, 4.6, 1, 1, const Color(0xFF1A1A1A));
  }

  // Darkslide: skater girl. Beanie, braids, baggy cargos, board under arm.
  void _darkslide(RectFn r) {
    _body(
      r,
      skin: const Color(0xFFE2A878),
      shirt: const Color(0xFFD85A30),
      shirtShade: const Color(0xFFA8431F),
      pants: const Color(0xFF6B7A3A),
      pantsShade: const Color(0xFF55612E),
      shoes: const Color(0xFFEFEFEF),
    );
    // cargo pockets
    r(3.5, 15.5, 2, 1.8, const Color(0xFF55612E));
    r(8.5, 15.5, 2, 1.8, const Color(0xFF55612E));
    // graphic tee
    r(5.2, 9.4, 3.6, 2, const Color(0xFFF4EFE0));
    r(5.8, 10, 2.4, 0.8, const Color(0xFFD85A30));
    // beanie + braids
    r(4.2, 0.6, 5.6, 2.2, const Color(0xFF7F77DD));
    r(4.2, 2.4, 5.6, 0.8, const Color(0xFF5B54B0));
    r(3.7, 3, 0.9, 6, const Color(0xFF3A2416));
    r(9.4, 3, 0.9, 6, const Color(0xFF3A2416));
    // skateboard
    r(0, 8, 1.4, 10, const Color(0xFF8B5A2B));
    r(0, 9.5, 1.4, 0.8, const Color(0xFFAAAAAA));
    r(0, 15.5, 1.4, 0.8, const Color(0xFFAAAAAA));
  }

  // Beatbreaka: rapper. Dreads, shades, chain, jersey. Punches on pause.
  void _beatbreaka(RectFn r) {
    _body(
      r,
      skin: const Color(0xFF6B4226),
      shirt: const Color(0xFF1D9E75),
      shirtShade: const Color(0xFF157559),
      pants: const Color(0xFF2B4A7A),
      pantsShade: const Color(0xFF21395E),
      shoes: const Color(0xFFF2F2F2),
    );
    // jersey trim + stripe
    r(3.5, 8, 7, 0.6, Colors.white);
    r(6.3, 10.5, 0.6, 3, Colors.white);
    // punching arm (long, fist at the floor)
    if (punching) {
      r(10.5, 11, 2, 8.5, const Color(0xFF6B4226));
      r(10.2, 19.5, 2.6, 2.5, const Color(0xFF6B4226));
    }
    // dreads
    const dread = Color(0xFF1A1A1A);
    r(4.2, 1, 5.6, 2.2, dread);
    r(3.6, 2.5, 1, 5.5, dread);
    r(9.4, 2.5, 1, 5.5, dread);
    r(4.3, 3.2, 0.8, 3, dread);
    r(8.9, 3.2, 0.8, 3, dread);
    // shades
    r(4.6, 4.2, 4.8, 1.4, const Color(0xFF0A0A0A));
    r(5.0, 4.4, 0.8, 0.4, const Color(0xFF8FB8FF));
    // gold chain + pendant
    const gold = Color(0xFFE6B422);
    r(5.2, 8.2, 3.6, 0.7, gold);
    r(6.5, 9, 1, 1.2, gold);
  }

  // DJ Danny: chill hipster. Messy hair, beard, flannel, headphones on neck.
  void _djDanny(RectFn r) {
    _body(
      r,
      skin: const Color(0xFFF0CFB0),
      shirt: const Color(0xFFB03A2E),
      shirtShade: const Color(0xFF8A2A21),
      pants: const Color(0xFF3B5B8C),
      pantsShade: const Color(0xFF2E4770),
      shoes: const Color(0xFFD2C3A3),
    );
    // flannel lines
    const line = Color(0xFF111111);
    r(3.5, 10, 7, 0.5, line);
    r(3.5, 12, 7, 0.5, line);
    r(6.6, 8, 0.5, 6.2, line);
    // hair + beard
    const hair = Color(0xFF8B6B4A);
    r(4.2, 1.2, 5.6, 2.2, hair);
    r(3.9, 2.5, 0.8, 2.5, hair);
    r(5.2, 6.4, 3.6, 1.6, hair);
    // round-ish glasses
    r(5.0, 4.3, 1.8, 1.4, const Color(0xFF222222));
    r(7.2, 4.3, 1.8, 1.4, const Color(0xFF222222));
    r(5.3, 4.6, 1.2, 0.8, const Color(0xFFBFD8E8));
    r(7.5, 4.6, 1.2, 0.8, const Color(0xFFBFD8E8));
    // headphones around the neck
    r(4.4, 8, 5.2, 0.8, const Color(0xFF222222));
    r(3.6, 8.4, 1.8, 2.2, const Color(0xFFE6B422));
    r(8.6, 8.4, 1.8, 2.2, const Color(0xFFE6B422));
  }

  @override
  bool shouldRepaint(covariant SpritePainter old) => true;
}

// ---------------------------------------------------------------------------
// PLAYER SCREEN
// ---------------------------------------------------------------------------

class _Spec {
  const _Spec(this.crew, this.x, this.startY, this.from, this.to);

  final Crew crew;
  final double x; // center x on the stage
  final double startY; // resting spot before play
  final double from; // when (0-1 of the fall animation) this one starts falling
  final double to; // when it lands
}

class _TempoPreset {
  const _TempoPreset(this.label, this.bpm);

  final String label;
  final int bpm;
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with TickerProviderStateMixin {
  static const _presets = [
    _TempoPreset('Slow', 70),
    _TempoPreset('Chill', 95),
    _TempoPreset('Hype', 140),
  ];

  final AudioPlayer _player = AudioPlayer();

  late final AnimationController _fall = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  late final Ticker _ticker;
  final ValueNotifier<double> _beats = ValueNotifier<double>(0);

  late Future<void> _loading;
  bool _playing = false;
  bool _punching = false;
  int _bpm = 95;
  int _token = 0; // lets a newer tap cancel an older pending animation
  String? _error;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _loading = _loadBeat(_bpm);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _fall.dispose();
    _spin.dispose();
    _shake.dispose();
    _beats.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _loadBeat(int bpm) async {
    try {
      final bytes = buildBeatWav(bpm);
      final file = File('${Directory.systemTemp.path}/pixeltune_demo_$bpm.wav');
      await file.writeAsBytes(bytes, flush: true);
      await _player.setFilePath(file.path);
      await _player.setLoopMode(LoopMode.one);
      if (mounted) setState(() => _error = null);
    } catch (e) {
      debugPrint('Beat load failed: $e');
      if (mounted) setState(() => _error = 'Could not load the demo beat: $e');
    }
  }

  // Runs every frame while playing: turns audio position into "beats".
  void _onTick(Duration elapsed) {
    final seconds = _player.position.inMicroseconds / 1e6;
    _beats.value = seconds * _bpm / 60.0;
  }

  Future<void> _setTempo(int bpm) async {
    if (bpm == _bpm) return;
    setState(() => _bpm = bpm);
    _loading = _loadBeat(bpm);
    await _loading;
    if (_playing && mounted) _player.play();
  }

  void _toggle() {
    if (_playing) {
      _pause();
    } else {
      _play();
    }
  }

  // PLAY: DJ Danny spins the button, then everybody drops to the dance line.
  Future<void> _play() async {
    final token = ++_token;
    setState(() {
      _playing = true;
      _punching = false;
    });
    if (_fall.value < 1.0) _spin.forward(from: 0);
    _fall.forward();
    if (!_ticker.isActive) _ticker.start();
    await _loading;
    if (token != _token) return;
    _player.play();
  }

  // PAUSE: Beatbreaka punches the dance line, then the crew jumps back up.
  Future<void> _pause() async {
    final token = ++_token;
    _player.pause();
    if (_ticker.isActive) _ticker.stop();
    setState(() {
      _playing = false;
      _punching = true;
    });
    _shake.forward(from: 0);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted || token != _token) return;
    setState(() => _punching = false);
    _fall.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, c) => _buildStage(c.maxWidth, c.maxHeight),
              ),
            ),
            _buildControls(),
          ],
        ),
      ),
    );
  }

  Widget _buildStage(double w, double h) {
    const sw = 66.0;
    const sh = sw * 22 / 14;
    const buttonSize = 64.0;
    final lineY = h * 0.80;
    final buttonCy = h * 0.40;
    final endY = lineY - sh;

    final specs = <_Spec>[
      _Spec(Crew.beatbreaka, w * 0.78, h * 0.04, 0.00, 0.50), // top
      _Spec(Crew.darkslide, w * 0.22, h * 0.22, 0.10, 0.60), // middle
      _Spec(Crew.djDanny, w * 0.50, buttonCy - sh * 0.55, 0.35, 0.85), // behind button
    ];

    return AnimatedBuilder(
      animation: Listenable.merge([_fall, _spin, _shake, _beats]),
      builder: (context, _) {
        final v = _fall.value;
        final reversing = _fall.status == AnimationStatus.reverse;
        final beats = _beats.value;
        final shakeX = math.sin(_shake.value * 40) * 6 * (1 - _shake.value);

        final sprites = <Widget>[];
        for (final s in specs) {
          var t = ((v - s.from) / (s.to - s.from)).clamp(0.0, 1.0).toDouble();
          final Curve curve = reversing ? Curves.easeInCubic : Curves.bounceOut;
          t = curve.transform(t);
          final y = _lerp(s.startY, endY, t);

          final landed = v >= s.to && _playing;
          var pose = const Pose();
          var punching = false;
          if (_punching && s.crew == Crew.beatbreaka) {
            pose = const Pose(tilt: 0.09);
            punching = true;
          } else if (landed) {
            pose = dancePose(s.crew, beats);
          }

          sprites.add(
            Positioned(
              left: s.x - sw / 2,
              top: y,
              width: sw,
              height: sh,
              child: CustomPaint(
                painter: SpritePainter(s.crew, pose, punching: punching),
              ),
            ),
          );
        }

        return Transform.translate(
          offset: Offset(shakeX, 0),
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF1A1033), Color(0xFF050509)],
              ),
            ),
            child: Stack(
              children: [
                const Positioned(
                  left: 16,
                  top: 12,
                  child: Text(
                    'PIXELTUNE',
                    style: TextStyle(
                      color: Colors.white54,
                      letterSpacing: 4,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                // the dance line
                Positioned(
                  left: 0,
                  right: 0,
                  top: lineY,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 100),
                    height: _punching ? 8 : 4,
                    color: _punching
                        ? const Color(0xFFFFC83D)
                        : Colors.white24,
                  ),
                ),
                ...sprites,
                // play / pause button (drawn after the crew so it covers Danny)
                Positioned(
                  left: w / 2 - buttonSize / 2,
                  top: buttonCy - buttonSize / 2,
                  width: buttonSize,
                  height: buttonSize,
                  child: GestureDetector(
                    onTap: _toggle,
                    child: Transform.rotate(
                      angle: Curves.easeInOut.transform(_spin.value) *
                          2 *
                          math.pi,
                      child: Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF7F77DD),
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                        child: Icon(
                          _playing ? Icons.pause : Icons.play_arrow,
                          size: 34,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildControls() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      color: const Color(0xFF0B0B12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Demo beat - $_bpm BPM',
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final p in _presets)
                ChoiceChip(
                  label: Text('${p.label} ${p.bpm}'),
                  selected: _bpm == p.bpm,
                  onSelected: (_) => _setTempo(p.bpm),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _error ?? 'Your own songs are the next step.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _error == null ? Colors.white38 : Colors.redAccent,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
