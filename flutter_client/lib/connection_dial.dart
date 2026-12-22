part of 'main.dart';

Duration connectionMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : const Duration(milliseconds: 180);

class ConnectionDial extends StatefulWidget {
  const ConnectionDial({
    super.key,
    required this.running,
    required this.verified,
    required this.busy,
    required this.onPressed,
    required this.hint,
    this.startedAt,
    this.foreground = true,
    this.activeLabel,
    this.busyLabel,
    this.showElapsed = true,
    this.activeTone,
  });
  final String? activeLabel, busyLabel;
  final bool showElapsed;
  final Color? activeTone;
  final DateTime? startedAt;
  final bool foreground;
  final bool running, verified, busy;
  final VoidCallback? onPressed;
  final String hint;
  @override
  State<ConnectionDial> createState() => _ConnectionDialState();
}

class _ConnectionDialState extends State<ConnectionDial> {
  bool hovered = false, pressed = false, focused = false;
  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final enabled = widget.onPressed != null;
    final tone = p.accent;
    final active = widget.running;
    final duration = connectionMotion(context);
    final expressive = isExpressive(context);
    final radius = BorderRadius.circular(64);
    if (p.halloween) {
      return SizedBox(
        width: 188,
        height: 188,
        child: FittedBox(
          child: ConnectionOrbit(
            running: widget.running,
            verified: widget.verified,
            busy: widget.busy,
            onPressed: widget.onPressed,
            hint: widget.hint,
          ),
        ),
      );
    }
    if (expressive) {
      return _ExpressivePower(
        dial: widget,
        hovered: hovered,
        pressed: pressed,
        focused: focused,
        onHover: (v) => setState(() => hovered = v),
        onPress: (v) => setState(() => pressed = v),
        onFocus: (v) => setState(() => focused = v),
      );
    }
    return SizedBox(
      width: 188,
      height: 188,
      child: Stack(
        alignment: Alignment.center,
        children: [
          IgnorePointer(
            child: AnimatedContainer(
              duration: duration,
              width: 188,
              height: 188,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    tone.withValues(alpha: active ? .16 : .07),
                    tone.withValues(alpha: 0),
                  ],
                  stops: const [.4, 1],
                ),
              ),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: active ? 1 : 0),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 650),
                curve: Curves.easeOutCubic,
                builder: (context, progress, _) => CustomPaint(
                  painter: _ConnectionDialTrack(
                    tone: tone,
                    edge: p.edge,
                    progress: progress,
                    highlighted: hovered || focused,
                  ),
                ),
              ),
            ),
          ),
          if (widget.busy)
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(17),
                child: MediaQuery.disableAnimationsOf(context)
                    ? const SizedBox.shrink()
                    : CircularProgressIndicator(strokeWidth: 2, color: tone),
              ),
            ),
          Tooltip(
            message: widget.hint,
            child: AnimatedScale(
              duration: duration,
              curve: Curves.easeOutCubic,
              scale: pressed && enabled
                  ? .96
                  : hovered && enabled
                  ? 1.025
                  : 1,
              child: AnimatedContainer(
                curve: Curves.easeOutCubic,
                duration: duration,
                width: 128,
                height: 128,
                decoration: BoxDecoration(
                  borderRadius: radius,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: active
                        ? [Color.lerp(p.raised, tone, .28)!, p.surface]
                        : [
                            Color.lerp(p.raised, tone, hovered ? .25 : .12)!,
                            p.surface,
                          ],
                  ),
                  border: Border.all(
                    color: focused
                        ? p.ink
                        : tone.withValues(
                            alpha: enabled || widget.busy ? .8 : .25,
                          ),
                    width: focused ? 2 : 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: tone.withValues(
                        alpha: active
                            ? .16
                            : hovered
                            ? .12
                            : .035,
                      ),
                      blurRadius: 36,
                      spreadRadius: active ? 4 : 0,
                    ),
                  ],
                ),
                child: Listener(
                  onPointerDown: enabled
                      ? (_) => setState(() => pressed = true)
                      : null,
                  onPointerUp: (_) => setState(() => pressed = false),
                  onPointerCancel: (_) => setState(() => pressed = false),
                  child: TextButton(
                    key: const ValueKey('connection-power'),
                    onPressed: widget.onPressed,
                    onHover: (value) => setState(() => hovered = value),
                    onFocusChange: (value) => setState(() => focused = value),
                    style: TextButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: radius),
                      padding: EdgeInsets.zero,
                      backgroundColor: Colors.transparent,
                      disabledBackgroundColor: Colors.transparent,
                      overlayColor: tone.withValues(alpha: .1),
                    ),
                    child: Semantics(
                      label: widget.hint,
                      toggled: active,
                      child: ExcludeSemantics(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SvoiIcon(
                              widget.busy
                                  ? LucideIcons.ellipsis
                                  : LucideIcons.power,
                              size: active ? 30 : 42,
                              color: enabled || widget.busy ? tone : p.muted,
                            ),
                            if (active && !widget.busy) ...[
                              const SizedBox(height: 8),
                              Text(
                                widget.activeLabel ??
                                    (widget.verified
                                        ? 'Подключён'
                                        : 'VPN включён'),
                                style: TextStyle(fontSize: 11, color: p.ink),
                              ),
                              if (widget.showElapsed) const SizedBox(height: 3),
                              if (widget.showElapsed)
                                ConnectionElapsed(
                                  startedAt: widget.startedAt,
                                  foreground: widget.foreground,
                                ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ConnectionElapsed extends StatefulWidget {
  const ConnectionElapsed({
    super.key,
    required this.startedAt,
    required this.foreground,
    this.tone,
  });
  final Color? tone;
  final DateTime? startedAt;
  final bool foreground;
  @override
  State<ConnectionElapsed> createState() => _ConnectionElapsedState();
}

class _ConnectionElapsedState extends State<ConnectionElapsed> {
  Timer? timer;
  @override
  void initState() {
    super.initState();
    syncTimer();
  }

  @override
  void didUpdateWidget(ConnectionElapsed old) {
    super.didUpdateWidget(old);
    if (old.foreground != widget.foreground ||
        old.startedAt != widget.startedAt) {
      syncTimer();
    }
  }

  void syncTimer() {
    timer?.cancel();
    timer = widget.foreground && widget.startedAt != null
        ? Timer.periodic(const Duration(seconds: 1), (_) {
            if (mounted) setState(() {});
          })
        : null;
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = widget.startedAt == null
        ? null
        : DateTime.now()
              .difference(widget.startedAt!)
              .inSeconds
              .clamp(0, 999999999);
    String pad(int n) => n.toString().padLeft(2, '0');
    return Text(
      seconds == null
          ? '—:—:—'
          : '${pad(seconds ~/ 3600)}:${pad(seconds ~/ 60 % 60)}:${pad(seconds % 60)}',
      style: TextStyle(
        fontSize: widget.tone == null ? 12 : 16,
        fontWeight: widget.tone == null ? null : FontWeight.w700,
        color: widget.tone ?? appColors(context).accent,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

class _ConnectionDialTrack extends CustomPainter {
  const _ConnectionDialTrack({
    required this.tone,
    required this.edge,
    required this.progress,
    required this.highlighted,
  });
  final Color tone, edge;
  final double progress;
  final bool highlighted;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(
      center,
      radius - 18,
      paint..color = tone.withValues(alpha: .16 + .24 * progress),
    );
    if (progress > 0) {
      final ring = Rect.fromCircle(center: center, radius: radius - 18);
      canvas.drawArc(
        ring,
        -1.5707963267948966,
        6.283185307179586 * progress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.5
          ..shader = SweepGradient(
            startAngle: -1.5707963267948966,
            endAngle: 4.71238898038469,
            colors: [
              tone.withValues(alpha: .25),
              tone,
              tone.withValues(alpha: .65),
            ],
          ).createShader(ring),
      );
    }
    canvas.save();
    canvas.translate(center.dx, center.dy);
    for (var i = 0; i < 60; i++) {
      paint
        ..strokeWidth = i % 5 == 0 ? 2 : 1
        ..color = i % 5 == 0
            ? tone.withValues(
                alpha: progress > i / 60 || highlighted ? .9 : .25,
              )
            : edge;
      canvas.drawLine(
        Offset(0, -radius + 2),
        Offset(0, -radius + (i % 5 == 0 ? 11 : 7)),
        paint,
      );
      canvas.rotate(6.283185307179586 / 60);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ConnectionDialTrack old) =>
      old.tone != tone ||
      old.edge != edge ||
      old.progress != progress ||
      old.highlighted != highlighted;
}

class _ExpressivePower extends StatelessWidget {
  const _ExpressivePower({
    required this.dial,
    required this.hovered,
    required this.pressed,
    required this.focused,
    required this.onHover,
    required this.onPress,
    required this.onFocus,
  });
  final ConnectionDial dial;
  final bool hovered, pressed, focused;
  final ValueChanged<bool> onHover, onPress, onFocus;

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final enabled = dial.onPressed != null;
    final running = dial.running && !dial.busy;
    final disabled = !enabled && !dial.busy && !running;
    final engaged = running || dial.busy;
    final accent = disabled
        ? p.muted
        : running
        ? dial.activeTone ?? p.accent
        : p.accent;
    final contentColor = disabled || engaged ? accent : p.onAccent;
    final label = dial.busy
        ? dial.busyLabel
        : running
        ? dial.activeLabel ?? (dial.verified ? 'Подключён' : 'VPN включён')
        : null;
    final animate = dial.foreground && !MediaQuery.disableAnimationsOf(context);
    final spatial = animate ? const Duration(milliseconds: 420) : Duration.zero;
    final effects = animate ? const Duration(milliseconds: 210) : Duration.zero;
    return SizedBox.square(
      dimension: 188,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                duration: spatial,
                curve: _spatialSpring,
                tween: Tween(end: engaged ? 1.0 : 0.0),
                builder: (context, shape, _) => TweenAnimationBuilder<Color?>(
                  duration: effects,
                  curve: Curves.easeOutCubic,
                  tween: ColorTween(end: accent),
                  builder: (context, color, _) => TweenAnimationBuilder<double>(
                    duration: spatial,
                    curve: _spatialSpring,
                    tween: Tween(
                      end: !enabled
                          ? 0.0
                          : pressed
                          ? -1.0
                          : hovered
                          ? 1.0
                          : 0.0,
                    ),
                    builder: (context, hover, _) => CustomPaint(
                      painter: _PowerShape(
                        progress: shape,
                        hover: hover,
                        tone: color!,
                        background: p.canvas,
                        disabled: disabled,
                        focus: focused,
                        busy: dial.busy,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (dial.busy)
            Positioned.fill(
              child: IgnorePointer(
                child: _ConnectionSweep(tone: accent, animate: animate),
              ),
            ),
          Tooltip(
            message: dial.hint,
            child: Listener(
              onPointerDown: enabled ? (_) => onPress(true) : null,
              onPointerUp: (_) => onPress(false),
              onPointerCancel: (_) => onPress(false),
              child: SizedBox.square(
                dimension: 144,
                child: TextButton(
                  key: const ValueKey('connection-power'),
                  onPressed: dial.onPressed,
                  onHover: onHover,
                  onFocusChange: onFocus,
                  style: TextButton.styleFrom(
                    shape: const CircleBorder(),
                    padding: EdgeInsets.zero,
                    backgroundColor: Colors.transparent,
                    overlayColor: Colors.transparent,
                  ),
                  child: Semantics(
                    label: dial.hint,
                    toggled: dial.running,
                    child: ExcludeSemantics(
                      child: AnimatedScale(
                        duration: spatial,
                        curve: _spatialSpring,
                        scale: !animate || !enabled
                            ? 1
                            : pressed
                            ? .97
                            : hovered
                            ? 1.04
                            : 1,
                        child: _PowerFace(
                          dial: dial,
                          label: label,
                          iconColor: contentColor,
                          duration: effects,
                          spatial: spatial,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PowerFace extends StatelessWidget {
  const _PowerFace({
    required this.dial,
    required this.label,
    required this.iconColor,
    required this.duration,
    required this.spatial,
  });

  final ConnectionDial dial;
  final String? label;
  final Color iconColor;
  final Duration duration, spatial;

  @override
  Widget build(BuildContext context) {
    final timer = dial.running && !dial.busy && dial.showElapsed;
    final offset = label == null
        ? 0.0
        : timer
        ? -.54
        : -.3;
    return SizedBox.square(
      dimension: 132,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedSlide(
            offset: Offset(0, offset),
            duration: duration,
            curve: Curves.easeOutCubic,
            child: AnimatedScale(
              duration: spatial,
              curve: _spatialSpring,
              scale: timer
                  ? .63
                  : dial.busy
                  ? .78
                  : label != null
                  ? .68
                  : 1,
              child: TweenAnimationBuilder<Color?>(
                duration: duration,
                curve: Curves.easeOutCubic,
                tween: ColorTween(end: iconColor),
                builder: (context, color, _) =>
                    SvoiIcon(LucideIcons.power, size: 50, color: color),
              ),
            ),
          ),
          if (label != null)
            Padding(
              padding: EdgeInsets.only(top: timer ? 40 : 32),
              child: TweenAnimationBuilder<double>(
                key: ValueKey(dial.busy),
                duration: duration,
                curve: Curves.easeOutCubic,
                tween: Tween(begin: 0, end: 1),
                builder: (context, t, child) => Opacity(
                  opacity: t,
                  child: Transform.translate(
                    offset: Offset(0, (1 - t) * 5),
                    child: child,
                  ),
                ),
                child: SizedBox(
                  width: 122,
                  height: timer ? 48 : 25,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label!,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          style: TextStyle(
                            color: appColors(context).ink,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            height: 1.15,
                          ),
                        ),
                        if (timer) ...[
                          const SizedBox(height: 3),
                          ConnectionElapsed(
                            startedAt: dial.startedAt,
                            foreground: dial.foreground,
                            tone: iconColor,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ConnectionSweep extends StatefulWidget {
  const _ConnectionSweep({required this.tone, required this.animate});
  final Color tone;
  final bool animate;

  @override
  State<_ConnectionSweep> createState() => _ConnectionSweepState();
}

class _ConnectionSweepState extends State<_ConnectionSweep>
    with SingleTickerProviderStateMixin {
  late final AnimationController spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  void sync() {
    if (widget.animate && TickerMode.valuesOf(context).enabled) {
      if (!spin.isAnimating) spin.repeat();
    } else {
      spin.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void didUpdateWidget(_ConnectionSweep old) {
    super.didUpdateWidget(old);
    sync();
  }

  @override
  void dispose() {
    spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: spin,
    key: const ValueKey('vpn-connection-sweep'),
    child: RepaintBoundary(
      child: CustomPaint(painter: _SweepPainter(widget.tone)),
    ),
  );
}

class _SweepPainter extends CustomPainter {
  const _SweepPainter(this.tone);
  final Color tone;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 5;
    final ring = Rect.fromCircle(center: center, radius: radius);
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-math.pi / 4);
    canvas.translate(-center.dx, -center.dy);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..shader = SweepGradient(
          colors: [
            tone.withValues(alpha: 0),
            tone.withValues(alpha: .22),
            tone,
          ],
          stops: const [.42, .73, 1],
        ).createShader(ring),
    );
    final tip = center + Offset(radius, 0);
    canvas.drawCircle(tip, 5, Paint()..color = tone.withValues(alpha: .19));
    canvas.drawCircle(tip, 3, Paint()..color = tone);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SweepPainter old) => tone != old.tone;
}

class _PowerShape extends CustomPainter {
  const _PowerShape({
    required this.tone,
    required this.background,
    required this.progress,
    required this.hover,
    required this.focus,
    required this.disabled,
    required this.busy,
  });
  final Color tone, background;
  final double progress, hover;
  final bool focus, disabled, busy;

  Path contour(double radius, double depth, double phase) {
    final path = Path();
    const count = 10;
    final step = math.pi * 2 / count;
    Offset point(double angle, double r) =>
        Offset(math.cos(angle) * r, math.sin(angle) * r);
    for (int i = 0; i < count; i++) {
      final a = phase + step * i;
      final peak = point(a, radius);
      if (i == 0) {
        path.moveTo(peak.dx, peak.dy);
      }
      for (int half = 0; half < 2; half++) {
        final f = a + step * half / 2;
        final t = f + step / 2;
        final r1 = half == 0 ? radius : radius - depth;
        final r2 = half == 0 ? radius - depth : radius;
        final bend = 4 / 3 * math.tan(step / 8);
        final c1 =
            point(f, r1) +
            point(f + math.pi / 2, r1 * bend * (half == 0 ? 1.3 : .7));
        final c2 =
            point(t, r2) -
            point(t + math.pi / 2, r2 * bend * (half == 0 ? .7 : 1.3));
        final end = point(t, r2);
        path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, end.dx, end.dy);
      }
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.clamp(0.0, 1.0);
    final r = 79 + hover * 3 + progress;
    final d = (1 - progress) * (7 + hover * 2);
    final a = -math.pi / 2 + progress * .5 + hover * .105;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    final fill = Color.lerp(
      disabled
          ? Color.alphaBlend(tone.withValues(alpha: .17), background)
          : tone,
      Color.alphaBlend(tone.withValues(alpha: .09), background),
      t,
    )!;
    final inside = contour(r, d, a);
    canvas.drawPath(inside, Paint()..color = fill);
    if (busy) {
      canvas.drawCircle(
        Offset.zero,
        89,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = tone.withValues(alpha: .2),
      );
    } else {
      canvas.drawPath(
        contour(r + 9, d * 1.1, a),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = focus ? 2.5 : 1.5
          ..color = tone.withValues(
            alpha: focus ? 1 : .32 + .13 * hover + .1 * t,
          ),
      );
    }
    if (t > 0) {
      canvas.drawPath(
        inside,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (busy ? 1.5 : 3.5) * t
          ..color = tone.withValues(alpha: busy ? .38 * t : t),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PowerShape old) =>
      tone != old.tone ||
      progress != old.progress ||
      hover != old.hover ||
      disabled != old.disabled ||
      focus != old.focus ||
      busy != old.busy ||
      background != old.background;
}
