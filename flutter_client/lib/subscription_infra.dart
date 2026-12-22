part of 'main.dart';

class DevModeSwitch extends StatelessWidget {
  const DevModeSwitch({super.key, required this.c});
  final SvoiController c;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: c.preferences,
    builder: (context, p, _) => SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Анализ подписок'),
      subtitle: const Text(
        'Кнопка «Инфраструктура» рядом с подпиской. Сравнение с предыдущим обновлением хранится на этом компьютере.',
      ),
      value: p['devMode'] == true,
      onChanged: (v) => c.settings({'devMode': v}),
    ),
  );
}

typedef InfraMap = Map<String, dynamic>;

class SubscriptionInfra extends StatefulWidget {
  const SubscriptionInfra({super.key, required this.c, required this.source});
  final SvoiController c;
  final InfraMap source;
  @override
  State<SubscriptionInfra> createState() => _SubscriptionInfraState();
}

class _SubscriptionInfraState extends State<SubscriptionInfra>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  String error = '', query = '', core = '', protocol = '';
  bool loading = true, compared = false, changes = false, reused = false;
  final addresses = <String, Set<String>>{};
  List<InfraMap> rows = [];
  List<String> stale = [];
  final search = TextEditingController();
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  String identity(InfraMap r) => jsonEncode([
    for (final key in [
      'core',
      'host',
      'port',
      'protocol',
      'network',
      'security',
      'sni',
    ])
      r[key],
  ]);
  Future<void> load() async {
    setState(() {
      loading = true;
      error = '';
    });
    try {
      final data = await widget.c.api.request(
        'library/infra?id=${Uri.encodeComponent(widget.source['id'].toString())}',
      );
      if (!mounted) return;
      final history = await widget.c.api.request(
        'library/history?id=${Uri.encodeComponent(widget.source['id'].toString())}',
      );
      if (!mounted) return;
      addresses.clear();
      for (final item in List<InfraMap>.from(history['entries'] ?? [])) {
        if (item['host'] != item['ip']) {
          addresses
              .putIfAbsent(item['host'] as String, () => <String>{})
              .add(item['ip'] as String);
        }
      }
      Map<String, InfraMap> byId(String key) => {
        for (final r in List<InfraMap>.from(data[key] ?? [])) identity(r): r,
      };
      final current = byId('current'), old = byId('previous');
      compared = old.isNotEmpty;
      stale = List<String>.from(data['stale'] ?? []);
      rows = [
        for (final e in current.entries)
          {
            ...e.value,
            if (compared && !old.containsKey(e.key))
              'change': 'Добавлен'
            else if (compared && old[e.key]?['count'] != e.value['count']) ...{
              'change': 'Изменён',
              'previousCount': old[e.key]?['count'],
            },
          },
        for (final e in old.entries)
          if (!current.containsKey(e.key)) {...e.value, 'change': 'Удалён'},
      ];
      changes = false;
      reused = false;
      core = '';
      protocol = '';
      query = '';
      search.clear();
    } catch (e) {
      if (mounted) error = e.toString();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _showHost(
    BuildContext context,
    InfraMap r,
    String endpoint,
    String protocol,
  ) {
    final host = r['host'];
    final others = rows
        .where((e) => e != r && e['host'] == host && e['change'] != 'Удалён')
        .map(
          (e) =>
              "${e['port']} · ${ServerEntry.protocolName(e['protocol'])} · ${coreLabel(e['core'])} · ${e['network']} · ${e['security']}",
        )
        .toSet();
    return showDialog<void>(
      context: context,
      builder: (ctx) => _SvoiDialog(
        scrollable: true,
        title: SheetTitle(
          'Сведения о хосте',
          LucideIcons.network,
          subtitle: protocol,
        ),
        content: SizedBox(
          width: 470,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              _WindowTextPanel(
                [endpoint, if (r['sni'] != null) 'SNI  ${r['sni']}'].join('\n'),
                label: 'Хост и порт',
              ),
              _WindowTextPanel(
                others.isEmpty ? 'Нет других записей' : others.join('\n'),
                label: 'Другие записи хоста во всех ядрах',
              ),
              if (addresses.containsKey(host))
                _WindowTextPanel(
                  addresses[host]!.join('\n'),
                  label: 'IP из истории DNS',
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = appColors(context);
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error.isNotEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error),
              TextButton(onPressed: load, child: const Text('Повторить')),
            ],
          ),
        ),
      );
    }
    final expressive = isExpressive(context);
    final narrow =
        MediaQuery.sizeOf(context).width < 660 ||
        MediaQuery.textScalerOf(context).scale(14) > 18;
    final cores = [
      for (final key in ['', 'xray', 'sing-box', 'mihomo'])
        if (key.isEmpty || rows.any((r) => r['core'] == key)) key,
    ];
    final counts = <String, int>{}, mix = <String, int>{};
    final ports = <int>{};
    for (final r in rows) {
      if (r['change'] == 'Удалён' || core.isNotEmpty && r['core'] != core) {
        continue;
      }
      final host = r['host'] as String,
          k = r['protocol'] as String,
          n = r['count'] as int;
      counts[host] = (counts[host] ?? 0) + n;
      mix[k] = (mix[k] ?? 0) + n;
      ports.add(r['port'] as int);
    }
    final total = mix.values.fold(0, (a, b) => a + b);
    final diff = rows
        .where(
          (r) => r['change'] != null && (core.isEmpty || r['core'] == core),
        )
        .length;
    final visible = rows
        .where(
          (r) =>
              (core.isEmpty || r['core'] == core) &&
              (protocol.isEmpty || r['protocol'] == protocol) &&
              (!changes || r['change'] != null) &&
              (!reused || (counts[r['host']] ?? 0) > 1) &&
              (r.values.join(' ').toLowerCase().contains(query) ||
                  (addresses[r['host']]?.any(
                        (ip) => ip.toLowerCase().contains(query),
                      ) ??
                      false)),
        )
        .toList();
    final label = TextStyle(color: p.muted, fontSize: 12);
    final colors = [
      p.accent,
      expressive ? p.ink : p.success,
      Color.lerp(p.ink, p.muted, .4)!,
      p.muted,
    ];
    final protocols = mix.keys.toList()
      ..sort((a, b) => mix[b]!.compareTo(mix[a]!));
    Widget metric(
      String title,
      int number, {
      bool main = false,
      bool last = false,
    }) => Expanded(
      child: Container(
        padding: expressive
            ? EdgeInsets.symmetric(vertical: 6, horizontal: narrow ? 5 : 12)
            : null,
        decoration: !expressive
            ? null
            : BoxDecoration(
                color: main ? p.secondaryContainer : p.canvas,
                borderRadius: BorderRadius.horizontal(
                  left: Radius.circular(main ? 18 : 5),
                  right: Radius.circular(last ? 18 : 5),
                ),
              ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '$number',
                style: TextStyle(
                  color: expressive && main ? p.secondaryAccent : p.ink,
                  fontSize: narrow ? 19 : 24,
                  fontWeight: expressive ? FontWeight.w700 : FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            Tooltip(
              message: title,
              child: Text(
                title,
                style: label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
    Widget cell(String text, int flex, {Color? color}) => Expanded(
      flex: flex,
      child: Tooltip(
        message: text,
        child: Text(
          text,
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
          style: TextStyle(fontSize: 13, color: color ?? p.ink),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: _windowInset(context),
              vertical: 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .38,
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: expressive
                              ? EdgeInsets.zero
                              : EdgeInsets.fromLTRB(narrow ? 8 : 16, 8, 4, 8),
                          child: Row(
                            children: [
                              metric('Записей', total, main: true),
                              if (expressive) const SizedBox(width: 3),
                              metric('Хостов', counts.length),
                              if (expressive) const SizedBox(width: 3),
                              metric('Портов', ports.length),
                              if (expressive) const SizedBox(width: 3),
                              metric(
                                narrow ? 'Повторы' : 'Хостов с повторами',
                                counts.values.where((n) => n > 1).length,
                                last: true,
                              ),
                              IconButton(
                                tooltip: 'Перечитать локальные данные',
                                onPressed: load,
                                icon: const SvoiIcon(
                                  LucideIcons.refreshCw,
                                  size: 16,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (total > 0) ...[
                          SizedBox(height: expressive ? 9 : 14),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Row(
                              children: [
                                for (final (i, k) in protocols.indexed)
                                  Expanded(
                                    flex: mix[k]!,
                                    child: AnimatedContainer(
                                      duration: connectionMotion(context),
                                      height: expressive ? 8 : 6,
                                      margin: EdgeInsets.only(
                                        right:
                                            expressive &&
                                                i < protocols.length - 1
                                            ? 2
                                            : 0,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(
                                          expressive ? 5 : 0,
                                        ),
                                        color:
                                            expressive &&
                                                protocol.isNotEmpty &&
                                                protocol != k
                                            ? colors[i % colors.length]
                                                  .withValues(alpha: .30)
                                            : colors[i % colors.length],
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Wrap(
                            spacing: 4,
                            children: [
                              for (final (i, k) in protocols.indexed)
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    backgroundColor: protocol == k
                                        ? p.selected
                                        : null,
                                    foregroundColor: p.ink,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                  ),
                                  onPressed: () => setState(
                                    () => protocol = protocol == k ? '' : k,
                                  ),
                                  icon: Container(
                                    height: 8,
                                    width: 8,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: colors[i % colors.length],
                                    ),
                                  ),
                                  label: Text(
                                    '${ServerEntry.protocolName(k)}  ${mix[k]}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                            ],
                          ),
                        ],
                        if (stale.isNotEmpty)
                          Text(
                            'Из кеша · ${stale.map(coreLabel).join(', ')}',
                            style: TextStyle(color: p.accent),
                          ),
                        Wrap(
                          spacing: expressive ? 3 : 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            for (final (index, k) in cores.indexed)
                              ChoiceChip(
                                shape: narrow
                                    ? null
                                    : segmentShape(
                                        context,
                                        index,
                                        cores.length,
                                        core == k,
                                      ),
                                side: expressive ? BorderSide.none : null,
                                selectedColor: expressive
                                    ? p.secondaryContainer
                                    : null,
                                backgroundColor: expressive ? p.raised : null,
                                labelStyle: expressive
                                    ? TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: core == k
                                            ? p.secondaryAccent
                                            : p.ink,
                                      )
                                    : null,
                                showCheckmark: false,
                                selected: core == k,
                                label: Text(
                                  k.isEmpty ? 'Все ядра' : coreLabel(k),
                                ),
                                onSelected: (_) => setState(() {
                                  core = k;
                                  protocol = '';
                                }),
                              ),
                            FilterChip(
                              selected: reused,
                              label: const Text('Повторы'),
                              onSelected: (v) => setState(() => reused = v),
                            ),
                            if (compared)
                              FilterChip(
                                selected: changes,
                                label: Text('Изменения · $diff'),
                                onSelected: (v) => setState(() => changes = v),
                              ),
                          ],
                        ),
                        if (!compared && widget.source['remote'] == true)
                          Text(
                            'Сравнение появится после следующего обновления подписки.',
                            style: label,
                          ),
                        const SizedBox(height: 8),
                        _LibrarySearch(
                          controller: search,
                          hint: narrow
                              ? 'Хост, IP, порт или SNI'
                              : 'Хост, IP, порт, SNI или транспорт',
                          onChanged: (v) =>
                              setState(() => query = v.trim().toLowerCase()),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                ),
                if (!narrow)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      expressive ? 12 : 4,
                      4,
                      expressive ? 12 : 0,
                      9,
                    ),
                    child: Row(
                      children: [
                        cell('Хост и порт', 38, color: p.muted),
                        cell('Протокол', 21, color: p.muted),
                        cell('Транспорт', 22, color: p.muted),
                        cell('Ядро', 16, color: p.muted),
                        const SizedBox(width: 38),
                      ],
                    ),
                  ),
                if (!expressive) const Divider(height: 1),
                Expanded(
                  child: visible.isEmpty
                      ? _LibraryEmpty(
                          rows.isEmpty
                              ? 'В сохранённых профилях нет адресов'
                              : 'Нет совпадений',
                          rows.isEmpty
                              ? LucideIcons.network
                              : LucideIcons.search,
                          reset: rows.isEmpty
                              ? null
                              : () => setState(() {
                                  query = core = protocol = '';
                                  search.clear();
                                  changes = reused = false;
                                }),
                        )
                      : ListView.separated(
                          itemCount: visible.length,
                          separatorBuilder: (_, _) => expressive
                              ? const SizedBox(height: 3)
                              : const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final r = visible[i];
                            final host = r['host'].toString();
                            final endpoint =
                                '${host.contains(':') ? '[$host]' : host}:${r['port']}';
                            final proto = ServerEntry.protocolName(
                              r['protocol'],
                            );
                            final transport = [
                              r['network'],
                              if (r['security'] != 'none') r['security'],
                            ].join(' · ').toUpperCase();
                            final sub = [
                              if (r['change'] != null) r['change'],
                              if (r['previousCount'] != null)
                                '×${r['previousCount']} → ×${r['count']}'
                              else if (r['count'] > 1)
                                '×${r['count']}',
                              if (r['sni'] != null) 'SNI  ${r['sni']}',
                              if (addresses.containsKey(host))
                                'IP в истории · ${addresses[host]!.length}',
                              if (narrow)
                                '$proto · $transport · ${coreLabel(r['core'])}',
                            ].join('   ');
                            return Material(
                              color: expressive ? p.canvas : Colors.transparent,
                              borderRadius: expressive
                                  ? _libraryRowShape(i, visible.length)
                                  : BorderRadius.zero,
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () => _showHost(
                                  context,
                                  r,
                                  endpoint,
                                  '$proto · $transport · ${coreLabel(r['core'])}',
                                ),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    vertical: 3,
                                    horizontal: expressive ? 12 : 4,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 38,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Tooltip(
                                              message: endpoint,
                                              child: Text(
                                                endpoint,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontFamily: 'Consolas',
                                                  fontSize: 14,
                                                  color: r['change'] == null
                                                      ? p.ink
                                                      : p.accent,
                                                ),
                                              ),
                                            ),
                                            if (sub.isNotEmpty)
                                              Tooltip(
                                                message: sub,
                                                child: Text(
                                                  sub,
                                                  style: label,
                                                  maxLines: narrow ? 3 : 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      if (!narrow) ...[
                                        cell(proto, 21),
                                        cell(transport, 22, color: p.muted),
                                        cell(coreLabel(r['core']), 16),
                                      ],
                                      SizedBox(
                                        width: 38,
                                        child: IconButton(
                                          tooltip: 'Копировать адрес',
                                          onPressed: () async {
                                            await Clipboard.setData(
                                              ClipboardData(text: endpoint),
                                            );
                                            widget.c.notify('Адрес скопирован');
                                          },
                                          icon: const SvoiIcon(
                                            LucideIcons.copy,
                                            size: 15,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
        _WindowActions(
          leading: Text('Строк · ${visible.length}', style: label),
          actions: [
            FilledButton.icon(
              onPressed: visible.isEmpty
                  ? null
                  : () => widget.c.action(
                      () => saveText(
                        'svoi-infra.json',
                        const JsonEncoder.withIndent('  ').convert(visible),
                      ),
                    ),
              icon: const SvoiIcon(LucideIcons.download, size: 15),
              label: const Text('Отчёт JSON'),
            ),
          ],
        ),
      ],
    );
  }
}
