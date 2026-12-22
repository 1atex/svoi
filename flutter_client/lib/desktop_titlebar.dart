part of 'main.dart';

final windowMaximized = ValueNotifier(false);
final windowMaxHovered = ValueNotifier(false);

class DesktopTitlebar extends StatefulWidget {
  const DesktopTitlebar({super.key, this.page, this.onPage, this.onProfiles});
  final int? page;
  final ValueChanged<int>? onPage;
  final VoidCallback? onProfiles;

  @override
  State<DesktopTitlebar> createState() => _DesktopTitlebarState();
}

class _DesktopTitlebarState extends State<DesktopTitlebar> {
  final _brand = GlobalKey(), _gap = GlobalKey(), _maximize = GlobalKey();
  String _geometry = '';
  Animation<double>? _routeAnimation, _secondaryAnimation;

  void _animationStatus(AnimationStatus _) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _reportFrame());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    _routeAnimation?.removeStatusListener(_animationStatus);
    _secondaryAnimation?.removeStatusListener(_animationStatus);
    _routeAnimation = route?.animation;
    _secondaryAnimation = route?.secondaryAnimation;
    _routeAnimation?.addStatusListener(_animationStatus);
    _secondaryAnimation?.addStatusListener(_animationStatus);
  }

  @override
  void dispose() {
    _routeAnimation?.removeStatusListener(_animationStatus);
    _secondaryAnimation?.removeStatusListener(_animationStatus);
    super.dispose();
  }

  void _reportFrame() {
    if (!mounted ||
        !Platform.isWindows ||
        ModalRoute.of(context)?.isCurrent == false ||
        (_routeAnimation?.isAnimating ?? false) ||
        (_secondaryAnimation?.isAnimating ?? false)) {
      return;
    }
    List<double>? rect(GlobalKey key) {
      final box = key.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return null;
      final point = box.localToGlobal(Offset.zero);
      return [point.dx, point.dy, box.size.width, box.size.height];
    }

    final geometry = {
      'drag': [?rect(_brand), ?rect(_gap)],
      'maximize': rect(_maximize),
      'dark': appColors(context).brightness == Brightness.dark,
    };
    final encoded = jsonEncode(geometry);
    if (encoded == _geometry) return;
    _geometry = encoded;
    unawaited(_sendWindowCommand('titlebar', geometry));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      if (ModalRoute.of(context)?.isCurrent ?? true) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _reportFrame());
      } else {
        _geometry = '';
      }
      final expressive = isExpressive(context);
      final narrow = bounds.maxWidth < 600;
      final tabs = [
        (0, 'Подключение', LucideIcons.power),
        if (!Platform.isLinux) (4, 'zapret', LucideIcons.shield),
        if (Platform.isWindows || Platform.isLinux || Platform.isMacOS)
          (7, 'WARP', LucideIcons.cloud),
        (6, 'Инструменты', LucideIcons.wrench),
        (5, 'Настройки', LucideIcons.settings2),
      ];
      const tabStyle = TextStyle(
        fontFamily: 'Segoe UI',
        fontSize: 13,
        fontWeight: FontWeight.w600,
      );
      var tabsWidth = 0.0;
      final widths = <double>[];
      for (final tab in tabs) {
        final painter = TextPainter(
          text: TextSpan(text: tab.$2, style: tabStyle),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        widths.add(painter.width.ceilToDouble() + 57);
        tabsWidth += widths.last;
        painter.dispose();
      }
      final labels =
          (!Platform.isWindows || bounds.maxWidth >= 960) &&
          tabsWidth <= bounds.maxWidth - 310 &&
          MediaQuery.textScalerOf(context).scale(14) <= 19;
      return Material(
        color: appColors(context).titlebar,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              SizedBox(
                key: _brand,
                width: narrow ? 0 : 52,
                height: 56,
                child: Center(
                  child: Tooltip(
                    message: 'SVOI',
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: Image.asset(
                            'assets/svoi-mark.png',
                            width: 34,
                            height: 34,
                            semanticLabel: 'SVOI',
                          ),
                        ),
                        if (appColors(context).halloween)
                          Positioned(
                            right: -5,
                            bottom: -4,
                            child: ExcludeSemantics(
                              child: CustomPaint(
                                size: const Size(17, 17),
                                painter: PumpkinPainter(
                                  appColors(context).accent,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              if (widget.onPage != null && expressive)
                _TopNavigation(
                  tabs: tabs,
                  widths: widths,
                  labels: labels,
                  narrow: narrow,
                  selected: widget.page,
                  onPage: widget.onPage!,
                  style: tabStyle,
                )
              else if (widget.onPage != null)
                for (final (index, label, icon) in tabs)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Stack(
                      alignment: Alignment.bottomCenter,
                      children: [
                        Tooltip(
                          message: label,
                          child: TextButton(
                            key: ValueKey('desktop-tab-$index'),
                            style: TextButton.styleFrom(
                              minimumSize: Size(narrow ? 40 : 48, 44),
                              padding: EdgeInsets.symmetric(
                                horizontal: labels
                                    ? 12
                                    : narrow
                                    ? 10
                                    : 14,
                              ),
                              foregroundColor: widget.page == index
                                  ? appColors(context).accent
                                  : appColors(context).muted,
                              textStyle: tabStyle,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                            onPressed: () => widget.onPage!(index),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SvoiIcon(icon, size: 18),
                                if (labels ||
                                    (bounds.maxWidth >= 740 &&
                                        index == widget.page &&
                                        MediaQuery.textScalerOf(context)
                                                .scale(14) <=
                                            19)) ...[
                                  const SizedBox(width: 9),
                                  Text(label),
                                ],
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          bottom: 0,
                          left: 10,
                          right: 10,
                          child: IgnorePointer(
                            child: AnimatedContainer(
                              duration: connectionMotion(context),
                              height: 2,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(2),
                                color: widget.page == index
                                    ? appColors(context).accent
                                    : Colors.transparent,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              Expanded(child: SizedBox(key: _gap, height: 56)),
              if (widget.onProfiles != null) const CommunityButton(),
              if (widget.onProfiles != null && narrow)
                PopupMenuButton<String>(
                  tooltip: 'Действия SVOI',
                  onSelected: (value) {
                    if (value == 'profiles') widget.onProfiles!();
                    if (value == 'tray') unawaited(_sendWindowCommand('tray'));
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'profiles',
                      child: Text('Профили и перенос'),
                    ),
                    PopupMenuItem(value: 'tray', child: Text('Свернуть')),
                  ],
                  icon: const SvoiIcon(LucideIcons.ellipsis, size: 18),
                ),
              if (widget.onProfiles != null && !narrow) ...[
                IconButton(
                  tooltip: 'Профили и перенос',
                  onPressed: widget.onProfiles,
                  icon: const SvoiIcon(LucideIcons.users, size: 18),
                ),
                IconButton(
                  tooltip: Platform.isLinux ? 'Свернуть' : 'Свернуть в трей',
                  onPressed: () => _sendWindowCommand('tray'),
                  icon: const SvoiIcon(LucideIcons.chevronDown, size: 18),
                ),
                const SizedBox(width: 8),
              ],
              if (Platform.isWindows) ...[
                const VerticalDivider(width: 1, indent: 20, endIndent: 20),
                _CaptionButton(
                  narrow: narrow,
                  label: 'Свернуть',
                  icon: LucideIcons.minus,
                  onPressed: () => _sendWindowCommand('minimize'),
                ),
                ValueListenableBuilder(
                  valueListenable: windowMaximized,
                  builder: (context, maximized, _) => ValueListenableBuilder(
                    valueListenable: windowMaxHovered,
                    builder: (context, hovered, _) => _CaptionButton(
                      narrow: narrow,
                      key: _maximize,
                      label: maximized ? 'Восстановить окно' : 'Развернуть',
                      icon: maximized ? LucideIcons.copy : LucideIcons.square,
                      highlighted: hovered,
                      onPressed: () => _sendWindowCommand('maximize'),
                    ),
                  ),
                ),
                _CaptionButton(
                  narrow: narrow,
                  label: 'Закрыть SVOI',
                  icon: LucideIcons.x,
                  close: true,
                  onPressed: () => _sendWindowCommand('requestWindowClose'),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}

Future<void> _sendWindowCommand(String command, [Object? arguments]) async {
  try {
    await windowChannel.invokeMethod(command, arguments);
  } on MissingPluginException {
    return;
  }
}

class _CaptionButton extends StatelessWidget {
  const _CaptionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.close = false,
    this.highlighted = false,
    this.narrow = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool close, highlighted, narrow;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: SizedBox(
      width: narrow ? 36 : 46,
      height: 56,
      child: TextButton(
        onPressed: onPressed,
        style: ButtonStyle(
          padding: const WidgetStatePropertyAll(EdgeInsets.zero),
          shape: const WidgetStatePropertyAll(RoundedRectangleBorder()),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => close && states.contains(WidgetState.hovered)
                ? Colors.white
                : appColors(context).muted,
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.hovered) || highlighted
                ? (close ? const Color(0xffc42b1c) : appColors(context).raised)
                : Colors.transparent,
          ),
        ),
        child: Semantics(label: label, child: SvoiIcon(icon, size: 16)),
      ),
    ),
  );
}

class DesktopStartup extends StatelessWidget {
  const DesktopStartup({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        const DesktopTitlebar(),
        const Divider(height: 1),
        Expanded(child: child),
      ],
    ),
  );
}

class _TopNavigation extends StatelessWidget {
  const _TopNavigation({
    required this.tabs,
    required this.widths,
    required this.selected,
    required this.labels,
    required this.onPage,
    required this.style,
    required this.narrow,
  });
  final List<(int, String, IconData)> tabs;
  final List<double> widths;
  final bool labels, narrow;
  final int? selected;
  final ValueChanged<int> onPage;
  final TextStyle style;
  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final sizes = labels
        ? widths
        : List<double>.filled(tabs.length, narrow ? 42 : 54);
    final current = tabs.indexWhere((tab) => tab.$1 == selected);
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(26),
      child: Stack(
        children: [
          if (current >= 0)
            AnimatedPositioned(
              duration: _motion(context, ms: 360),
              curve: _spatialSpring,
              left:
                  sizes.take(current).fold<double>(0, (sum, w) => sum + w) + 3,
              top: 3,
              bottom: 3,
              width: sizes[current] - 6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  color: p.tonalSurface,
                ),
              ),
            ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (i, tab) in tabs.indexed)
                Semantics(
                  selected: current == i,
                  child: Tooltip(
                    message: tab.$2,
                    excludeFromSemantics: labels,
                    child: SizedBox(
                      height: 46,
                      width: sizes[i],
                      child: TextButton(
                        key: ValueKey('desktop-tab-${tab.$1}'),
                        onPressed: () => onPage(tab.$1),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          minimumSize: Size.zero,
                          foregroundColor: current == i ? p.accent : p.muted,
                          textStyle: style,
                          shape: const StadiumBorder(),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedScale(
                              duration: _motion(context, ms: 320),
                              curve: _spatialSpring,
                              scale: current == i ? 1.12 : 1,
                              child: SvoiIcon(tab.$3, size: 18),
                            ),
                            if (labels) ...[
                              const SizedBox(width: 9),
                              Text(tab.$2),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
