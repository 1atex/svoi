part of 'main.dart';

class SettingsBody extends StatelessWidget {
  const SettingsBody({
    super.key,
    required this.children,
    this.actions = const {},
  });
  final List<Widget> children;
  final Map<String, VoidCallback> actions;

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
    'Автоматизация' => Icons.schedule,
    'Подписки' => Icons.link,
    'Общий профиль' => Icons.people_outline,
    'Подключение' => Icons.shield_outlined,
    'Обновления SVOI' => Icons.system_update_alt,
    'Сценарии' => Icons.layers_outlined,
    'Сетевые инструменты' => Icons.build_outlined,
    _ => Icons.info_outline,
  };

  static const _groups = {
    'Приложение': {
      'Оформление': 'Темы и стиль иконок',
      'Автоматизация': 'Запуск и обновления',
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
    },
  };

  Widget tile(BuildContext context, Widget child, String? hint) {
    final p = appColors(context);
    final name = title(child);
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
                style: TextStyle(color: p.muted, fontSize: 12.5),
              ),
            ),
      trailing: const SvoiIcon(Icons.chevron_right, size: 16),
      onTap:
          actions[name] ??
          () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SettingsDetailPage(title: name, child: child),
            ),
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final remaining = List<Widget>.of(children);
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
              color: appColors(context).surface,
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
    return FeatureBody(children: sections);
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
    final page = Scaffold(
      appBar: AppBar(
        leading: BackButton(
          key: const ValueKey('settings-back'),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(title, overflow: TextOverflow.ellipsis),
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
    return Scaffold(
      body: Column(
        children: [
          const DesktopTitlebar(),
          Expanded(child: page),
        ],
      ),
    );
  }
}
