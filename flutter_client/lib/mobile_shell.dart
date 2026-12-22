part of 'main.dart';

String mobileServerCount(int count) {
  final last = count % 10;
  final teen = count % 100 >= 11 && count % 100 <= 14;
  if (!teen && last == 1) return '$count сервер';
  if (!teen && last >= 2 && last <= 4) return '$count сервера';
  return '$count серверов';
}

class MobileShell extends StatefulWidget {
  const MobileShell({super.key, required this.c});
  final SvoiController c;
  @override
  State<MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends State<MobileShell> {
  MobileUpdateModel? updates;
  static const controls = MethodChannel('dev.svoi/quick');
  bool quickSelection = false;

  Future<void> openQuickSelection() async {
    if (await controls.invokeMethod<bool>('takeServers') != true || !mounted) {
      return;
    }
    Navigator.of(context).popUntil((route) => route.isFirst);
    await c.poll(force: true);
    if (!mounted) return;
    searchController.clear();
    setState(() {
      page = 1;
      quickSelection = true;
      search = '';
    });
  }

  @override
  void initState() {
    super.initState();
    if (c.api is AndroidBackend) {
      controls.setMethodCallHandler((call) async {
        if (call.method == 'available') await openQuickSelection();
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(openQuickSelection());
      });
      final directory = (c.api as AndroidBackend).directory;
      updates = MobileUpdateModel(
        releaseNotice: ReleaseNoticeStore(
          File('${directory.path}/release-notice.json'),
        ),
      )..start();
    }
  }

  int page = 0;
  String search = '';
  bool sortLatency = false;
  final searchController = TextEditingController();
  SvoiController get c => widget.c;
  @override
  void dispose() {
    if (c.api is AndroidBackend) controls.setMethodCallHandler(null);
    updates?.releaseNotice?.dispose();
    updates?.dispose();
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      ?updates,
      c.group,
      c.sessions,
      c.servers,
      c.subscriptions,
      c.selected,
      c.connection,
      c.connectionPhase,
      c.connectionIssue,
      c.message,
      c.busy,
      c.preferences,
      c.favorites,
      c.probing,
      c.probeProgress,
      c.probeRevision,
    ]),
    builder: (context, _) => OnboardingHost(
      store: updates?.releaseNotice,
      controller: c,
      platform: 'android',
      child: Theme(
        data: mobileTheme(Theme.of(context)),
        child: Scaffold(
          appBar: AppBar(
            title: page == 0
                ? FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.asset(
                            'assets/svoi-mark.png',
                            width: 34,
                            height: 34,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text(
                          'svoi',
                          style: TextStyle(
                            fontSize: 29,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1,
                          ),
                        ),
                        Text(
                          '·',
                          style: TextStyle(
                            color: appColors(context).accent,
                            fontSize: 29,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  )
                : Text(
                    [
                      'SVOI',
                      quickSelection ? 'Выберите сервер' : 'Серверы',
                      'Инструменты',
                      'Настройки',
                    ][page],
                  ),
            actions: [
              const CommunityButton(),
              if (updates?.available == true)
                IconButton(
                  tooltip: 'Доступно обновление SVOI',
                  onPressed: () => setState(() => page = 3),
                  icon: SvoiIcon(
                    Icons.system_update,
                    color: appColors(context).accent,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: IconButton.filledTonal(
                  tooltip: 'Импортировать подписку',
                  onPressed: c.busy.value
                      ? null
                      : () => importDialog(context, c),
                  icon: const SvoiIcon(Icons.add),
                ),
              ),
            ],
          ),
          bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(color: appColors(context).surface),
            child: NavigationBar(
              selectedIndex: page,
              onDestinationSelected: (i) => setState(() {
                page = i;
                quickSelection = false;
              }),
              destinations: const [
                NavigationDestination(
                  icon: SvoiIcon(LucideIcons.power, size: 22),
                  label: 'VPN',
                ),
                NavigationDestination(
                  icon: SvoiIcon(LucideIcons.globe, size: 22),
                  label: 'Серверы',
                ),
                NavigationDestination(
                  icon: SvoiIcon(LucideIcons.wrench, size: 22),
                  label: 'Инструменты',
                ),
                NavigationDestination(
                  icon: SvoiIcon(LucideIcons.settings2, size: 22),
                  label: 'Настройки',
                ),
              ],
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (updates?.releaseNotice != null)
                  ReleaseNoticeBanner(
                    store: updates!.releaseNotice!,
                    platform: 'android',
                    open: (uri) => windowChannel.invokeMethod<void>(
                      'openExternal',
                      uri.toString(),
                    ),
                  ),
                if (c.message.value.isNotEmpty)
                  MaterialBanner(
                    content: Text(c.message.value),
                    actions: [
                      TextButton(
                        onPressed: () => c.message.value = '',
                        child: const Text('Закрыть'),
                      ),
                    ],
                  ),
                Expanded(
                  child: switch (page) {
                    0 => home(),
                    1 => servers(),
                    2 => PortableToolsPage(c: c),
                    _ => settings(),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  Widget home() {
    final server = c.servers.value
        .where((s) => s.id == c.selected.value)
        .firstOrNull;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        if (server == null)
          MobilePanel(
            hero: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: SvoiIcon(
                    Icons.add_link_rounded,
                    color: appColors(context).accent,
                    size: 36,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  c.sessions.value.length > 1
                      ? 'В этом профиле нет серверов'
                      : 'Начните с подписки',
                  style: const TextStyle(
                    fontSize: 26,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  c.sessions.value.length > 1
                      ? 'Подписки каждого профиля хранятся отдельно. Выберите сохранённый профиль или добавьте подписку.'
                      : 'Вставьте ссылку от провайдера или перенесите профиль из SVOI на компьютере.',
                  style: TextStyle(
                    color: appColors(context).muted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: c.busy.value
                      ? null
                      : () => importDialog(context, c),
                  icon: const SvoiIcon(Icons.add),
                  label: const Text('Добавить подписку'),
                ),
                if (c.sessions.value.length > 1)
                  TextButton(
                    onPressed: openProfile,
                    child: const Text('Выбрать сохранённый профиль'),
                  ),
              ],
            ),
          )
        else
          MobileConnectionCard(
            c: c,
            server: server,
            onServer: () => setState(() => page = 1),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Подписки',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
              ),
            ),
            if (c.subscriptions.value.isNotEmpty)
              IconButton(
                tooltip: 'Обновить подписки',
                onPressed: c.busy.value ? null : c.refreshSubscriptions,
                icon: const SvoiIcon(Icons.refresh_rounded, size: 21),
              ),
            IconButton(
              tooltip: 'Добавить подписку',
              onPressed: c.busy.value ? null : () => importDialog(context, c),
              icon: const SvoiIcon(Icons.add_rounded, size: 21),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final source in c.subscriptions.value)
          TweenAnimationBuilder<double>(
            key: ValueKey("mobile-source-${source['id']}"),
            tween: Tween(begin: 0, end: 1),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            builder: (context, t, child) => Transform.translate(
              offset: Offset(0, 6 * (1 - t)),
              child: child,
            ),
            child: SubscriptionDropRegion(
              c: c,
              sourceId: source['id'].toString(),
              child: Card(
                child: ListTile(
                  leading: SubscriptionDragHandle(c: c, source: source),
                  title: Text(
                    subscriptionDisplayName(source),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(mobileServerCount(source['count'] ?? 0)),
                      if (subscriptionTraffic(subscriptionMetadata(source))
                          .isNotEmpty)
                        Text(subscriptionTraffic(subscriptionMetadata(source))),
                      if (subscriptionExpiry(subscriptionMetadata(source))
                          .isNotEmpty)
                        Text(subscriptionExpiry(subscriptionMetadata(source))),
                      if (subscriptionMetadata(source)['announcement'] != null)
                        Text(
                          subscriptionMetadata(
                            source,
                          )['announcement'].toString(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: appColors(context).accent),
                        ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        key: ValueKey('subscription-probe-${source['id']}'),
                        tooltip: 'Проверить задержку подписки',
                        icon: const SvoiIcon(Icons.network_check, size: 20),
                        onPressed:
                            c.probing.value ||
                                c.busy.value ||
                                c.connection.value['available'] != true
                            ? null
                            : () => c.probe(
                                c.servers.value
                                    .where(
                                      (s) =>
                                          s.json['subscriptionId'] ==
                                          source['id'],
                                    )
                                    .toList(),
                              ),
                      ),
                      const SvoiIcon(Icons.chevron_right_rounded, size: 20),
                    ],
                  ),
                  onTap: () => editSource(context, c, source),
                ),
              ),
            ),
          ),
        if (c.subscriptions.value.isEmpty)
          Text(
            'Здесь появятся ваши источники серверов.',
            style: TextStyle(color: appColors(context).muted, fontSize: 13),
          ),
      ],
    );
  }

  Widget servers() {
    final list = c.orderedServers(
      c.servers.value.where((s) => s.search.contains(search.toLowerCase())),
      latency: sortLatency,
    );
    if (!sortLatency) {
      final sourceIds = c.subscriptions.value.map((s) => s['id']).toList();
      final initial = {for (var i = 0; i < list.length; i++) list[i].id: i};
      list.sort((a, b) {
        final ai = sourceIds.indexOf(a.json['subscriptionId']);
        final bi = sourceIds.indexOf(b.json['subscriptionId']);
        final order = (ai < 0 ? sourceIds.length : ai).compareTo(
          bi < 0 ? sourceIds.length : bi,
        );
        return order != 0 ? order : initial[a.id]!.compareTo(initial[b.id]!);
      });
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: searchController,
            onChanged: (v) => setState(() => search = v),
            decoration: InputDecoration(
              prefixIcon: const SvoiIcon(Icons.search),
              hintText: 'Название, страна, адрес',
              suffixIcon: search.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Сбросить поиск',
                      onPressed: () => setState(() {
                        searchController.clear();
                        search = '';
                      }),
                      icon: const SvoiIcon(Icons.close),
                    ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text(
                mobileServerCount(list.length),
                style: TextStyle(color: appColors(context).muted),
              ),
              FilterChip(
                label: const Text('По пингу'),
                selected: sortLatency,
                onSelected: (v) => setState(() => sortLatency = v),
              ),
              TextButton.icon(
                onPressed: c.probing.value
                    ? c.cancelProbes
                    : c.busy.value ||
                          list.isEmpty ||
                          c.connection.value['available'] != true
                    ? null
                    : () => c.probe(list),
                icon: SvoiIcon(
                  c.probing.value ? Icons.stop : Icons.network_check,
                  size: 18,
                ),
                label: Text(c.probing.value ? 'Остановить' : 'Проверить пинг'),
              ),
            ],
          ),
        ),
        if (quickSelection || c.probeProgress.value.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Text(
              quickSelection
                  ? 'Нажмите на сервер для подключения'
                  : c.probeProgress.value,
              style: TextStyle(color: appColors(context).muted, fontSize: 12),
            ),
          ),
        Expanded(
          child: list.isEmpty
              ? SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          search.isNotEmpty
                              ? 'По запросу ничего не найдено'
                              : 'В выбранном профиле нет серверов',
                          textAlign: TextAlign.center,
                        ),
                        TextButton(
                          onPressed: () {
                            if (search.isNotEmpty) {
                              setState(() {
                                searchController.clear();
                                search = '';
                              });
                            } else {
                              openProfile();
                            }
                          },
                          child: Text(
                            search.isNotEmpty
                                ? 'Сбросить поиск'
                                : 'Выбрать профиль',
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final s = list[i];
                    final p = appColors(context);
                    final selected = s.id == c.selected.value;
                    final active =
                        c.connection.value['state'] == 'running' &&
                        c.connection.value['serverId'] == s.id;
                    final radius = BorderRadius.vertical(
                      top: Radius.circular(i == 0 ? 24 : 6),
                      bottom: Radius.circular(i == list.length - 1 ? 24 : 6),
                    );
                    return Card(
                      key: ValueKey('server-row-${s.id}'),
                      margin: const EdgeInsets.only(bottom: 3),
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: selected
                            ? BorderRadius.circular(26)
                            : radius,
                      ),
                      color: active
                          ? Color.alphaBlend(
                              p.success.withValues(alpha: .16),
                              p.surface,
                            )
                          : selected
                          ? p.selected
                          : p.surface,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        horizontalTitleGap: 10,
                        selected: selected,
                        selectedColor: active ? p.success : p.accent,
                        leading: CountryMark(country: s.country),
                        title: Text(
                          s.country.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(s.protocol),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            MobileProbeButton(c: c, server: s),
                            IconButton(
                              tooltip: 'Конфигурация',
                              icon: const SvoiIcon(Icons.code),
                              onPressed: () => showConfig(context, c, s),
                            ),
                          ],
                        ),
                        onTap: c.busy.value
                            ? null
                            : () async {
                                final connect = quickSelection;
                                setState(() => quickSelection = false);
                                await c.chooseMobileServer(
                                  s.id,
                                  connect: connect,
                                );
                                if (mounted) setState(() => page = 0);
                              },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  void openProfile() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Общий профиль')),
          body: SafeArea(
            child: ListenableBuilder(
              listenable: Listenable.merge([c.sessions, c.group, c.busy]),
              builder: (_, _) => profile(),
            ),
          ),
        ),
      ),
    );
  }

  Widget profile() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text(
        'Сохранённые профили',
        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 16),
      const Text(
        'Активен один профиль. При переключении VPN отключается; подписки остаются в своём профиле.',
      ),
      const SizedBox(height: 12),
      for (final (index, s) in c.sessions.value.indexed)
        Card(
          child: ListTile(
            leading: SvoiIcon(
              s['token'] == c.api.token
                  ? Icons.check_circle
                  : Icons.account_circle_outlined,
            ),
            title: Text('${s['name']} · ${index + 1}'),
            subtitle: Text(
              [
                if (s['token'] == c.api.token) 'Активный профиль',
                if (s.containsKey('serverCount'))
                  'Серверов: ${s['serverCount']} · подписок: ${s['subscriptionCount']}'
                else
                  'Открыть сохранённый профиль',
                if (s['sources']?.toString().isNotEmpty == true)
                  s['sources'].toString(),
              ].join('\n'),
            ),
            selected: s['token'] == c.api.token,
            onTap: c.busy.value || s['token'] == c.api.token
                ? null
                : () => c.switchProfile(s['token'] as String),
          ),
        ),
      const SizedBox(height: 24),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const SvoiIcon(Icons.fingerprint),
        title: const Text('HWID и данные устройства'),
        subtitle: const Text('Что отправлять при загрузке подписок'),
        trailing: const SvoiIcon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => MobileIdentityPage(c: c)),
        ),
      ),
      const SizedBox(height: 16),
      const Text(
        'Перенос подписок между ПК и телефоном. Код содержит доступ к подпискам; передавайте его только получателю.',
      ),
      const SizedBox(height: 20),
      FilledButton.icon(
        onPressed: c.busy.value ? null : () => importDialog(context, c),
        icon: const SvoiIcon(Icons.download),
        label: const Text('Получить профиль'),
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: c.busy.value
            ? null
            : () => c.action(() async {
                final result = await c.api.request(
                  'transfer/export',
                  method: 'POST',
                );
                await Clipboard.setData(
                  ClipboardData(text: result['code'] as String),
                );
                c.message.value = 'Код профиля скопирован';
              }),
        icon: const SvoiIcon(Icons.copy),
        label: const Text('Скопировать код переноса'),
      ),
    ],
  );
  Widget settings() => SettingsBody(
    actions: {'Общий профиль': openProfile},
    children: [
      Section(
        'Общий профиль',
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const SvoiIcon(Icons.people_outline),
            title: const Text('Профили и перенос'),
            subtitle: const Text('Подписки, HWID и данные устройства'),
            trailing: const SvoiIcon(Icons.chevron_right),
            onTap: openProfile,
          ),
        ],
      ),
      const AppearancePanel(),
      Section(
        'Подписки',
        children: [
          ValueListenableBuilder(
            valueListenable: c.preferences,
            builder: (context, prefs, _) => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Обновлять подписки при запуске'),
              value: prefs['autoRefresh'] == true,
              onChanged: (v) => c.settings({'autoRefresh': v}),
            ),
          ),
        ],
      ),
      Section(
        'Подключение',
        children: [
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: SvoiIcon(Icons.widgets_outlined),
            title: Text('Быстрый доступ'),
            subtitle: Text(
              'Добавьте виджет SVOI на главный экран или плитку SVOI VPN в шторку. Сменить сервер можно из уведомления VPN.',
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const SvoiIcon(Icons.apps),
            title: const Text('Приложения через VPN'),
            subtitle: const Text('Все, выбранные или исключения'),
            trailing: const SvoiIcon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => AndroidAppsPage(c: c)),
            ),
          ),
        ],
      ),
      ProbeSettingsPanel(c: c),
      Section(
        'Обновления SVOI',
        children: [
          if (updates != null)
            MobileUpdatesPanel(model: updates!)
          else
            const Text('SVOI для Android'),
          const SizedBox(height: 12),
          const Text(
            'Обновление устанавливается через системное окно Android. Подписки и настройки сохраняются.',
          ),
        ],
      ),
    ],
  );
}

class AndroidAppsPage extends StatefulWidget {
  const AndroidAppsPage({super.key, required this.c});
  final SvoiController c;
  @override
  State<AndroidAppsPage> createState() => _AndroidAppsPageState();
}

class _AndroidAppsPageState extends State<AndroidAppsPage> {
  List<dynamic> apps = [];
  Set<String> selected = {};
  String mode = 'all', error = '';
  bool loading = true;
  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load() async {
    try {
      final route = await widget.c.api.request('android/routing');
      final result = await widget.c.api.request('android/apps');
      if (mounted) {
        setState(() {
          mode = route['mode'] as String;
          selected = Set<String>.from(route['packages']);
          apps = result['apps'] as List;
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Приложения через VPN')),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: DropdownButtonFormField<String>(
                  initialValue: mode,
                  items: const [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text('Все приложения'),
                    ),
                    DropdownMenuItem(
                      value: 'include',
                      child: Text('Только выбранные'),
                    ),
                    DropdownMenuItem(
                      value: 'exclude',
                      child: Text('Все, кроме выбранных'),
                    ),
                  ],
                  onChanged: (v) => setState(() => mode = v!),
                ),
              ),
              if (error.isNotEmpty) Text(error),
              Expanded(
                child: ListView.builder(
                  itemCount: apps.length,
                  itemBuilder: (context, i) {
                    final a = apps[i] as Map;
                    return CheckboxListTile(
                      title: Text(a['name'] as String),
                      subtitle: Text(a['package'] as String),
                      value: selected.contains(a['package']),
                      onChanged: mode == 'all'
                          ? null
                          : (v) => setState(() {
                              if (v == true) {
                                selected.add(a['package'] as String);
                              } else {
                                selected.remove(a['package']);
                              }
                            }),
                    );
                  },
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton(
                    onPressed: () async {
                      try {
                        await widget.c.api.request(
                          'android/routing',
                          method: 'PUT',
                          body: {'mode': mode, 'packages': selected.toList()},
                        );
                        if (context.mounted) {
                          widget.c.message.value = 'Правила сохранены. Переподключите VPN, чтобы применить.';
                          Navigator.pop(context);
                        }
                      } catch (e) {
                        setState(() => error = e.toString());
                      }
                    },
                    child: const Text('Сохранить'),
                  ),
                ),
              ),
            ],
          ),
  );
}
