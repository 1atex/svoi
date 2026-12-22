part of 'main.dart';

class SettingsBody extends StatefulWidget {
  const SettingsBody({
    super.key,
    required this.children,
    this.actions = const {},
  });
  final List<Widget> children;
  final Map<String, VoidCallback> actions;

  @override
  State<SettingsBody> createState() => _SettingsBodyState();
}

class _SettingsBodyState extends State<SettingsBody> {
  final search = TextEditingController();
  final focus = FocusNode();
  static const _keywords = {
    'Оформление': 'тема стиль иконки amoled material expressive цвет светлая тёмная классика океан изумруд роза хэллоуин контурные двухцветные',
    'Интеграции': 'управление разрешение остров',
    'Автоматизация': 'автозапуск windows telegram прокси запустить zapret обновление подписок',
    'Проверка задержки': 'пинг ping url адрес параллельно таймаут',
    'Сетевые инструменты': 'адаптер сеть интернет',
    'Обновления SVOI': 'обновить скачать новая версия релиз',
    'Dev Mode': 'разработчик инфраструктура история ip',
    'Сценарии': 'профиль vpn zapret',
    'SVOI': 'данные программа приложение папка',
  };

  @override
  void dispose() {
    focus.dispose();
    search.dispose();
    super.dispose();
  }

  void open(Widget child) {
    final name = title(child);
    final action = widget.actions[name];
    if (action != null) {
      action();
      return;
    }
    final page = SettingsDetailPage(title: name, child: child);
    if (!isExpressive(context) || !Platform.isWindows) {
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
      return;
    }
    final duration = connectionMotion(context);
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => page,
        transitionDuration: duration,
        reverseTransitionDuration: duration,
        transitionsBuilder: (context, animation, _, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          final eased = animation.drive(CurveTween(curve: Curves.easeOutCubic));
          return FadeTransition(
            opacity: eased,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(.025, 0),
                end: Offset.zero,
              ).animate(eased),
              child: child,
            ),
          );
        },
      ),
    );
  }

  String title(Widget child) => switch (child) {
    Section s => s.title,
    AppearancePanel _ => 'Оформление',
    ScenarioManager _ => 'Сценарии',
    DnsTools _ => 'Сетевые инструменты',
    ProbeSettingsPanel _ => 'Проверка задержки',
    _ => 'Настройки',
  };

  IconData icon(String name) => switch (name) {
    'Оформление' => Icons.palette_outlined,
    'Dev Mode' => Icons.code,
    'Интеграции' => LucideIcons.network,
    'Проверка задержки' => Icons.network_check,
    'Автоматизация' => LucideIcons.power,
    'Подписки' => Icons.link_rounded,
    'Общий профиль' => LucideIcons.users,
    'Подключение' => Icons.shield_outlined,
    'Обновления SVOI' => LucideIcons.download,
    'Сценарии' => LucideIcons.layers,
    'Сетевые инструменты' => Icons.dns_outlined,
    _ => LucideIcons.info,
  };

  static const _groups = {
    'Приложение': {
      'Оформление': 'Темы и стиль иконок',
      'Автоматизация': 'Запуск и обновления',
      'Подписки': 'Автообновление',
      'Интеграции': 'Night Island',
    },
    'Сеть': {
      'Сценарии': 'Режимы и правила',
      'Проверка задержки': 'Метод и таймаут',
      'Сетевые инструменты': 'Выбор DNS',
    },
    'Система': {
      'Обновления SVOI': 'Версия и загрузка',
      'Dev Mode': 'Анализ подписок',
      'SVOI': 'Ядро и файлы',
      'Linux Preview': 'Версия и журнал',
    },
  };

  Widget tile(BuildContext context, Widget child, String? hint) {
    final name = title(child);
    if (isExpressive(context)) {
      Widget? subtitle;
      if (child is AppearancePanel) {
        final store = AppearanceScope.of(context);
        if (store != null) {
          final style = UiIconScope.of(context);
          subtitle = Text(
            '${_appearanceName(store.value)} · ${style == UiIconStyle.outline ? 'Контурные' : 'Двухцветные'}',
          );
        }
      } else if (child is ProbeSettingsPanel) {
        subtitle = ValueListenableBuilder(
          valueListenable: child.c.preferences,
          builder: (context, prefs, _) {
            final options = prefs['probe'] as Map? ?? {};
            final timeout = ((options['timeoutSeconds'] as num?)?.toInt() ?? 4)
                .clamp(1, 15);
            return Text('Таймаут $timeout с');
          },
        );
      } else if (child is ScenarioManager) {
        subtitle = ValueListenableBuilder(
          valueListenable: child.c.scenarios,
          builder: (context, _, _) {
            final count = child.c.currentScenarios.length;
            return Text(
              count == 0 ? 'Режимы и правила' : 'Сохранено $count из 8',
            );
          },
        );
      } else if (child is Section &&
          child.children.firstOrNull is DevModeSwitch) {
        final toggle = child.children.first as DevModeSwitch;
        subtitle = ValueListenableBuilder(
          valueListenable: toggle.c.preferences,
          builder: (context, prefs, _) => Text(
            prefs['devMode'] == true
                ? 'Анализ подписок включён'
                : 'Анализ подписок выключен',
          ),
        );
      } else if (name == 'Обновления SVOI') {
        subtitle = const Text('Версия $clientVersion');
      }
      return _SettingLink(
        key: ValueKey('settings-section-$name'),
        name: name,
        icon: icon(name),
        summary: subtitle ?? (hint == null ? null : Text(hint)),
        onTap: () => open(child),
      );
    }
    return ListTile(
      key: ValueKey('settings-section-$name'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      minLeadingWidth: 20,
      horizontalTitleGap: 10,
      leading: SurfaceIcon(icon(name)),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: hint == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                hint,
                style: TextStyle(
                  color: appColors(context).muted,
                  fontSize: 12.5,
                ),
              ),
            ),
      trailing: const SvoiIcon(Icons.chevron_right, size: 16),
      onTap: () => open(child),
    );
  }

  @override
  Widget build(BuildContext context) {
    final expressive = isExpressive(context);
    final query = expressive
        ? search.text.trim().toLowerCase().replaceAll('ё', 'е')
        : '';
    final words = query.split(RegExp(r'\s+'));
    final remaining = widget.children.where((child) {
      if (query.isEmpty) return true;
      final name = title(child);
      final tags = [
        name,
        _keywords[name] ?? '',
        for (final group in _groups.entries)
          if (group.value.containsKey(name)) ...[group.key, group.value[name]!],
      ].join(' ').toLowerCase().replaceAll('ё', 'е');
      return words.every(tags.contains);
    }).toList();
    final matches = List<Widget>.of(remaining);
    final sections = <Widget>[];
    void addSection(String name, List<Widget> items) {
      if (items.isEmpty) return;
      if (expressive) {
        sections.add(_SettingsGroup(name: name, items: items));
        return;
      }
      sections.add(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 0, 9),
              child: Text(
                name,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 17,
                ),
              ),
            ),
            Material(
              clipBehavior: Clip.antiAlias,
              color: appColors(context).surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: appColors(context).edge),
              ),
              child: LayoutBuilder(
                builder: (context, box) {
                  final columns =
                      box.maxWidth >= 720 &&
                          MediaQuery.textScalerOf(context).scale(14) <= 16
                      ? 3
                      : box.maxWidth >= 580
                      ? 2
                      : 1;
                  return Column(
                    children: [
                      for (int i = 0; i < items.length; i += columns) ...[
                        if (i != 0) const Divider(indent: 16, endIndent: 16),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (
                                int j = 0;
                                j < columns && i + j < items.length;
                                j++
                              ) ...[
                                if (j != 0)
                                  const VerticalDivider(
                                    width: 1,
                                    indent: 14,
                                    endIndent: 14,
                                  ),
                                Expanded(child: items[i + j]),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      );
    }

    for (final group in _groups.entries) {
      final items = <Widget>[];
      for (final entry in group.value.entries) {
        final child = remaining.where((w) => title(w) == entry.key).firstOrNull;
        if (child != null) {
          items.add(tile(context, child, entry.value));
          remaining.remove(child);
        }
      }
      addSection(group.key, items);
    }
    addSection('Другие настройки', [
      for (final child in remaining) tile(context, child, null),
    ]);
    if (!expressive) return FeatureBody(children: sections);
    void clear() {
      setState(search.clear);
      focus.requestFocus();
    }

    return CallbackShortcuts(
      bindings: {
        SingleActivator(
          LogicalKeyboardKey.keyF,
          control: !Platform.isMacOS,
          meta: Platform.isMacOS,
        ): () {
          focus.requestFocus();
          search.selection = TextSelection(
            baseOffset: 0,
            extentOffset: search.text.length,
          );
        },
        if (search.text.isNotEmpty)
          const SingleActivator(LogicalKeyboardKey.escape): clear,
      },
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        child: FeatureBody(
          children: [
            LayoutBuilder(
              builder: (context, box) {
                final input = TextField(
                  key: const ValueKey('settings-search'),
                  controller: search,
                  focusNode: focus,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) {
                    if (query.isNotEmpty && matches.length == 1) {
                      open(matches.single);
                    }
                  },
                  decoration: InputDecoration(
                    prefixIcon: const SvoiIcon(LucideIcons.search, size: 18),
                    hintText: 'Поиск по настройкам',
                    fillColor: appColors(context).surface,
                    border: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(28)),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(28)),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide(
                        color: appColors(context).accent,
                        width: 2,
                      ),
                    ),
                    suffixIcon: search.text.isEmpty
                        ? MediaQuery.sizeOf(context).width < 680
                              ? null
                              : const _SearchShortcut()
                        : IconButton(
                            onPressed: clear,
                            tooltip: 'Очистить поиск',
                            icon: const SvoiIcon(LucideIcons.x, size: 17),
                          ),
                  ),
                );
                if (box.maxWidth <
                    MediaQuery.textScalerOf(context).scale(630)) {
                  return input;
                }
                return Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Настройки',
                        style: TextStyle(
                          color: appColors(context).ink,
                          fontSize: 30,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.65,
                        ),
                      ),
                    ),
                    SizedBox(width: box.maxWidth * .56, child: input),
                  ],
                );
              },
            ),
            if (matches.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    children: [
                      const SurfaceIcon(LucideIcons.search),
                      const SizedBox(height: 12),
                      const Text(
                        'Разделов по этому запросу нет',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: clear,
                        child: const Text('Показать все настройки'),
                      ),
                    ],
                  ),
                ),
              ),
            if (sections.isNotEmpty)
              LayoutBuilder(
                builder: (context, box) {
                  final sideBySide =
                      sections.length == 3 &&
                      box.maxWidth >=
                          MediaQuery.textScalerOf(context).scale(880);
                  if (!sideBySide) {
                    return Column(
                      children: [
                        for (final section in sections)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 18),
                            child: section,
                          ),
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final section in sections) ...[
                        if (section != sections.first)
                          const SizedBox(width: 14),
                        Expanded(child: section),
                      ],
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.name, required this.items});
  final String name;
  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final color = switch (name) {
      'Приложение' => p.accent,
      'Сеть' => p.secondaryAccent,
      _ => p.muted,
    };
    return LayoutBuilder(
      builder: (context, box) {
        final stacked =
            box.maxWidth < MediaQuery.textScalerOf(context).scale(720);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 0, 12),
              child: Text(
                name,
                style: TextStyle(
                  color: color,
                  fontSize: 18,
                  letterSpacing: -.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            if (stacked)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, item) in items.indexed) ...[
                    if (i > 0) const SizedBox(height: 4),
                    _SettingPosition(
                      first: i == 0,
                      last: i == items.length - 1,
                      category: name,
                      vertical: true,
                      child: item,
                    ),
                  ],
                ],
              )
            else
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, item) in items.indexed) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(
                        child: _SettingPosition(
                          first: i == 0,
                          last: i == items.length - 1,
                          category: name,
                          vertical: false,
                          child: item,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SettingPosition extends InheritedWidget {
  const _SettingPosition({
    required this.first,
    required this.last,
    required this.vertical,
    required this.category,
    required super.child,
  });
  final bool first, last, vertical;
  final String category;
  @override
  bool updateShouldNotify(_SettingPosition oldWidget) =>
      oldWidget.first != first ||
      oldWidget.last != last ||
      oldWidget.vertical != vertical ||
      oldWidget.category != category;
}

class _SettingLink extends StatefulWidget {
  const _SettingLink({
    required super.key,
    required this.name,
    required this.icon,
    required this.summary,
    required this.onTap,
  });
  final String name;
  final IconData icon;
  final Widget? summary;
  final VoidCallback onTap;
  @override
  State<_SettingLink> createState() => _SettingLinkState();
}

class _SettingLinkState extends State<_SettingLink> {
  bool hover = false, focus = false, pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final place = context
        .dependOnInheritedWidgetOfExactType<_SettingPosition>()!;
    final prominent = hover || focus || pressed;
    final vertical = place.vertical;
    final network = place.category == 'Сеть';
    final system = place.category == 'Система';
    final ink = network
        ? p.secondaryAccent
        : system
        ? p.ink
        : p.accent;
    final tonal = network
        ? p.secondaryContainer
        : system
        ? p.raised
        : p.selected;
    final duration = connectionMotion(context);
    final height = vertical ? 102.0 : 82.0;
    final outer = Radius.circular(pressed ? 15 : 28);
    final inner = Radius.circular(prominent ? 20 : 7);
    final radius = BorderRadius.only(
      topLeft: place.first ? outer : inner,
      topRight: (vertical ? place.first : place.last) ? outer : inner,
      bottomLeft: (vertical ? place.last : place.first) ? outer : inner,
      bottomRight: place.last ? outer : inner,
    );
    return Material(
      color: prominent ? tonal : p.surface,
      animationDuration: duration,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(width: 2, color: focus ? ink : Colors.transparent),
      ),
      child: InkWell(
        onTap: widget.onTap,
        onHover: (value) => setState(() => hover = value),
        onFocusChange: (value) => setState(() => focus = value),
        onHighlightChanged: (value) => setState(() => pressed = value),
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        child: Container(
          constraints: BoxConstraints(minHeight: height),
          padding: EdgeInsets.symmetric(
            horizontal: vertical ? 16 : 12,
            vertical: 14,
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: duration,
                curve: Curves.easeOutCubic,
                width: vertical ? 46 : 38,
                height: vertical ? 46 : 38,
                decoration: BoxDecoration(
                  color: prominent ? ink : tonal,
                  borderRadius: BorderRadius.circular(
                    pressed
                        ? 10
                        : prominent
                        ? 22
                        : network
                        ? 24
                        : system
                        ? 10
                        : 16,
                  ),
                ),
                alignment: Alignment.center,
                child: SvoiIcon(
                  widget.icon,
                  size: vertical ? 23 : 20,
                  color: prominent ? p.canvas : ink,
                ),
              ),
              SizedBox(width: vertical ? 14 : 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.name,
                      style: TextStyle(
                        fontSize: vertical ? 16 : 14,
                        fontWeight: FontWeight.w600,
                        height: 1.28,
                      ),
                    ),
                    if (widget.summary != null) ...[
                      const SizedBox(height: 5),
                      DefaultTextStyle(
                        style: DefaultTextStyle.of(context).style.copyWith(
                          color: p.muted,
                          fontSize: 13,
                          height: 1.36,
                        ),
                        child: widget.summary!,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 4),
              AnimatedSlide(
                offset: prominent ? const Offset(.15, 0) : Offset.zero,
                duration: duration,
                curve: Curves.easeOutCubic,
                child: SvoiIcon(
                  LucideIcons.chevronRight,
                  size: 16,
                  color: prominent ? ink : p.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SettingsDetailPage extends StatelessWidget {
  const SettingsDetailPage({
    super.key,
    required this.title,
    required this.child,
  });
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final expressive = isExpressive(context);
    final page = Scaffold(
      appBar: AppBar(
        leading: Padding(
          padding: EdgeInsets.all(expressive ? 8 : 0),
          child: BackButton(
            style: expressive
                ? IconButton.styleFrom(
                    backgroundColor: appColors(context).raised,
                    foregroundColor: appColors(context).ink,
                  )
                : null,
            key: const ValueKey('settings-back'),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        titleSpacing: expressive ? 2 : null,
        title: Text(
          title,
          overflow: TextOverflow.ellipsis,
          style: expressive
              ? const TextStyle(fontWeight: FontWeight.w700, fontSize: 21)
              : null,
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(color: appColors(context).edge),
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: child is ScenarioManager || child is DnsTools
                ? child
                : FeatureBody(children: [child]),
          ),
        ),
      ),
    );
    if (!Platform.isWindows) return page;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        child: Scaffold(
          body: Column(
            children: [
              const DesktopTitlebar(),
              Expanded(child: page),
            ],
          ),
        ),
      ),
    );
  }
}
