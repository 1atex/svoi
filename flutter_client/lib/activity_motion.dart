part of 'main.dart';

class SubscriptionRefreshButton extends StatefulWidget {
  const SubscriptionRefreshButton({
    super.key,
    required this.name,
    required this.busy,
    required this.failed,
    this.onRefresh,
    this.onCancel,
  });
  final String name;
  final bool busy, failed;
  final VoidCallback? onRefresh, onCancel;
  @override
  State<SubscriptionRefreshButton> createState() =>
      _SubscriptionRefreshButtonState();
}

class _SubscriptionRefreshButtonState extends State<SubscriptionRefreshButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  Timer? reset;
  bool done = false, cancelled = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  void sync() {
    if (widget.busy &&
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context)) {
      if (!spin.isAnimating) spin.repeat();
    } else {
      spin.stop();
    }
  }

  @override
  void didUpdateWidget(SubscriptionRefreshButton old) {
    super.didUpdateWidget(old);
    if (!old.busy && widget.busy) {
      reset?.cancel();
      done = false;
      cancelled = false;
    } else if (old.busy && !widget.busy) {
      done = !widget.failed && !cancelled;
      if (done) {
        reset = Timer(const Duration(milliseconds: 1800), () {
          if (mounted) setState(() => done = false);
        });
      }
    }
    if (widget.failed) done = false;
    sync();
  }

  @override
  void dispose() {
    reset?.cancel();
    spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    return IconButton(
      tooltip: widget.busy
          ? 'Остановить обновление ${widget.name}'
          : done
          ? '${widget.name} обновлена'
          : 'Обновить ${widget.name}',
      onPressed: widget.busy
          ? widget.onCancel == null
                ? null
                : () {
                    cancelled = true;
                    widget.onCancel!();
                  }
          : widget.onRefresh,
      icon: RepaintBoundary(
        child: SizedBox(
          width: 22,
          height: 22,
          child: AnimatedSwitcher(
            duration: connectionMotion(context),
            transitionBuilder: (child, animation) => ScaleTransition(
              scale: animation,
              child: FadeTransition(opacity: animation, child: child),
            ),
            child: widget.busy
                ? Stack(
                    key: const ValueKey('refresh-working'),
                    alignment: Alignment.center,
                    children: [
                      RotationTransition(
                        turns: spin,
                        child: SvoiIcon(
                          LucideIcons.refreshCw,
                          size: 22,
                          color: p.accent,
                        ),
                      ),
                      SvoiIcon(LucideIcons.square, size: 7, color: p.accent),
                    ],
                  )
                : SvoiIcon(
                    done ? LucideIcons.check : LucideIcons.refreshCw,
                    key: ValueKey(done ? 'refresh-done' : 'refresh-idle'),
                    size: done ? 20 : 16,
                    color: done ? p.accent : p.muted,
                  ),
          ),
        ),
      ),
    );
  }
}

class ConnectionArrival extends StatefulWidget {
  const ConnectionArrival({
    super.key,
    required this.running,
    required this.busy,
    required this.session,
    this.tone,
    required this.foreground,
    required this.child,
  });
  final bool running, busy, foreground;
  final DateTime? session;
  final Color? tone;
  final Widget child;
  @override
  State<ConnectionArrival> createState() => _ConnectionArrivalState();
}

class _ConnectionArrivalState extends State<ConnectionArrival>
    with SingleTickerProviderStateMixin {
  DateTime? completedSession;
  @override
  void initState() {
    super.initState();
    completedSession = widget.session;
  }

  late final AnimationController arrival = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
    value: 1,
  );
  @override
  void didUpdateWidget(ConnectionArrival old) {
    super.didUpdateWidget(old);
    if (!widget.foreground ||
        !widget.running ||
        widget.busy ||
        MediaQuery.disableAnimationsOf(context)) {
      arrival.value = 1;
    } else if (!old.running || completedSession != widget.session) {
      arrival.forward(from: 0);
    }
    if (!widget.busy) completedSession = widget.session;
  }

  @override
  void dispose() {
    arrival.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      widget.child,
      IgnorePointer(
        child: AnimatedBuilder(
          animation: arrival,
          builder: (context, _) {
            final t = arrival.value;
            if (t >= 1 || MediaQuery.disableAnimationsOf(context)) {
              return const SizedBox.shrink();
            }
            return Container(
              key: const ValueKey('connection-arrival'),
              width: 128 + 58 * Curves.easeOutCubic.transform(t),
              height: 128 + 58 * Curves.easeOutCubic.transform(t),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: (widget.tone ?? appColors(context).accent).withValues(
                    alpha: (1 - t) * .75,
                  ),
                  width: 2 - t,
                ),
              ),
            );
          },
        ),
      ),
    ],
  );
}

class SubscriptionMotion extends StatefulWidget {
  const SubscriptionMotion({
    super.key,
    required this.motion,
    required this.sourceId,
    required this.refreshing,
    required this.collapsed,
    required this.child,
  });
  final ValueListenable<({Set<String> ids, bool added})?>? motion;
  final String? sourceId;
  final bool refreshing, collapsed;
  final Widget child;
  @override
  State<SubscriptionMotion> createState() => _SubscriptionMotionState();
}

class _SubscriptionMotionState extends State<SubscriptionMotion>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 680),
    value: 1,
  );
  bool _enabled = false;
  bool _adding = false;

  @override
  void initState() {
    super.initState();
    widget.motion?.addListener(_receive);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final initial = !_enabled;
    _enabled =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (!_enabled) {
      _animation.value = 1;
    } else if (initial) {
      _receive();
    }
  }

  @override
  void didUpdateWidget(SubscriptionMotion old) {
    super.didUpdateWidget(old);
    if (widget.motion != old.motion) {
      old.motion?.removeListener(_receive);
      widget.motion?.addListener(_receive);
      _receive();
    }
  }

  void _receive() {
    final event = widget.motion?.value;
    if (!_enabled || event == null || !event.ids.contains(widget.sourceId)) {
      return;
    }
    _adding = event.added;
    _animation.forward(from: 0);
  }

  @override
  void dispose() {
    widget.motion?.removeListener(_receive);
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final expressive = isExpressive(context);
    return AnimatedBuilder(
      animation: _animation,
      child: widget.child,
      builder: (context, child) {
        final t = _animation.value;
        final eased = Curves.easeOutCubic.transform(t);
        return Transform.translate(
          offset: Offset(0, _adding ? (1 - eased) * 9 : 0),
          child: Stack(
            children: [
              child!,
              if (t < 1)
                Positioned.fill(
                  top: 4,
                  bottom: expressive && !widget.collapsed ? 2 : 4,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      key: const ValueKey('subscription-highlight'),
                      decoration: BoxDecoration(
                        borderRadius: expressive
                            ? BorderRadius.vertical(
                                top: const Radius.circular(18),
                                bottom: Radius.circular(
                                  widget.collapsed ? 18 : 5,
                                ),
                              )
                            : BorderRadius.circular(12),
                        color: p.accent.withValues(alpha: .10 * (1 - t)),
                        border: Border.all(
                          color: p.accent.withValues(alpha: .55 * (1 - t)),
                        ),
                      ),
                    ),
                  ),
                ),
              if (widget.refreshing)
                Positioned(
                  bottom: 5,
                  left: 14,
                  right: 14,
                  child: LinearProgressIndicator(
                    minHeight: 2,
                    value: _enabled ? null : 1,
                    color: p.accent,
                    backgroundColor: Colors.transparent,
                    semanticsLabel: 'Обновление подписки',
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
