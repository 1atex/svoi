part of 'main.dart';

class _ToolSurface extends StatelessWidget {
  const _ToolSurface({
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(24),
    this.shape = const BorderRadius.all(Radius.circular(28)),
  });
  final Widget child;
  final Color? color;
  final EdgeInsets padding;
  final BorderRadius shape;
  @override
  Widget build(BuildContext context) {
    if (!isExpressive(context)) return Panel(child: child);
    return Material(
      color: color ?? appColors(context).surface,
      animationDuration: connectionMotion(context),
      shape: RoundedRectangleBorder(borderRadius: shape),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}

ButtonStyle _toolAction(
  BuildContext context, {
  PanelFill? secondary,
  bool active = false,
}) {
  final p = appColors(context);
  return FilledButton.styleFrom(
    minimumSize: const Size(0, 48),
    padding: const EdgeInsets.symmetric(horizontal: 21, vertical: 10),
    backgroundColor: secondary == null
        ? p.accent
        : secondary == PanelFill.mint
        ? secondary.surface(p)
        : p.secondaryContainer,
    foregroundColor: secondary == null
        ? p.onAccent
        : secondary == PanelFill.mint
        ? secondary.tone(p)
        : p.secondaryAccent,
    textStyle: const TextStyle(
      fontFamily: 'Segoe UI',
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    animationDuration: connectionMotion(context),
  ).copyWith(
    shape: WidgetStateProperty.resolveWith(
      (states) => RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          states.contains(WidgetState.pressed)
              ? 10
              : active
              ? 16
              : 26,
        ),
      ),
    ),
  );
}

class _ToolHeading extends StatelessWidget {
  const _ToolHeading(this.title, this.icon, {this.color, this.action});
  final String title;
  final IconData icon;
  final Color? color;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final tone = color ?? appColors(context).accent;
    return Row(
      children: [
        AnimatedContainer(
          duration: connectionMotion(context),
          height: 36,
          width: 36,
          decoration: BoxDecoration(
            color: tone.withValues(alpha: .12),
            borderRadius: BorderRadius.circular(13),
          ),
          alignment: Alignment.center,
          child: SvoiIcon(icon, color: tone, size: 19),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ),
        if (action != null) ...[const SizedBox(width: 6), action!],
      ],
    );
  }
}

class _ToolNote extends StatelessWidget {
  const _ToolNote(
    this.text, {
    this.icon = LucideIcons.info,
    this.center = false,
  });
  final String text;
  final IconData icon;
  final bool center;

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final color = p.muted;
    final glyph = SvoiIcon(icon, color: color, size: center ? 24 : 16);
    final label = Text(
      text,
      textAlign: center ? TextAlign.center : TextAlign.start,
      style: TextStyle(color: color, fontSize: 12.5, height: 1.5),
    );
    return Container(
      padding: EdgeInsets.symmetric(vertical: center ? 24 : 12, horizontal: 16),
      decoration: BoxDecoration(
        color: Color.lerp(p.canvas, p.surface, .35),
        borderRadius: BorderRadius.circular(16),
      ),
      child: center
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [glyph, const SizedBox(height: 10), label],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(padding: const EdgeInsets.only(top: 2), child: glyph),
                const SizedBox(width: 10),
                Expanded(child: label),
              ],
            ),
    );
  }
}

class NetworkToolsPage extends StatelessWidget {
  const NetworkToolsPage({super.key, required this.c});
  final SvoiController c;
  static const tools = [
    ('Скорость', LucideIcons.gauge),
    ('Проверить сайт', LucideIcons.globe),
    ('DNS', Icons.dns_outlined),
  ];
  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: tools.length,
    child: LayoutBuilder(
      builder: (context, box) {
        final tabs = DefaultTabController.of(context);
        final expressive = isExpressive(context);
        final p = appColors(context);
        final content = TabBarView(
          children: [
            SpeedTools(c: c),
            SiteCheckPanel(c: c),
            Platform.isWindows ? DnsTools(c: c) : DnsComparePanel(c: c),
          ],
        );
        final wide =
            box.maxWidth >= 940 &&
            MediaQuery.textScalerOf(context).scale(14) < 18;
        return Flex(
          direction: wide ? Axis.horizontal : Axis.vertical,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!wide)
              TabBar(
                indicatorSize: isExpressive(context)
                    ? TabBarIndicatorSize.tab
                    : null,
                dividerColor: isExpressive(context) ? Colors.transparent : null,
                indicator: isExpressive(context)
                    ? BoxDecoration(
                        color: p.selected,
                        borderRadius: BorderRadius.circular(24),
                      )
                    : null,
                padding: isExpressive(context)
                    ? const EdgeInsets.fromLTRB(18, 10, 18, 0)
                    : null,
                tabs: [
                  for (final tool in tools)
                    Tab(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isExpressive(context) &&
                              box.maxWidth >= 710 &&
                              MediaQuery.textScalerOf(context).scale(14) <=
                                  17) ...[
                            SvoiIcon(tool.$2, size: 16),
                            const SizedBox(width: 8),
                          ],
                          Flexible(
                            child: Text(
                              tool.$1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              )
            else ...[
              SizedBox(
                width: 194,
                child: ListenableBuilder(
                  listenable: tabs,
                  builder: (context, _) => ListView(
                    padding: const EdgeInsets.fromLTRB(12, 26, 12, 12),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 12, bottom: 16),
                        child: expressive
                            ? const Text(
                                'Диагностика',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              )
                            : const Eyebrow('ДИАГНОСТИКА'),
                      ),
                      for (final (i, tool) in tools.indexed)
                        Padding(
                          padding: EdgeInsets.only(bottom: expressive ? 3 : 6),
                          child: Material(
                            animationDuration: connectionMotion(context),
                            color: tabs.index == i
                                ? p.selected
                                : expressive
                                ? p.surface
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(
                              isExpressive(context)
                                  ? (tabs.index == i ? 24 : 14)
                                  : 9,
                            ),
                            child: ListTile(
                              minTileHeight: expressive ? 52 : 44,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              horizontalTitleGap: 10,
                              minLeadingWidth: 18,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  isExpressive(context)
                                      ? (tabs.index == i ? 24 : 14)
                                      : 9,
                                ),
                              ),
                              leading: AnimatedScale(
                                scale: expressive && tabs.index == i ? 1.13 : 1,
                                duration: connectionMotion(context),
                                curve: Curves.easeOutCubic,
                                child: SvoiIcon(
                                  tool.$2,
                                  size: 17,
                                  color: tabs.index == i ? p.accent : p.muted,
                                ),
                              ),
                              selected: tabs.index == i,
                              title: Text(
                                tool.$1,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: tabs.index == i ? p.accent : p.ink,
                                ),
                              ),
                              onTap: () => tabs.animateTo(i),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const VerticalDivider(width: 1),
            ],
            Expanded(child: content),
          ],
        );
      },
    ),
  );
}

class SiteCheckPanel extends StatefulWidget {
  const SiteCheckPanel({super.key, required this.c});
  final SvoiController c;
  @override
  State<SiteCheckPanel> createState() => _SiteCheckPanelState();
}

class _SiteCheckPanelState extends State<SiteCheckPanel> {
  final input = TextEditingController();
  final requests = <RequestCancellation>[];
  final results = <String, Map<String, dynamic>>{};
  bool working = false;
  int generation = 0;
  String error = '', serverId = '', routeKey = '', testedHost = '';
  SvoiController get c => widget.c;
  @override
  void initState() {
    super.initState();
    c.connection.addListener(routeChanged);
    c.foreground.addListener(visibilityChanged);
    c.servers.addListener(serversChanged);
    serverId = c.connection.value['state'] == 'running'
        ? c.connection.value['serverId'] ?? c.selected.value
        : c.selected.value;
    if (!availableServer(serverId)) serverId = '';
    routeKey = currentRoute;
  }

  String get currentRoute =>
      '${c.connection.value['core']}/${c.connection.value['state']}/${c.connection.value['serverId']}/${c.connection.value['startedAt']}';

  bool availableServer(String id) =>
      c.servers.value.any((s) => s.id == id && s.availableForCore);

  void serversChanged() {
    if (serverId.isNotEmpty && !availableServer(serverId)) {
      if (working) stop();
      if (mounted) {
        setState(() {
          serverId = '';
          results.clear();
        });
      }
    }
  }

  void routeChanged() {
    if (currentRoute != routeKey) {
      routeKey = currentRoute;
      if (working) stop();
      if (mounted) setState(() => results.clear());
    }
  }

  void visibilityChanged() {
    if (!c.visible && working) stop();
  }

  void stop() {
    generation++;
    for (final r in requests) {
      r.cancel();
    }
    requests.clear();
    if (mounted) setState(() => working = false);
  }

  @override
  void dispose() {
    generation++;
    for (final r in requests) {
      r.cancel();
    }
    c.connection.removeListener(routeChanged);
    c.foreground.removeListener(visibilityChanged);
    c.servers.removeListener(serversChanged);
    input.dispose();
    super.dispose();
  }

  Future<void> run() async {
    if (working) return;
    final raw = input.text.trim();
    final uri = Uri.tryParse(raw.contains('://') ? raw : 'https://$raw');
    if (uri == null ||
        uri.host.isEmpty ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.userInfo.isNotEmpty) {
      setState(
        () => error = 'Введите адрес сайта, например https://youtube.com',
      );
      return;
    }
    if (serverId.isNotEmpty && !availableServer(serverId)) {
      setState(
        () => error = 'Выбранный профиль недоступен для текущего ядра. Выберите доступный профиль.',
      );
      return;
    }
    if (!availableServer(serverId)) {
      serverId = c.selected.value;
    }
    if (!availableServer(serverId)) serverId = '';
    final routeServerId = serverId;
    c.cancelProbes();
    final own = ++generation;
    setState(() {
      working = true;
      error = '';
      results.clear();
      testedHost = uri.host;
    });
    Future<void> check(String route) async {
      final r = RequestCancellation();
      requests.add(r);
      try {
        final data = await c.api.request(
          'tools/site',
          method: 'POST',
          body: {
            'url': uri.toString(),
            'route': route,
            'serverId': routeServerId,
          },
          cancellation: r,
        );
        if (mounted && own == generation) setState(() => results[route] = data);
      } catch (e) {
        if (mounted && own == generation) {
          setState(() => results[route] = {'error': e.toString()});
        }
      } finally {
        requests.remove(r);
      }
    }

    await Future.wait([
      check('direct'),
      if (routeServerId.isNotEmpty) check('profile'),
    ]);
    if (mounted && own == generation) setState(() => working = false);
  }

  void clearResults() {
    if (results.isNotEmpty || error.isNotEmpty) {
      setState(() {
        results.clear();
        error = '';
      });
    }
  }

  bool? resultOK(String route) {
    final steps = results[route]?['steps'] as List?;
    return steps == null
        ? null
        : steps.isNotEmpty && (steps.last as Map)['ok'] == true;
  }

  String get summary {
    final direct = resultOK('direct'), profile = resultOK('profile');
    final rejections = <String>[];
    for (final route in ['direct', 'profile']) {
      final steps = results[route]?['steps'] as List? ?? [];
      if (steps.isNotEmpty &&
          steps.last['responded'] == true &&
          steps.last['ok'] != true) {
        rejections.add(
          '${route == 'direct' ? 'Напрямую' : 'Через профиль'}: ${steps.last['detail']}',
        );
      }
    }
    if (rejections.isNotEmpty) {
      return '${rejections.join('. ')}. Сеть до сайта доступна; попробуйте открыть его в браузере. Ответ приложения может отличаться.';
    }
    if (direct == true && profile == true) {
      return 'Сайт ответил по обоим маршрутам.';
    }
    if (direct == false && profile == true) {
      return 'Через профиль сайт отвечает, напрямую — нет. Используйте этот профиль и проверьте DNS вашей сети.';
    }
    if (direct == true && profile == false) {
      return 'Напрямую сайт отвечает, через профиль — нет. Попробуйте другой сервер или добавьте сайт в исключения.';
    }
    if (direct == false && profile == false) {
      return 'Оба запроса не прошли. Проверьте интернет и адрес сайта; сайт также может быть временно недоступен.';
    }
    return 'Результаты относятся только к указанному адресу и текущей проверке.';
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([c.servers, c.connection]),
    builder: (context, _) => FeatureBody(
      children: [
        Section(
          'Доступность сайта',
          subtitle: 'Напрямую проверим DNS, TCP и HTTP(S). Через профиль проверим HTTP(S) с учётом правил маршрутизации.',
          children: [
            TextField(
              key: const ValueKey('site-url'),
              controller: input,
              enabled: !working,
              onSubmitted: (_) => run(),
              onChanged: (_) => clearResults(),
              decoration: InputDecoration(
                prefixIcon: const SvoiIcon(LucideIcons.globe, size: 17),
                labelText: 'Адрес сайта',
                hintText: 'https://youtube.com',
                errorText: error.isEmpty ? null : error,
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: ValueKey('site-server-$serverId'),
              initialValue: availableServer(serverId) ? serverId : null,
              isExpanded: true,
              decoration: const InputDecoration(
                prefixIcon: SvoiIcon(Icons.dns_outlined, size: 17),
                labelText: 'Профиль для сравнения',
              ),
              items: [
                for (final s in c.servers.value.where(
                  (s) => s.availableForCore,
                ))
                  DropdownMenuItem(
                    value: s.id,
                    child: Text(
                      s.country.title,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: working
                  ? null
                  : (v) {
                      if (v != null && !availableServer(v)) return;
                      setState(() {
                        serverId = v ?? '';
                        results.clear();
                      });
                    },
            ),
            if (c.connection.value['state'] == 'running' &&
                c.connection.value['mode'] == 'tun' &&
                c.connection.value['serverId'] != serverId)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Работает TUN. Для сравнения другого профиля отключите VPN.',
                      style: TextStyle(color: appColors(context).accent),
                    ),
                    TextButton(
                      onPressed:
                          working ||
                              !availableServer(
                                c.connection.value['serverId']?.toString() ??
                                    '',
                              )
                          ? null
                          : () => setState(() {
                              serverId = c.connection.value['serverId'] ?? '';
                              results.clear();
                            }),
                      child: const Text('Выбрать активный сервер'),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                style: isExpressive(context)
                    ? _toolAction(context, active: working)
                    : null,
                onPressed: working ? stop : run,
                icon: SvoiIcon(
                  working ? LucideIcons.square : LucideIcons.search,
                  size: 16,
                ),
                label: Text(working ? 'Остановить' : 'Проверить сайт'),
              ),
            ),
            if (working || results.isNotEmpty) const SizedBox(height: 16),
            if (working) const LinearProgressIndicator(),
            if (!working && results.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  summary,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                  ),
                ),
              ),
            for (final route in ['direct', 'profile'])
              if (results.containsKey(route)) ...[
                if (isExpressive(context))
                  _ToolHeading(
                    route == 'direct' ? 'Напрямую' : 'Через профиль',
                    route == 'direct'
                        ? LucideIcons.monitor
                        : LucideIcons.layers,
                    color: route == 'direct'
                        ? appColors(context).secondaryAccent
                        : appColors(context).accent,
                  )
                else
                  Text(
                    route == 'direct' ? 'Напрямую' : 'Через профиль',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                if (results[route]!['label'] != null)
                  Text(
                    results[route]!['label'].toString(),
                    style: TextStyle(
                      color: appColors(context).muted,
                      fontSize: 12,
                    ),
                  ),
                if (results[route]!['error'] != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      results[route]!['error'].toString(),
                      style: TextStyle(color: appColors(context).error),
                    ),
                  ),
                for (final raw in results[route]!['steps'] as List? ?? [])
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: SvoiIcon(
                      raw['ok'] == true ? LucideIcons.check : LucideIcons.info,
                      color: raw['ok'] == true
                          ? appColors(context).success
                          : appColors(context).accent,
                      size: 18,
                    ),
                    title: Text('${raw['name']} · ${raw['ms']} мс'),
                    subtitle: Text(raw['detail'].toString()),
                  ),
                const Divider(height: 24),
              ],
            if (resultOK('direct') == true &&
                resultOK('profile') == false &&
                !((results['profile']?['steps'] as List? ?? [])
                        .lastOrNull?['responded'] ==
                    true))
              TextButton.icon(
                onPressed: () async {
                  if (!await confirmAction(
                    context,
                    'Открывать $testedHost напрямую?',
                    'Домен и поддомены будут обходить VPN. Для работающего соединения потребуется применить правила заново.',
                  )) {
                    return;
                  }
                  await c.settings({
                    'directDomains': [
                      ...List<String>.from(
                        c.preferences.value['directDomains'] ?? [],
                      ),
                      testedHost,
                    ],
                  });
                  if (context.mounted && c.message.value.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Исключение сохранено. Примените правила на экране подключения.',
                        ),
                      ),
                    );
                  }
                },
                icon: const SvoiIcon(LucideIcons.arrowUpRight, size: 16),
                label: const Text('Добавить сайт в исключения'),
              ),
            Text(
              'Профиль может направить запрос в обход VPN. Для проверки другого профиля отключите TUN.',
              style: TextStyle(
                color: appColors(context).muted,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
