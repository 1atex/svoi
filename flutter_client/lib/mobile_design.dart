part of 'main.dart';

ThemeData mobileTheme(ThemeData base) {
  final p = base.extension<SvoiColors>() ?? SvoiColors.dark;
  final input = OutlineInputBorder(
    borderRadius: BorderRadius.circular(26),
    borderSide: BorderSide.none,
  );
  return base.copyWith(
    splashFactory: InkRipple.splashFactory,
    colorScheme: base.colorScheme.copyWith(
      primaryContainer: p.selected,
      onPrimaryContainer: p.ink,
      secondary: p.accent,
      onSecondary: p.onAccent,
      secondaryContainer: p.selected,
      onSecondaryContainer: p.accent,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.raised,
      surfaceContainerLow: p.surface,
      onSurfaceVariant: p.muted,
      outlineVariant: p.edge,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 50),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: const StadiumBorder(),
        side: BorderSide(color: p.edge),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: p.raised,
      border: input,
      enabledBorder: input,
      focusedBorder: input.copyWith(
        borderSide: BorderSide(color: p.accent, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      hintStyle: TextStyle(color: p.muted),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: const StadiumBorder(),
      backgroundColor: p.raised,
      selectedColor: p.selected,
      checkmarkColor: p.accent,
      side: BorderSide.none,
      labelStyle: TextStyle(
        fontFamily: 'Roboto',
        color: p.ink,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    ),
    dialogTheme: DialogThemeData(
      elevation: 0,
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    switchTheme: SwitchThemeData(
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? p.accent : p.raised,
      ),
      thumbColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? p.onAccent : p.muted,
      ),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thickness: const WidgetStatePropertyAll(3),
      radius: const Radius.circular(4),
      thumbColor: WidgetStatePropertyAll(p.muted.withValues(alpha: .5)),
    ),
    textTheme: base.textTheme
        .apply(fontFamily: 'Roboto')
        .copyWith(
          bodyMedium: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 14,
            height: 1.45,
            color: p.ink,
          ),
          titleMedium: TextStyle(
            fontFamily: 'Roboto',
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: p.ink,
          ),
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.canvas,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleSpacing: 20,
      toolbarHeight: 64,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: p.brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
        systemNavigationBarColor: p.canvas,
        systemNavigationBarIconBrightness: p.brightness == Brightness.dark
            ? Brightness.light
            : Brightness.dark,
      ),
      titleTextStyle: TextStyle(
        fontFamily: 'Roboto',
        fontSize: 25,
        fontWeight: FontWeight.w700,
        color: p.ink,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.accent,
        textStyle: const TextStyle(
          fontFamily: 'Roboto',
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        minimumSize: const Size(48, 44),
      ),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: p.muted,
      textColor: p.ink,
      selectedColor: p.accent,
      titleTextStyle: const TextStyle(
        fontFamily: 'Roboto',
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
      subtitleTextStyle: TextStyle(
        fontFamily: 'Roboto',
        fontSize: 13,
        color: p.muted,
        height: 1.4,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 76,
      backgroundColor: p.surface,
      elevation: 0,
      indicatorShape: const StadiumBorder(),
      indicatorColor: p.selected,
      surfaceTintColor: Colors.transparent,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? p.accent : p.muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'Roboto',
          color: states.contains(WidgetState.selected) ? p.accent : p.muted,
          fontSize: 12,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w600
              : FontWeight.w400,
        ),
      ),
    ),
  );
}

class MobilePanel extends StatelessWidget {
  const MobilePanel({
    super.key,
    required this.child,
    this.hero = false,
    this.padding = const EdgeInsets.all(18),
  });
  final Widget child;
  final bool hero;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: appColors(context).surface,
      borderRadius: BorderRadius.circular(hero ? 32 : 22),
    ),
    child: child,
  );
}

class MobileConnectionCard extends StatelessWidget {
  const MobileConnectionCard({
    super.key,
    required this.c,
    required this.server,
    required this.onServer,
  });
  final SvoiController c;
  final ServerEntry server;
  final VoidCallback onServer;
  @override
  Widget build(BuildContext context) {
    final view = ConnectionView(c);
    final busy =
        c.busy.value || (view.phase.isNotEmpty && view.phase != 'checking');
    final p = appColors(context);
    final color = view.running ? p.success : p.accent;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 340);
    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        color: Color.alphaBlend(
          color.withValues(alpha: p.brightness == Brightness.dark ? .12 : .08),
          p.surface,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: _MobilePower(c: c, view: view, color: color, busy: busy),
          ),
          if (view.needsStatus && view.error.isEmpty && view.phase.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(view.title, textAlign: TextAlign.center),
            ),
          if (view.error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                view.error,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 13,
                ),
              ),
            ),
          const SizedBox(height: 16),
          Material(
            color: p.surface.withValues(alpha: .82),
            borderRadius: BorderRadius.circular(22),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 4,
              ),
              leading: CountryMark(country: server.country),
              title: Text(
                server.country.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                '${server.protocol} · Сменить сервер',
                style: TextStyle(fontSize: 12, color: appColors(context).muted),
              ),
              trailing: const SvoiIcon(Icons.chevron_right_rounded, size: 20),
              onTap: onServer,
            ),
          ),
          const SizedBox(height: 12),
          PublicIPLine(c: c),
          if (view.running)
            TextButton.icon(
              onPressed: busy ? null : c.check,
              icon: const SvoiIcon(Icons.network_check, size: 18),
              label: const Text('Проверить интернет'),
            ),
        ],
      ),
    );
  }
}

class _MobilePower extends StatelessWidget {
  const _MobilePower({
    required this.c,
    required this.view,
    required this.color,
    required this.busy,
  });
  final SvoiController c;
  final ConnectionView view;
  final Color color;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final running = view.running;
    final active = view.phase.isNotEmpty;
    final label = running ? 'Отключить VPN' : 'Подключить VPN';
    final reduced = MediaQuery.disableAnimationsOf(context);
    final since = DateTime.tryParse(view.state['startedAt']?.toString() ?? '');
    if (p.halloween) {
      return SizedBox.square(
        dimension: 156,
        child: FittedBox(
          child: ConnectionOrbit(
            controlKey: const ValueKey('mobile-power'),
            running: running,
            verified: view.verified,
            busy: busy,
            onPressed: busy ? null : c.toggleConnection,
            hint: label,
          ),
        ),
      );
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(end: running ? 1 : 0),
      curve: Curves.easeInOutCubicEmphasized,
      duration: reduced ? Duration.zero : const Duration(milliseconds: 440),
      builder: (context, t, _) => SizedBox.square(
        dimension: 162,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CustomPaint(painter: _MobilePowerRing(color, t)),
            ),
            if (active)
              Positioned.fill(
                child: CircularProgressIndicator(
                  color: color,
                  strokeWidth: 3,
                  strokeCap: StrokeCap.round,
                  value: reduced ? .65 : null,
                ),
              ),
            SizedBox.square(
              dimension: 138,
              child: Material(
                color: Color.alphaBlend(
                  color.withValues(alpha: .055),
                  p.canvas,
                ),
                shape: CircleBorder(
                  side: BorderSide(
                    color: color.withValues(alpha: .85),
                    width: 1.5,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Tooltip(
                  message: label,
                  child: InkWell(
                    key: const ValueKey('mobile-power'),
                    customBorder: const CircleBorder(),
                    onTap: busy
                        ? null
                        : () {
                            HapticFeedback.selectionClick();
                            unawaited(c.toggleConnection());
                          },
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SvoiIcon(
                            Icons.power_settings_new_rounded,
                            color: color,
                            size: 40 - 10 * t,
                          ),
                          if (active || running) ...[
                            const SizedBox(height: 6),
                            SizedBox(
                              width: 118,
                              child: Text(
                                active ? view.title : 'Подключён',
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: p.ink,
                                ),
                              ),
                            ),
                            if (!active && since != null)
                              ValueListenableBuilder(
                                valueListenable: c.foreground,
                                builder: (context, visible, _) => visible
                                    ? _VpnTime(since: since, color: color)
                                    : const SizedBox.shrink(),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MobilePowerRing extends CustomPainter {
  const _MobilePowerRing(this.color, this.t);
  final Color color;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final path = Path();
    for (var i = 0; i < 240; i++) {
      final angle = math.pi * 2 * i / 240;
      final r =
          size.shortestSide / 2 - 3 + (1 - t) * 2.4 * math.cos(12 * angle);
      final point = center + Offset.fromDirection(angle, r);
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()..color = color.withValues(alpha: .14 + .08 * t),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: .38 + .36 * t)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 + t,
    );
  }

  @override
  bool shouldRepaint(_MobilePowerRing oldDelegate) =>
      oldDelegate.color != color || oldDelegate.t != t;
}

class _VpnTime extends StatefulWidget {
  const _VpnTime({required this.since, required this.color});
  final DateTime since;
  final Color color;
  @override
  State<_VpnTime> createState() => _VpnTimeState();
}

class _VpnTimeState extends State<_VpnTime> {
  Timer? timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final diff = math.max(0, DateTime.now().difference(widget.since).inSeconds);
    final text = [
      diff ~/ 3600,
      diff ~/ 60 % 60,
      diff % 60,
    ].map((n) => n.toString().padLeft(2, '0')).join(':');
    return Text(
      text,
      style: TextStyle(
        color: widget.color,
        fontWeight: FontWeight.w700,
        fontSize: 15,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}
