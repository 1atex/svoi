part of 'main.dart';

bool get defaultExpressive => Platform.isWindows || Platform.isLinux;

enum AppAppearance {
  dark,
  light,
  system,
  halloween,
  ocean,
  emerald,
  rose,
  mono,
}

enum PanelFill {
  mint('Мята'),
  theme('В цвет темы'),
  none('Без заливки');

  const PanelFill(this.label);
  final String label;

  Color tone(SvoiColors p) => this != mint
      ? p.accent
      : p.brightness == Brightness.light
      ? const Color(0xff006857)
      : const Color(0xff91e5c4);

  Color surface(SvoiColors p, {bool active = true}) {
    if (this == none) return p.surface;
    final light = p.brightness == Brightness.light;
    final color = active ? tone(p) : p.accent;
    return Color.alphaBlend(
      color.withValues(
        alpha: active ? (light ? .095 : .175) : (light ? .065 : .105),
      ),
      p.surface,
    );
  }

  Color caption(SvoiColors p, {bool active = true}) => this == none
      ? p.muted
      : Color.lerp(p.ink, surface(p, active: active), .22)!;

  static PanelFill of(BuildContext context) =>
      AppearanceScope.of(context)?.panelFill ?? PanelFill.mint;
}

class AppearanceStore extends ValueNotifier<AppAppearance> {
  AppearanceStore({this.file, AppAppearance initial = AppAppearance.dark})
    : super(initial);
  File? file;
  bool _trayEconomy = false;
  bool get trayEconomy => _trayEconomy;

  Future<void> setTrayEconomy(bool active) {
    _trayEconomy = active;
    notifyListeners();
    return _save();
  }

  bool _expressive = defaultExpressive;
  bool get expressive => _expressive;
  PanelFill _panelFill = PanelFill.mint;
  PanelFill get panelFill => _panelFill;

  Future<void> selectPanelFill(PanelFill choice) {
    _setPanelFill(choice);
    return _save();
  }

  void _setPanelFill(PanelFill choice) {
    if (_panelFill == choice) return;
    _panelFill = choice;
    notifyListeners();
  }

  Future<void> selectExpressive(bool active) {
    _setExpressive(active);
    return _save();
  }

  void _setExpressive(bool active) {
    if (_expressive == active) return;
    _expressive = active;
    notifyListeners();
  }

  Future<void> _writes = Future.value();
  final icons = ValueNotifier<UiIconStyle>(UiIconStyle.outline);

  Future<void> load(File source) async {
    file = source;
    Map data;
    try {
      final decoded = jsonDecode(await source.readAsString());
      data = decoded is Map ? decoded : const {};
    } on FileSystemException {
      data = const {};
    } on FormatException {
      data = const {};
    }
    _setPanelFill(
      PanelFill.values.where((v) => v.name == data['panelFill']).firstOrNull ??
          PanelFill.mint,
    );
    _trayEconomy = data['trayEconomy'] == true;
    final style = data['expressive'];
    _setExpressive(style is bool ? style : defaultExpressive);
    icons.value =
        UiIconStyle.values
            .where((style) => style.name == data['icons'])
            .firstOrNull ??
        UiIconStyle.outline;
    value =
        AppAppearance.values
            .where((choice) => choice.name == data['theme'])
            .firstOrNull ??
        AppAppearance.dark;
  }

  Future<void> select(AppAppearance choice) {
    value = choice;
    return _save();
  }

  Future<void> selectIcons(UiIconStyle choice) {
    icons.value = choice;
    return _save();
  }

  Future<void> _save() {
    final target = file;
    if (target == null) return Future.value();
    final text = jsonEncode({
      'theme': value.name,
      'trayEconomy': trayEconomy,
      'icons': icons.value.name,
      'expressive': expressive,
      'panelFill': panelFill.name,
    });
    return _writes = _writes.catchError((Object _) {}).then((_) async {
      final temporary = File('${target.path}.tmp');
      await temporary.writeAsString(text, flush: true);
      await temporary.rename(target.path);
    });
  }

  Future<void> flush() => _writes;
  @override
  void dispose() {
    icons.dispose();
    super.dispose();
  }
}

class AppearanceScope extends InheritedNotifier<AppearanceStore> {
  AppearanceScope({
    super.key,
    required AppearanceStore store,
    required Widget child,
  }) : super(
         notifier: store,
         child: UiIconScope(notifier: store.icons, child: child),
       );
  static AppearanceStore? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppearanceScope>()?.notifier;
}

@immutable
class SvoiColors extends ThemeExtension<SvoiColors> {
  const SvoiColors({
    required this.canvas,
    required this.surface,
    required this.raised,
    required this.edge,
    required this.muted,
    required this.accent,
    required this.ink,
    required this.success,
    required this.error,
    required this.onAccent,
    required this.titlebar,
    required this.selected,
    required this.errorSurface,
    required this.powerOff,
    required this.powerOn,
    required this.heroTint,
    required this.brightness,
    this.halloween = false,
  });
  final Color canvas,
      surface,
      raised,
      edge,
      muted,
      accent,
      ink,
      success,
      error,
      onAccent,
      titlebar,
      selected,
      errorSurface,
      powerOff,
      powerOn,
      heroTint;
  final Brightness brightness;
  final bool halloween;

  Color get secondaryAccent => Color.lerp(accent, ink, .18)!;
  Color get secondaryContainer => tonalSurface;
  Color get tonalSurface => Color.alphaBlend(
    accent.withValues(alpha: brightness == Brightness.light ? .07 : .105),
    surface,
  );
  static const expressiveDark = SvoiColors(
    canvas: Color(0xff111113),
    surface: Color(0xff1a1a1d),
    raised: Color(0xff252529),
    edge: Color(0xff353539),
    muted: Color(0xffaaa9ae),
    accent: Color(0xffe7b96a),
    ink: Color(0xfff5f4f1),
    success: Color(0xffa2cbb7),
    error: Color(0xffffb4ae),
    onAccent: Color(0xff251a07),
    titlebar: Color(0xff111113),
    selected: Color(0xff353026),
    errorSurface: Color(0xff3d2423),
    powerOff: Color(0xff302a22),
    powerOn: Color(0xff342e25),
    heroTint: Color(0xff29251f),
    brightness: Brightness.dark,
  );

  static const dark = SvoiColors(
    canvas: Color(0xff101013),
    surface: Color(0xff19191e),
    raised: Color(0xff232329),
    edge: Color(0xff303037),
    muted: Color(0xffaaa8a3),
    accent: Color(0xffe7b96a),
    ink: Color(0xfff4f2ed),
    success: Color(0xff91d9b5),
    error: Color(0xffffaaa6),
    onAccent: Color(0xff101013),
    titlebar: Color(0xff141417),
    selected: Color(0xff30291e),
    errorSurface: Color(0xff382327),
    powerOff: Color(0xff342b1e),
    powerOn: Color(0xff23362e),
    heroTint: Color(0xff262219),
    brightness: Brightness.dark,
  );
  static const light = SvoiColors(
    canvas: Color(0xfff3f6fb),
    surface: Colors.white,
    raised: Color(0xffe9eef7),
    edge: Color(0xffcbd4e2),
    muted: Color(0xff576477),
    accent: Color(0xff2456c9),
    ink: Color(0xff172337),
    success: Color(0xff167043),
    error: Color(0xffb4232d),
    onAccent: Colors.white,
    titlebar: Colors.white,
    selected: Color(0xffe5edff),
    errorSurface: Color(0xffffe8e6),
    powerOff: Color(0xffe1ebff),
    powerOn: Color(0xffdcefe7),
    heroTint: Color(0xffeef4ff),
    brightness: Brightness.light,
  );
  static const pumpkin = SvoiColors(
    canvas: Color(0xff0d0f15),
    surface: Color(0xff171a23),
    raised: Color(0xff232735),
    edge: Color(0xff353b4b),
    muted: Color(0xffb6bac8),
    accent: Color(0xffff982f),
    ink: Color(0xfff5f6fa),
    success: Color(0xff81ddbb),
    error: Color(0xffffaaa6),
    onAccent: Color(0xff171b22),
    titlebar: Color(0xff11141b),
    selected: Color(0xff252b37),
    errorSurface: Color(0xff342128),
    powerOff: Color(0xff242935),
    powerOn: Color(0xff1c3530),
    heroTint: Color(0xff171c28),
    brightness: Brightness.dark,
    halloween: true,
  );
  static final ocean = _night(
    accent: const Color(0xff84b9ff),
    canvas: const Color(0xff0b1220),
    surface: const Color(0xff141f30),
    raised: const Color(0xff202d42),
    edge: const Color(0xff30405a),
    muted: const Color(0xffb0bfd4),
    ink: const Color(0xffeff5ff),
  );
  static final emerald = _night(
    accent: const Color(0xff62e4b5),
    canvas: const Color(0xff0a1513),
    surface: const Color(0xff12221f),
    raised: const Color(0xff1d302b),
    edge: const Color(0xff30463f),
    muted: const Color(0xffabc8bd),
    ink: const Color(0xffedfff7),
  );
  static final rose = _night(
    accent: const Color(0xffff9acb),
    canvas: const Color(0xff160f18),
    surface: const Color(0xff221925),
    raised: const Color(0xff322737),
    edge: const Color(0xff49394d),
    muted: const Color(0xffcfb6cb),
    ink: const Color(0xfffff1fc),
  );
  static final mono = _night(
    accent: const Color(0xffe7eaee),
    canvas: Colors.black,
    surface: const Color(0xff08080a),
    raised: const Color(0xff121215),
    edge: const Color(0xff29292e),
    muted: const Color(0xffb0b5bd),
    ink: const Color(0xfff5f6f8),
  );

  static SvoiColors _night({
    required Color accent,
    required Color canvas,
    required Color surface,
    required Color raised,
    required Color edge,
    required Color muted,
    required Color ink,
  }) => SvoiColors(
    canvas: canvas,
    surface: surface,
    raised: raised,
    edge: edge,
    muted: muted,
    accent: accent,
    ink: ink,
    success: const Color(0xff8de0b5),
    error: const Color(0xffffaaa6),
    onAccent: const Color(0xff071219),
    titlebar: canvas,
    selected: Color.alphaBlend(accent.withValues(alpha: .12), surface),
    errorSurface: const Color(0xff342128),
    powerOff: Color.alphaBlend(accent.withValues(alpha: .14), surface),
    powerOn: const Color(0xff1b352b),
    heroTint: raised,
    brightness: Brightness.dark,
  );
  static SvoiColors forAppearance(AppAppearance appearance) =>
      switch (appearance) {
        AppAppearance.light => light,
        AppAppearance.halloween => pumpkin,
        AppAppearance.ocean => ocean,
        AppAppearance.emerald => emerald,
        AppAppearance.rose => rose,
        AppAppearance.mono => mono,
        _ => dark,
      };
  @override
  SvoiColors copyWith() => this;
  @override
  SvoiColors lerp(covariant SvoiColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return SvoiColors(
      canvas: mix(canvas, other.canvas),
      surface: mix(surface, other.surface),
      raised: mix(raised, other.raised),
      edge: mix(edge, other.edge),
      muted: mix(muted, other.muted),
      accent: mix(accent, other.accent),
      ink: mix(ink, other.ink),
      success: mix(success, other.success),
      error: mix(error, other.error),
      onAccent: mix(onAccent, other.onAccent),
      titlebar: mix(titlebar, other.titlebar),
      selected: mix(selected, other.selected),
      errorSurface: mix(errorSurface, other.errorSurface),
      powerOff: mix(powerOff, other.powerOff),
      powerOn: mix(powerOn, other.powerOn),
      heroTint: mix(heroTint, other.heroTint),
      brightness: t < .5 ? brightness : other.brightness,
      halloween: t < .5 ? halloween : other.halloween,
    );
  }
}

SvoiColors appColors(BuildContext context) =>
    Theme.of(context).extension<SvoiColors>() ?? SvoiColors.dark;

bool isExpressive(BuildContext context) =>
    AppearanceScope.of(context)?.expressive ?? defaultExpressive;

ThemeData svoiTheme({SvoiColors palette = SvoiColors.dark, bool? expressive}) {
  final expressiveStyle = expressive ?? defaultExpressive;
  final p = expressiveStyle && identical(palette, SvoiColors.dark)
      ? SvoiColors.expressiveDark
      : palette;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: p.accent,
        brightness: p.brightness,
      ).copyWith(
        primary: p.accent,
        onPrimary: p.onAccent,
        surface: p.surface,
        onSurface: p.ink,
        surfaceContainerHighest: p.raised,
        surfaceContainerHigh: p.raised,
        surfaceContainer: p.surface,
        surfaceContainerLow: p.surface,
        surfaceContainerLowest: p.canvas,
        onSurfaceVariant: p.muted,
        outlineVariant: p.edge,
        primaryContainer: p.selected,
        onPrimaryContainer: p.ink,
        secondaryContainer: expressiveStyle ? p.secondaryContainer : p.selected,
        onSecondaryContainer: p.ink,
        secondary: expressiveStyle ? p.secondaryAccent : p.accent,
        onSecondary: p.onAccent,
        surfaceTint: Colors.transparent,
        outline: p.edge,
        error: p.error,
      );
  final control = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(9),
  );
  final buttonShape = WidgetStateProperty.resolveWith<OutlinedBorder>(
    (states) => !expressiveStyle
        ? control
        : RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              states.contains(WidgetState.pressed) ? 12 : 32,
            ),
          ),
  );
  final menu = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(expressiveStyle ? 18 : 12),
    side: BorderSide(color: p.edge),
  );
  const label = TextStyle(
    fontFamily: 'Segoe UI',
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );
  final title = TextStyle(
    fontFamily: 'Segoe UI',
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: p.ink,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    fontFamily: 'Segoe UI',
    extensions: [p],
    colorScheme: scheme,
    scaffoldBackgroundColor: p.canvas,
    splashFactory: expressiveStyle
        ? InkRipple.splashFactory
        : NoSplash.splashFactory,
    hoverColor: p.ink.withValues(alpha: .05),
    focusColor: p.accent.withValues(alpha: .16),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.accent,
      selectionColor: p.accent.withValues(alpha: .26),
      selectionHandleColor: p.accent,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.accent,
      linearTrackColor: p.edge,
      borderRadius: BorderRadius.circular(6),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.raised,
      contentTextStyle: TextStyle(
        fontFamily: 'Segoe UI',
        color: p.ink,
        fontSize: 13,
      ),
      actionTextColor: p.accent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: p.edge),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.canvas,
      scrolledUnderElevation: 0,
      titleTextStyle: title,
      iconTheme: IconThemeData(color: p.muted, size: 20),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: p.accent,
      unselectedLabelColor: p.muted,
      labelStyle: label,
      unselectedLabelStyle: label,
      dividerColor: p.edge,
      indicatorAnimation: expressiveStyle
          ? TabIndicatorAnimation.elastic
          : null,
      indicatorSize: expressiveStyle
          ? TabBarIndicatorSize.tab
          : TabBarIndicatorSize.label,
      indicator: expressiveStyle
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: p.selected,
            )
          : null,
      dividerHeight: expressiveStyle ? 0 : 1,
      splashBorderRadius: expressiveStyle ? BorderRadius.circular(24) : null,
      indicatorColor: p.accent,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: p.edge,
    ),
    switchTheme: SwitchThemeData(
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.disabled)
            ? p.edge.withValues(alpha: .5)
            : states.contains(WidgetState.selected)
            ? p.accent
            : p.edge,
      ),
      thumbColor: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.selected) ? p.onAccent : p.muted,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      side: BorderSide(color: p.muted, width: 1.4),
    ),
    listTileTheme: ListTileThemeData(
      subtitleTextStyle: TextStyle(
        fontFamily: 'Segoe UI',
        fontSize: 12.5,
        height: 1.45,
        color: p.muted,
      ),
      titleTextStyle: TextStyle(
        fontFamily: 'Segoe UI',
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: p.ink,
      ),
      iconColor: p.muted,
      textColor: p.ink,
      selectedColor: p.accent,
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: p.muted).copyWith(
        shape: expressiveStyle
            ? WidgetStateProperty.resolveWith(
                (states) => RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(
                    states.contains(WidgetState.pressed)
                        ? 9
                        : states.contains(WidgetState.hovered)
                        ? 14
                        : 24,
                  ),
                ),
              )
            : null,
        overlayColor: expressiveStyle
            ? WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.focused)
                    ? p.accent.withValues(alpha: .24)
                    : states.contains(WidgetState.pressed)
                    ? p.accent.withValues(alpha: .2)
                    : states.contains(WidgetState.hovered)
                    ? p.ink.withValues(alpha: .09)
                    : null,
              )
            : null,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.accent,
        textStyle: const TextStyle(
          fontFamily: 'Segoe UI',
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      elevation: expressiveStyle ? 3 : 12,
      shadowColor: Colors.black54,
      barrierColor: Colors.black54,
      titleTextStyle: expressiveStyle
          ? title.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -.35,
            )
          : title,
      contentTextStyle: TextStyle(
        fontFamily: 'Segoe UI',
        fontSize: 14,
        height: 1.45,
        color: p.ink,
      ),
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(expressiveStyle ? 28 : 18),
        side: BorderSide(color: p.edge),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      elevation: expressiveStyle ? 5 : 8,
      menuPadding: expressiveStyle ? const EdgeInsets.all(6) : null,
      position: expressiveStyle
          ? PopupMenuPosition.under
          : PopupMenuPosition.over,
      shadowColor: Colors.black45,
      shape: menu,
      textStyle: label.copyWith(color: p.ink, fontWeight: FontWeight.w400),
      color: p.surface,
      surfaceTintColor: Colors.transparent,
    ),
    dividerColor: p.edge,
    dividerTheme: DividerThemeData(color: p.edge, thickness: 1, space: 1),
    cardTheme: CardThemeData(elevation: 0, color: p.surface, shape: menu),
    chipTheme: ChipThemeData(
      backgroundColor: p.surface,
      selectedColor: p.selected,
      side: BorderSide(color: p.edge),
      checkmarkColor: p.accent,
      labelStyle: TextStyle(fontFamily: 'Segoe UI', fontSize: 12, color: p.ink),
      iconTheme: IconThemeData(color: p.muted, size: 15),
      shape: expressiveStyle ? const StadiumBorder() : control,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(96, 42),
        textStyle: label,
      ).copyWith(shape: buttonShape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.ink,
        side: BorderSide(color: p.edge),
        minimumSize: const Size(96, 42),
        textStyle: label,
      ).copyWith(shape: buttonShape),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.canvas,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: TextStyle(
        fontFamily: 'Segoe UI',
        color: p.muted,
        fontSize: 14,
      ),
      prefixIconColor: p.muted,
      suffixIconColor: p.muted,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(expressiveStyle ? 16 : 10),
        borderSide: BorderSide(color: p.accent, width: 1.4),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(expressiveStyle ? 16 : 10),
        borderSide: BorderSide(color: p.edge),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(expressiveStyle ? 16 : 10),
        borderSide: BorderSide(color: p.edge),
      ),
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => p.ink.withValues(
          alpha: states.contains(WidgetState.dragged)
              ? 0.58
              : states.contains(WidgetState.hovered)
              ? 0.42
              : .23,
        ),
      ),
      thickness: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.dragged) ||
                states.contains(WidgetState.hovered)
            ? 4.0
            : 2.5,
      ),
      trackVisibility: const WidgetStatePropertyAll(false),
      crossAxisMargin: 3,
      mainAxisMargin: 4,
      radius: const Radius.circular(6),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: p.raised,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: p.edge),
      ),
      textStyle: TextStyle(fontFamily: 'Segoe UI', color: p.ink, fontSize: 12),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      waitDuration: Duration(milliseconds: expressiveStyle ? 360 : 500),
    ),
  );
}

class AppearancePanel extends StatelessWidget {
  const AppearancePanel({super.key});
  @override
  Widget build(BuildContext context) {
    final store = AppearanceScope.of(context);
    if (store == null) return const SizedBox.shrink();
    final expressive = store.expressive;
    const choices = [
      AppAppearance.dark,
      AppAppearance.light,
      AppAppearance.system,
      AppAppearance.ocean,
      AppAppearance.emerald,
      AppAppearance.rose,
      AppAppearance.mono,
      AppAppearance.halloween,
    ];
    final p = appColors(context);
    final toggle = SwitchListTile(
      key: const ValueKey('appearance-expressive'),
      contentPadding: EdgeInsets.zero,
      secondary: expressive
          ? const SurfaceIcon(Icons.auto_awesome_outlined)
          : null,
      title: const Text(
        'Material 3 Expressive',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      value: store.expressive,
      onChanged: (active) async {
        try {
          await store.selectExpressive(active);
        } catch (_) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Не удалось сохранить стиль интерфейса.'),
              ),
            );
          }
        }
      },
    );
    final themes = LayoutBuilder(
      builder: (context, bounds) {
        final scale = MediaQuery.textScalerOf(context).scale(14);
        final columns = bounds.maxWidth >= scale * 45
            ? 4
            : bounds.maxWidth >= scale * 21
            ? 2
            : 1;
        final gap = expressive ? 8.0 : 12.0;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final choice in choices)
              SizedBox(
                width: (bounds.maxWidth - gap * (columns - 1)) / columns,
                child: _AppearanceCard(
                  choice: choice,
                  label: _appearanceName(choice),
                  selected: store.value == choice,
                  onPressed: () async {
                    try {
                      await store.select(choice);
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Тема применена, но не сохранена. Проверьте доступ к папке данных и выберите тему ещё раз.',
                            ),
                          ),
                        );
                      }
                    }
                  },
                ),
              ),
          ],
        );
      },
    );
    if (!expressive) {
      return Section(
        'Оформление',
        children: [
          toggle,
          const Divider(height: 24),
          IconStylePicker(store: store),
          const Divider(height: 32),
          const Text('Тема', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          themes,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: p.surface,
          borderRadius: BorderRadius.circular(26),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: toggle,
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Тема',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 19,
            color: p.ink,
          ),
        ),
        const SizedBox(height: 12),
        themes,
        const SizedBox(height: 20),
        _PanelFillPicker(store: store),
        const SizedBox(height: 20),
        IconStylePicker(store: store),
      ],
    );
  }
}

class _PanelFillPicker extends StatelessWidget {
  const _PanelFillPicker({required this.store});
  final AppearanceStore store;

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 8,
      spacing: 16,
      children: [
        Text(
          'Заливка VPN и zapret',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 19,
            color: p.ink,
          ),
        ),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final fill in PanelFill.values)
              ChoiceChip(
                key: ValueKey('panel-fill-${fill.name}'),
                selected: store.panelFill == fill,
                showCheckmark: false,
                side: BorderSide(
                  color: store.panelFill == fill
                      ? fill.tone(p)
                      : Colors.transparent,
                ),
                backgroundColor: fill.surface(p),
                selectedColor: fill.surface(p),
                label: Text(fill.label),
                labelStyle: TextStyle(
                  color: p.ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                avatar: SvoiIcon(
                  store.panelFill == fill
                      ? LucideIcons.check
                      : fill == PanelFill.none
                      ? LucideIcons.circle
                      : Icons.circle,
                  size: store.panelFill == fill ? 16 : 12,
                  color: fill == PanelFill.none ? p.muted : fill.tone(p),
                ),
                onSelected: (selected) async {
                  if (!selected) return;
                  try {
                    await store.selectPanelFill(fill);
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Не удалось сохранить заливку.'),
                        ),
                      );
                    }
                  }
                },
              ),
          ],
        ),
      ],
    );
  }
}

String _appearanceName(AppAppearance choice) => switch (choice) {
  AppAppearance.dark => 'Классика',
  AppAppearance.light => 'Светлая',
  AppAppearance.system =>
    Platform.isWindows ? 'Как в Windows' : 'Как в системе',
  AppAppearance.ocean => 'Океан',
  AppAppearance.emerald => 'Изумруд',
  AppAppearance.rose => 'Роза',
  AppAppearance.mono => 'AMOLED',
  AppAppearance.halloween => 'Хэллоуин',
};

class IconStylePicker extends StatelessWidget {
  const IconStylePicker({super.key, required this.store});
  final AppearanceStore store;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<UiIconStyle>(
    valueListenable: store.icons,
    builder: (context, selected, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Иконки интерфейса',
          style: TextStyle(
            fontWeight: isExpressive(context)
                ? FontWeight.w700
                : FontWeight.w600,
            fontSize: isExpressive(context) ? 19 : null,
          ),
        ),
        SizedBox(height: isExpressive(context) ? 9 : 12),
        LayoutBuilder(
          builder: (context, bounds) {
            final expressive = isExpressive(context);
            final p = appColors(context);
            final columns = bounds.maxWidth >= 440 ? 2 : 1;
            final gap = expressive ? 4.0 : 12.0;
            final width = (bounds.maxWidth - gap * (columns - 1)) / columns;
            final compact =
                expressive &&
                width >= 160 + MediaQuery.textScalerOf(context).scale(114);
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final style in UiIconStyle.values)
                  SizedBox(
                    width: width,
                    child: Semantics(
                      button: true,
                      selected: selected == style,
                      label: style == UiIconStyle.outline
                          ? 'Контурные иконки'
                          : 'Двухцветные иконки',
                      child: Material(
                        color: selected == style
                            ? (expressive ? p.secondaryContainer : p.selected)
                            : p.surface,
                        animationDuration: connectionMotion(context),
                        shape: RoundedRectangleBorder(
                          borderRadius: !expressive
                              ? BorderRadius.circular(14)
                              : selected == style
                              ? BorderRadius.circular(28)
                              : columns == 1
                              ? BorderRadius.circular(16)
                              : BorderRadius.horizontal(
                                  left: Radius.circular(
                                    style == UiIconStyle.outline ? 28 : 8,
                                  ),
                                  right: Radius.circular(
                                    style == UiIconStyle.outline ? 8 : 28,
                                  ),
                                ),
                          side: expressive
                              ? BorderSide.none
                              : BorderSide(
                                  color: selected == style
                                      ? appColors(context).accent
                                      : appColors(context).edge,
                                ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: ValueKey('icons-${style.name}'),
                          onTap: () async {
                            try {
                              await store.selectIcons(style);
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Стиль применён, но не сохранён. Выберите его ещё раз, чтобы повторить сохранение.',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 16,
                            ),
                            child: Flex(
                              direction: compact
                                  ? Axis.horizontal
                                  : Axis.vertical,
                              crossAxisAlignment: compact
                                  ? CrossAxisAlignment.center
                                  : CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (final icon in [
                                      LucideIcons.shield,
                                      LucideIcons.network,
                                      LucideIcons.gauge,
                                    ])
                                      Padding(
                                        padding: EdgeInsets.only(
                                          right: compact ? 9 : 14,
                                        ),
                                        child: SvoiIcon(
                                          icon,
                                          size: compact ? 22 : 26,
                                          color: expressive
                                              ? (selected == style
                                                    ? p.secondaryAccent
                                                    : p.ink)
                                              : p.accent,
                                          style: style,
                                        ),
                                      ),
                                  ],
                                ),
                                SizedBox(
                                  width: compact ? 6 : null,
                                  height: compact ? null : 12,
                                ),
                                if (compact)
                                  Expanded(child: _styleName(style))
                                else
                                  Row(
                                    children: [
                                      Expanded(child: _styleName(style)),
                                      if (selected == style)
                                        SvoiIcon(
                                          LucideIcons.circleCheck,
                                          size: 18,
                                          color: expressive
                                              ? p.secondaryAccent
                                              : p.accent,
                                        ),
                                    ],
                                  ),
                                if (compact && selected == style)
                                  SvoiIcon(
                                    LucideIcons.circleCheck,
                                    size: 18,
                                    color: expressive
                                        ? p.secondaryAccent
                                        : p.accent,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
  Widget _styleName(UiIconStyle style) => Text(
    style == UiIconStyle.outline ? 'Контурные' : 'Двухцветные',
    style: const TextStyle(fontWeight: FontWeight.w600),
  );
}

class _AppearanceCard extends StatelessWidget {
  const _AppearanceCard({
    required this.choice,
    required this.label,
    required this.selected,
    required this.onPressed,
  });
  final AppAppearance choice;
  final String label;
  final bool selected;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) {
    final preview =
        choice == AppAppearance.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.light
        ? SvoiColors.light
        : SvoiColors.forAppearance(choice);
    final current = appColors(context);
    final expressive = isExpressive(context);
    final p = expressive && identical(preview, SvoiColors.dark)
        ? SvoiColors.expressiveDark
        : preview;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: Material(
        color: expressive && selected ? current.accent : current.surface,
        animationDuration: connectionMotion(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            expressive
                ? selected
                      ? 26
                      : 16
                : 14,
          ),
          side: BorderSide(
            color: selected
                ? current.accent
                : expressive
                ? Colors.transparent
                : current.edge,
            width: selected ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('theme-${choice.name}'),
          onTap: onPressed,
          child: Padding(
            padding: EdgeInsets.all(expressive ? 8 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (expressive)
                  _PalettePreview(
                    colors: p,
                    system: choice == AppAppearance.system,
                    selected: selected,
                  )
                else
                  Container(
                    height: 64,
                    decoration: BoxDecoration(
                      color: p.canvas,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: p.edge),
                    ),
                    padding: const EdgeInsets.all(9),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              for (var i = 0; i < 3; i++)
                                Container(
                                  height: 7,
                                  margin: const EdgeInsets.only(bottom: 5),
                                  decoration: BoxDecoration(
                                    color: i == 0 ? p.selected : p.surface,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (choice == AppAppearance.halloween)
                          CustomPaint(
                            size: const Size(32, 32),
                            painter: PumpkinPainter(p.accent),
                          )
                        else
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: p.powerOff,
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: p.accent),
                            ),
                            child: SvoiIcon(
                              LucideIcons.power,
                              color: p.accent,
                              size: 15,
                            ),
                          ),
                      ],
                    ),
                  ),
                SizedBox(height: expressive ? 9 : 12),
                Padding(
                  padding: expressive
                      ? const EdgeInsets.fromLTRB(6, 0, 6, 4)
                      : EdgeInsets.zero,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(
                            color: expressive && selected
                                ? current.onAccent
                                : current.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (selected)
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: SvoiIcon(
                            LucideIcons.circleCheck,
                            size: 18,
                            color: expressive
                                ? current.onAccent
                                : current.accent,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PalettePreview extends StatelessWidget {
  const _PalettePreview({
    required this.colors,
    required this.system,
    required this.selected,
  });
  final SvoiColors colors;
  final bool system, selected;
  @override
  Widget build(BuildContext context) {
    final duration = connectionMotion(context);
    final controls = system
        ? colors.brightness == Brightness.light
              ? SvoiColors.expressiveDark
              : SvoiColors.light
        : colors;
    return AnimatedContainer(
      duration: duration,
      curve: Curves.easeOutCubic,
      height: 74,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(selected ? 19 : 11),
        color: colors.canvas,
        border: Border.all(color: colors.edge),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (int i = 0; i < 3; i++) ...[
                    if (i > 0) const SizedBox(height: 3),
                    Container(
                      height: 14,
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        color: i == 1 ? colors.selected : colors.surface,
                        borderRadius: BorderRadius.circular(i == 1 ? 8 : 4),
                      ),
                      child: Row(
                        children: [
                          SizedBox.square(
                            dimension: 6,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i == 1 ? colors.accent : colors.muted,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: i == 1
                                    ? .9
                                    : i == 0
                                    ? .58
                                    : .76,
                                child: Container(
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: i == 1
                                        ? colors.accent
                                        : colors.muted.withValues(alpha: .58),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Container(
            width: 56,
            color: system ? controls.canvas : null,
            alignment: Alignment.center,
            child: Padding(
              padding: const EdgeInsets.only(right: 4),
              child: colors.halloween
                  ? CustomPaint(
                      size: const Size(36, 36),
                      painter: PumpkinPainter(colors.accent),
                    )
                  : ExpressiveEmblem(
                      size: 44,
                      active: selected,
                      color: controls.accent,
                      child: SvoiIcon(
                        LucideIcons.power,
                        size: 21,
                        color: controls.onAccent,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class SeasonalBackdrop extends StatelessWidget {
  const SeasonalBackdrop({super.key});
  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    if (!p.halloween) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            painter: HalloweenBackdrop(p.accent),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class PumpkinPainter extends CustomPainter {
  const PumpkinPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 32, size.height / 32);
    final fill = Paint()..color = color;
    canvas.drawOval(const Rect.fromLTWH(2, 9, 21, 21), fill);
    canvas.drawOval(const Rect.fromLTWH(10, 9, 20, 21), fill);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(14, 3, 4, 9),
        const Radius.circular(2),
      ),
      fill,
    );
    final face = Paint()..color = const Color(0xff211207);
    canvas.drawPath(
      Path()
        ..moveTo(8, 17)
        ..lineTo(12, 13)
        ..lineTo(14, 19)
        ..close(),
      face,
    );
    canvas.drawPath(
      Path()
        ..moveTo(18, 19)
        ..lineTo(20, 13)
        ..lineTo(24, 17)
        ..close(),
      face,
    );
    canvas.drawPath(
      Path()
        ..moveTo(8, 22)
        ..lineTo(13, 24)
        ..lineTo(16, 22)
        ..lineTo(19, 24)
        ..lineTo(24, 22)
        ..lineTo(21, 27)
        ..lineTo(11, 27)
        ..close(),
      face,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant PumpkinPainter oldDelegate) =>
      color != oldDelegate.color;
}

class HalloweenBackdrop extends CustomPainter {
  const HalloweenBackdrop(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(0, 72);
    final width = size.width >= 1000 ? size.width - 360 : size.width;
    final origin = Offset(width, 0);
    final web = Paint()
      ..color = color.withValues(alpha: .13)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final ends = [
      Offset(width - 240, 0),
      Offset(width - 220, 75),
      Offset(width - 165, 160),
      Offset(width - 75, 220),
      Offset(width, 240),
    ];
    for (final end in ends) {
      canvas.drawLine(origin, end, web);
    }
    for (final fraction in [.22, .44, .66, .88]) {
      final path = Path();
      for (var i = 0; i < ends.length; i++) {
        final point = Offset.lerp(origin, ends[i], fraction)!;
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.quadraticBezierTo(
            width - (width - ends[i - 1].dx) * fraction * .7,
            ends[i - 1].dy * fraction * .7,
            point.dx,
            point.dy,
          );
        }
      }
      canvas.drawPath(path, web);
    }
    final bat = Paint()..color = color.withValues(alpha: .15);
    for (final placement in [
      (size.width * .45, 34.0, .8),
      (size.width * .6, 94.0, .55),
    ]) {
      canvas.save();
      canvas.translate(placement.$1, placement.$2);
      canvas.scale(placement.$3);
      canvas.drawPath(
        Path()
          ..moveTo(-24, -8)
          ..quadraticBezierTo(-12, -6, -7, 0)
          ..lineTo(-4, -5)
          ..lineTo(0, -2)
          ..lineTo(4, -5)
          ..lineTo(7, 0)
          ..quadraticBezierTo(12, -6, 24, -8)
          ..quadraticBezierTo(17, 2, 16, 10)
          ..quadraticBezierTo(9, 3, 4, 10)
          ..lineTo(0, 15)
          ..lineTo(-4, 10)
          ..quadraticBezierTo(-9, 3, -16, 10)
          ..quadraticBezierTo(-17, 2, -24, -8)
          ..close(),
        bat,
      );
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant HalloweenBackdrop oldDelegate) =>
      color != oldDelegate.color;
}
