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
    'Оформление':
        'тема стиль иконки amoled material expressive цвет светлая тёмная',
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
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsDetailPage(title: name, child: child),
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
    final p = appColors(context);
    final name = title(child);
    final expressive = isExpressive(context);
    return ListTile(
      tileColor: expressive ? p.surface : null,
      hoverColor: expressive ? p.accent.withValues(alpha: .07) : null,
      focusColor: expressive ? p.accent.withValues(alpha: .13) : null,
      key: ValueKey('settings-section-$name'),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(expressive ? 6 : 12),
      ),
      minLeadingWidth: 20,
      horizontalTitleGap: 10,
      leading: SurfaceIcon(icon(name)),
      title: Text(
        name,
        style: TextStyle(
          fontSize: expressive ? 14 : null,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: hint == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                hint,
                style: TextStyle(color: p.muted, fontSize: 12.5),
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
              color: expressive
                  ? appColors(context).canvas
                  : appColors(context).surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  isExpressive(context) ? 24 : 14,
                ),
                side: isExpressive(context)
                    ? BorderSide.none
                    : BorderSide(color: appColors(context).edge),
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
                        if (i != 0)
                          expressive
                              ? const SizedBox(height: 3)
                              : const Divider(indent: 16, endIndent: 16),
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
                                  expressive
                                      ? const SizedBox(width: 3)
                                      : const VerticalDivider(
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
            TextField(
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
                suffixIcon: search.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: clear,
                        tooltip: 'Очистить поиск',
                        icon: const SvoiIcon(LucideIcons.x, size: 17),
                      ),
              ),
            ),
            if (matches.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    children: [
                      const Text('Разделов по этому запросу нет'),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: clear,
                        child: const Text('Показать все настройки'),
                      ),
                    ],
                  ),
                ),
              ),
            ...sections,
          ],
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
        leading: BackButton(
          key: const ValueKey('settings-back'),
          onPressed: () => Navigator.of(context).maybePop(),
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
