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
    ProbeSettingsPanel _ => 'Проверка задержки',
    _ => 'Настройки',
  };

  IconData icon(String name) => switch (name) {
    'Оформление' => Icons.palette_outlined,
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

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      for (final (i, child) in children.indexed)
        Card(
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(i == 0 ? 26 : 6),
              bottom: Radius.circular(i == children.length - 1 ? 26 : 6),
            ),
          ),
          margin: const EdgeInsets.only(bottom: 3),
          child: ListTile(
            key: ValueKey('settings-section-${title(child)}'),
            minVerticalPadding: 16,
            leading: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: appColors(context).selected,
                borderRadius: BorderRadius.circular(15),
              ),
              child: SvoiIcon(
                icon(title(child)),
                color: appColors(context).accent,
                size: 21,
              ),
            ),
            title: Text(title(child)),
            trailing: const SvoiIcon(Icons.chevron_right, size: 20),
            onTap:
                actions[title(child)] ??
                () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: Text(title(child))),
                      body: SafeArea(child: FeatureBody(children: [child])),
                    ),
                  ),
                ),
          ),
        ),
    ],
  );
}
