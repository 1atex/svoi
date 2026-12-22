part of 'main.dart';

Future<void> showTrafficRules(
  BuildContext context,
  SvoiController c, {
  int tab = 0,
}) => Platform.isLinux
    ? showDesktopSheet(context, 'Сайты напрямую', DirectSitesPanel(c: c))
    : showDesktopSheet(
        context,
        'Правила трафика',
        DefaultTabController(
          length: 2,
          initialIndex: tab,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(18, 12, 18, 0),
                child: _WindowTabs([
                  (LucideIcons.appWindow, 'Приложения'),
                  (LucideIcons.globe, 'Сайты напрямую'),
                ]),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    RoutingPage(c: c),
                    DirectSitesPanel(c: c),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

class DirectSitesPanel extends StatefulWidget {
  const DirectSitesPanel({super.key, required this.c});
  final SvoiController c;
  @override
  State<DirectSitesPanel> createState() => _DirectSitesPanelState();
}

class _DirectSitesPanelState extends State<DirectSitesPanel> {
  final input = TextEditingController();
  String error = '';
  SvoiController get c => widget.c;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> add() async {
    var domain = input.text.trim().toLowerCase();
    if (domain.contains('://')) domain = Uri.tryParse(domain)?.host ?? domain;
    if (domain.isEmpty || c.busy.value) return;
    if (List<String>.from(c.preferences.value['directDomains'] ?? [])
        .contains(domain)) {
      setState(() => error = 'Этот домен уже в списке.');
      return;
    }
    await c.settings({
      'directDomains': [
        ...List<String>.from(c.preferences.value['directDomains'] ?? []),
        domain,
      ],
    });
    if (!mounted) return;
    setState(() => error = c.message.value);
    if (error.isEmpty) input.clear();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([c.preferences, c.busy, c.connection]),
    builder: (context, _) {
      final domains = List<String>.from(
        c.preferences.value['directDomains'] ?? [],
      );
      return FeatureBody(
        children: [
          Section(
            'Сайты напрямую',
            subtitle: 'Домен и поддомены откроются без VPN. Исключения важнее правил подписки. DNS может остаться в профиле.',
            children: [
              LayoutBuilder(
                builder: (context, bounds) {
                  final domainInput = TextField(
                    autocorrect: false,
                    keyboardType: TextInputType.url,
                    onChanged: (_) {
                      if (error.isNotEmpty) setState(() => error = '');
                    },
                    key: const ValueKey('direct-domain'),
                    controller: input,
                    enabled: !c.busy.value,
                    onSubmitted: (_) => add(),
                    decoration: InputDecoration(
                      prefixIcon: const SvoiIcon(LucideIcons.globe, size: 17),
                      labelText: 'Домен сайта',
                      hintText: 'yandex.ru',
                      errorText: error.isEmpty ? null : error,
                      errorMaxLines: 3,
                    ),
                  );
                  final addButton = FilledButton.icon(
                    onPressed: c.busy.value ? null : add,
                    icon: const SvoiIcon(LucideIcons.plus, size: 16),
                    label: const Text('Добавить исключение'),
                  );
                  if (isExpressive(context) &&
                      bounds.maxWidth >=
                          MediaQuery.textScalerOf(context).scale(490)) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: domainInput),
                        const SizedBox(width: 12),
                        addButton,
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      domainInput,
                      const SizedBox(height: 12),
                      addButton,
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
              if (domains.isEmpty)
                Text(
                  'Список пуст. Все сайты используют маршруты профиля.',
                  style: TextStyle(color: appColors(context).muted),
                ),
              for (final domain in domains)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Material(
                    color: isExpressive(context)
                        ? appColors(context).canvas
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    child: ListTile(
                      contentPadding: isExpressive(context)
                          ? const EdgeInsets.only(left: 14, right: 6)
                          : EdgeInsets.zero,
                      title: Text(domain),
                      leading: const SvoiIcon(LucideIcons.globe, size: 16),
                      trailing: IconButton(
                        tooltip: 'Удалить исключение $domain',
                        onPressed: c.busy.value
                            ? null
                            : () => c.settings({
                                'directDomains': domains
                                    .where((d) => d != domain)
                                    .toList(),
                              }),
                        icon: const SvoiIcon(LucideIcons.x, size: 18),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Text(
                c.connection.value['state'] == 'running'
                    ? 'Для применения изменений нажмите «Переключиться» на экране подключения.'
                    : 'Изменения применятся при следующем подключении.',
                style: TextStyle(color: appColors(context).muted),
              ),
            ],
          ),
        ],
      );
    },
  );
}
