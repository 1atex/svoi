part of 'main.dart';

class _SpatialSpring extends Curve {
  const _SpatialSpring();
  static final _simulation = SpringSimulation(
    SpringDescription.withDampingRatio(mass: 1, stiffness: 520, ratio: .7),
    0,
    1,
    0,
  );
  @override
  double transformInternal(double t) => _simulation.x(t * .42);
}

const _spatialSpring = _SpatialSpring();

Duration _motion(BuildContext context, {int ms = 420}) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

class ExpressiveEmblem extends StatelessWidget {
  const ExpressiveEmblem({
    super.key,
    required this.child,
    required this.color,
    this.size = 48,
    this.active = false,
  });
  final Widget child;
  final Color color;
  final double size;
  final bool active;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: active ? 1.0 : 0.0),
      duration: _motion(context),
      curve: _spatialSpring,
      child: Center(child: child),
      builder: (context, t, content) =>
          CustomPaint(painter: _EmblemPainter(color, t), child: content),
    ),
  );
}

class _EmblemPainter extends CustomPainter {
  const _EmblemPainter(this.color, this.t);
  final Color color;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final path = Path();
    for (var i = 0; i < 120; i++) {
      final a = math.pi * 2 * i / 120;
      final v = a + t * .35;
      final length =
          r * (.94 + .043 * ((1 - t) * math.cos(6 * v) + t * math.cos(12 * v)));
      final x = r + math.cos(a) * length, y = r + math.sin(a) * length;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_EmblemPainter old) => old.color != color || old.t != t;
}

class _PageEntrance extends StatelessWidget {
  const _PageEntrance({required this.page, required this.child});
  final int page;
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    key: ValueKey(page),
    tween: Tween(begin: 0, end: 1),
    duration: isExpressive(context) ? _motion(context, ms: 320) : Duration.zero,
    child: child,
    builder: (context, t, child) => Transform.translate(
      offset: Offset(0, 12 * (1 - _spatialSpring.transform(t))),
      child: Opacity(
        opacity: .35 + .65 * Curves.easeOutCubic.transform(t),
        child: child,
      ),
    ),
  );
}
