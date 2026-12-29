part of 'main.dart';

class DesktopWorkspace extends StatelessWidget {
  const DesktopWorkspace({super.key, required this.c, this.searchFocus});
  final FocusNode? searchFocus;
  final SvoiController c;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: c.servers,
    builder: (context, servers, _) {
      if (servers.isEmpty && c.subscriptions.value.isEmpty) {
        return ListenableBuilder(
          listenable: Listenable.merge([
            c.subscriptions,
            c.refreshingSources,
            c.refreshErrors,
            c.busy,
          ]),
          builder: (context, _) => Align(
            alignment: isExpressive(context)
                ? const Alignment(0, -.3)
                : Alignment.topCenter,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: Column(
                    children: [
                      if (c.subscriptions.value.isEmpty)
                        ImportWelcome(c: c)
                      else ...[
                        CorePicker(c: c),
                        const SizedBox(height: 20),
                        const Text(
                          'Нет конфигураций для выбранного ядра. Обновите подписку или выберите другое ядро.',
                        ),
                        const SizedBox(height: 20),
                      ],
                      for (final source in c.subscriptions.value)
                        SubscriptionHeader(
                          motion: c.subscriptionMotion,
                          name: subscriptionDisplayName(source),
                          source: source,
                          count: 0,
                          collapsed: true,
                          onToggle: () => editSource(context, c, source),
                          onDetails: () => editSource(context, c, source),
                          refreshing: c.refreshingSources.value.contains(
                            source['id'],
                          ),
                          refreshError: c.sourceIssue(source),
                          onCancelRefresh: () =>
                              c.cancelRefresh(source['id'].toString()),
                          onRefresh: source['remote'] == true && !c.busy.value
                              ? () => c.refreshSource(source['id'].toString())
                              : null,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }
      return LayoutBuilder(
        builder: (context, bounds) {
          final compact =
              bounds.maxWidth < 860 ||
              bounds.maxHeight < 520 ||
              MediaQuery.textScalerOf(context).scale(14) > 19;
          final library = DesktopLibrary(c: c, searchFocus: searchFocus);
          final dock = DesktopConnection(c: c, compact: compact);
          return Flex(
            direction: compact ? Axis.vertical : Axis.horizontal,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: library),
              if (compact)
                const Divider()
              else if (!isExpressive(context))
                const VerticalDivider(width: 1),
              SizedBox(
                width: compact
                    ? null
                    : isExpressive(context) && bounds.maxWidth >= 1024
                    ? 336
                    : 312,
                child: dock,
              ),
            ],
          );
        },
      );
    },
  );
}

class DesktopLibrary extends StatefulWidget {
  const DesktopLibrary({super.key, required this.c, this.searchFocus});
  final FocusNode? searchFocus;
  final SvoiController c;
  @override
  State<DesktopLibrary> createState() => _DesktopLibraryState();
}

class _DesktopLibraryState extends State<DesktopLibrary> {
  final search = TextEditingController();
  final collapsed = <String>{};
  final _filteredCollapsed = <String>{};
  String query = '';
  bool favoritesOnly = false, byLatency = false, responsiveOnly = false;
  String? protocol;
  List<String> protocols = const [];

  Future<void> runBatch(List<ServerEntry> list, {bool tcp = false}) async {
    final c = widget.c;
    await c.probe(list, tcp: tcp);
    if (!mounted || list.length < 2 || widget.c != c || c.probing.value) return;
    if (list.any((s) => c.probes[s.id]?.value.latency != null)) {
      setState(() => byLatency = true);
    }
  }

  void _updateProtocols() {
    if (responsiveOnly &&
        !widget.c.servers.value.any(
          (s) =>
              s.availableForCore &&
              widget.c.probes[s.id]?.value.latency != null,
        )) {
      responsiveOnly = false;
      _filteredCollapsed.clear();
    }
    protocols =
        widget.c.servers.value.expand((s) => s.protocolNames).toSet().toList()
          ..sort();
    if (protocol != null && !protocols.contains(protocol)) {
      protocol = null;
      _filteredCollapsed.clear();
    }
  }

  @override
  void initState() {
    super.initState();
    _updateProtocols();
    widget.c.servers.addListener(_updateProtocols);
  }

  @override
  void didUpdateWidget(DesktopLibrary oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.c != widget.c) {
      oldWidget.c.servers.removeListener(_updateProtocols);
      widget.c.servers.addListener(_updateProtocols);
      _updateProtocols();
    }
  }

  @override
  void dispose() {
    widget.c.servers.removeListener(_updateProtocols);
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    return ListenableBuilder(
      listenable: Listenable.merge([
        c.servers,
        c.subscriptions,
        c.favorites,
        c.lastUsed,
        c.probing,
        c.probeRevision,
        c.preferences,
        c.busy,
        c.connection,
      ]),
      builder: (context, _) {
        final tight =
            MediaQuery.sizeOf(context).height < 650 &&
            MediaQuery.textScalerOf(context).scale(14) > 18;
        final filtered = c.orderedServers(
          c.servers.value.where(
            (s) =>
                s.search.contains(query) &&
                (protocol == null || s.protocolNames.contains(protocol)) &&
                (!favoritesOnly || c.favorites.value.contains(s.id)) &&
                (!responsiveOnly ||
                    s.availableForCore &&
                        c.probes[s.id]?.value.latency != null &&
                        c.probes[s.id]?.value.error == null),
          ),
          latency: byLatency,
        );
        final showMatches =
            query.isNotEmpty ||
            favoritesOnly ||
            protocol != null ||
            responsiveOnly;
        final onlyStars = favoritesOnly && query.isEmpty && protocol == null;
        final folded = showMatches ? _filteredCollapsed : collapsed;
        final bySource = <String, List<ServerEntry>>{
          for (final source in c.subscriptions.value)
            source['id'].toString(): [],
        };
        final imported = <ServerEntry>[];
        for (final node in filtered) {
          (bySource[node.json['subscriptionId']] ?? imported).add(node);
        }
        final knownSources = bySource.keys;
        final groups = [
          for (final source in c.subscriptions.value)
            (
              'source:${source['id']}',
              subscriptionDisplayName(source),
              bySource[source['id'].toString()]!,
              source,
            ),
          ('imported', 'Другие конфигурации', imported, null),
        ];
        final rows = <Object>[];
        for (final group in groups) {
          if (group.$3.isEmpty && (showMatches || group.$4 == null)) {
            continue;
          }
          rows.add(group);
          if (!folded.contains(group.$1)) {
            rows.addAll(group.$3);
          }
        }
        final visibleGroups = groups
            .where((g) => g.$3.isNotEmpty)
            .map((g) => g.$1)
            .toList();
        final allCollapsed = visibleGroups.every(folded.contains);
        final expressive = isExpressive(context);
        final p = appColors(context);
        void toggleGroups() => setState(() {
          if (allCollapsed) {
            folded.removeAll(visibleGroups);
          } else {
            folded.addAll(visibleGroups);
          }
        });
        final actionsVisible = c.subscriptions.value.any(
          (s) => s['remote'] == true,
        );
        return Padding(
          padding: EdgeInsets.fromLTRB(18, tight ? 9 : 16, 5, tight ? 2 : 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: ConnectionSearch(
                            focusNode: widget.searchFocus,
                            controller: search,
                            onChanged: (value) => setState(() {
                              query = value.trim().toLowerCase();
                              _filteredCollapsed.clear();
                            }),
                            onClear: () {
                              search.clear();
                              setState(() {
                                query = '';
                                _filteredCollapsed.clear();
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        if (expressive)
                          _ImportSplitButton(c: c)
                        else
                          AppButton(
                            primary: true,
                            tonal: true,
                            label: 'Добавить подписку',
                            icon: LucideIcons.plus,
                            onPressed: c.busy.value
                                ? null
                                : () => importDialog(context, c),
                          ),
                      ],
                    ),
                    SizedBox(height: tight ? 0 : 6),
                    Row(
                      children: [
                        if (!expressive &&
                            MediaQuery.sizeOf(context).width >= 930 &&
                            MediaQuery.textScalerOf(context).scale(14) <= 18)
                          Padding(
                            padding: const EdgeInsets.only(right: 14),
                            child: Text(
                              'Серверы',
                              style: TextStyle(
                                fontSize: isExpressive(context) ? 23 : 21,
                                fontWeight: isExpressive(context)
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                letterSpacing: -.5,
                                color: appColors(context).ink,
                              ),
                            ),
                          ),
                        FilterChip(
                          showCheckmark: false,
                          shape: segmentShape(context, 0, 2, favoritesOnly),
                          selectedColor: expressive
                              ? p.secondaryContainer
                              : p.selected,
                          side: BorderSide.none,
                          backgroundColor: expressive
                              ? p.surface
                              : Colors.transparent,
                          label: const Text('Избранные'),
                          avatar: SvoiIcon(
                            favoritesOnly
                                ? Icons.star_rounded
                                : LucideIcons.star,
                            size: 16,
                            color: favoritesOnly
                                ? (expressive ? p.secondaryAccent : p.accent)
                                : p.muted,
                          ),
                          labelStyle: TextStyle(
                            color: favoritesOnly
                                ? (expressive ? p.secondaryAccent : p.accent)
                                : expressive
                                ? p.muted
                                : p.ink,
                            fontWeight: expressive
                                ? FontWeight.w500
                                : FontWeight.w600,
                            fontSize: 12,
                          ),
                          selected: favoritesOnly,
                          onSelected: (v) => setState(() {
                            favoritesOnly = v;
                            _filteredCollapsed.clear();
                          }),
                        ),
                        SizedBox(width: expressive ? 3 : 6),
                        FilterChip(
                          showCheckmark: false,
                          shape: segmentShape(context, 1, 2, byLatency),
                          selectedColor: expressive
                              ? p.secondaryContainer
                              : p.selected,
                          side: BorderSide.none,
                          backgroundColor: expressive
                              ? p.surface
                              : Colors.transparent,
                          label: const Text('По задержке'),
                          avatar: AnimatedRotation(
                            turns: byLatency ? .5 : 0,
                            duration: connectionMotion(context),
                            child: SvoiIcon(
                              LucideIcons.arrowDownUp,
                              size: 15,
                              color: byLatency
                                  ? (expressive ? p.secondaryAccent : p.accent)
                                  : p.muted,
                            ),
                          ),
                          labelStyle: TextStyle(
                            color: byLatency
                                ? (expressive ? p.secondaryAccent : p.accent)
                                : expressive
                                ? p.muted
                                : p.ink,
                            fontWeight: expressive
                                ? FontWeight.w500
                                : FontWeight.w600,
                            fontSize: 12,
                          ),
                          selected: byLatency,
                          onSelected: (v) => setState(() => byLatency = v),
                        ),
                        if (responsiveOnly ||
                            c.probes.values.any(
                              (p) =>
                                  p.value.latency != null &&
                                  p.value.error == null,
                            ))
                          IconButton(
                            tooltip: responsiveOnly
                                ? 'Показать все серверы'
                                : 'Только с ответом',
                            isSelected: responsiveOnly,
                            color: responsiveOnly ? p.accent : p.muted,
                            icon: const SvoiIcon(
                              LucideIcons.listFilter,
                              size: 17,
                            ),
                            onPressed: () => setState(() {
                              responsiveOnly = !responsiveOnly;
                              if (responsiveOnly) byLatency = true;
                              _filteredCollapsed.clear();
                            }),
                          ),
                        if (protocols.length > 1 || protocol != null)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: _ProtocolPicker(
                                values: protocols,
                                selected: protocol,
                                onSelect: (v) => setState(() {
                                  protocol = v.isEmpty ? null : v;
                                  _filteredCollapsed.clear();
                                }),
                              ),
                            ),
                          )
                        else
                          const Spacer(),
                        if (visibleGroups.length > 1)
                          if (MediaQuery.sizeOf(context).width < 945 ||
                              MediaQuery.textScalerOf(context).scale(14) > 16)
                            IconButton(
                              tooltip: allCollapsed
                                  ? 'Развернуть все'
                                  : 'Свернуть все',
                              onPressed: toggleGroups,
                              icon: SvoiIcon(
                                allCollapsed
                                    ? Icons.unfold_more
                                    : Icons.unfold_less,
                                size: 18,
                              ),
                            )
                          else
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: p.muted,
                              ),
                              onPressed: toggleGroups,
                              icon: SvoiIcon(
                                allCollapsed
                                    ? Icons.unfold_more
                                    : Icons.unfold_less,
                                size: 17,
                              ),
                              label: Text(
                                allCollapsed
                                    ? 'Развернуть все'
                                    : 'Свернуть все',
                              ),
                            ),
                      ],
                    ),
                    SizedBox(height: tight ? 0 : 6),
                  ],
                ),
              ),
              Expanded(
                child: filtered.isEmpty && showMatches
                    ? Center(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (expressive) ...[
                                SurfaceIcon(
                                  onlyStars
                                      ? LucideIcons.star
                                      : LucideIcons.search,
                                ),
                                const SizedBox(height: 12),
                              ],
                              Text(
                                onlyStars
                                    ? 'В избранном пока пусто'
                                    : 'Серверы не найдены',
                                style: TextStyle(
                                  color: p.ink,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                ),
                              ),
                              if (expressive)
                                Padding(
                                  padding: const EdgeInsets.only(
                                    top: 6,
                                    bottom: 10,
                                  ),
                                  child: Text(
                                    onlyStars
                                        ? 'Нажмите звезду рядом с сервером.'
                                        : 'Попробуйте другую страну, название или протокол.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: p.muted,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              TextButton(
                                onPressed: () {
                                  search.clear();
                                  setState(() {
                                    query = '';
                                    favoritesOnly = false;
                                    protocol = null;
                                    _filteredCollapsed.clear();
                                    byLatency = false;
                                    responsiveOnly = false;
                                  });
                                },
                                child: const Text('Сбросить фильтры'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        key: const PageStorageKey('desktop-library'),
                        padding: const EdgeInsets.only(right: 13),
                        itemCount: rows.length,
                        itemBuilder: (context, index) {
                          final row = rows[index];
                          if (row is ServerEntry) {
                            return DesktopServerRow(
                              key: ValueKey('row-${row.id}'),
                              c: c,
                              last:
                                  index == rows.length - 1 ||
                                  rows[index + 1] is! ServerEntry,
                              server: row,
                            );
                          }
                          final group =
                              row
                                  as (
                                    String,
                                    String,
                                    List<ServerEntry>,
                                    Map<String, dynamic>?,
                                  );
                          return ListenableBuilder(
                            listenable: Listenable.merge([
                              c.refreshingSources,
                              c.refreshErrors,
                            ]),
                            builder: (context, _) => SubscriptionDropRegion(
                              c: c,
                              sourceId: group.$4?['id']?.toString(),
                              child: SubscriptionHeader(
                                motion: c.subscriptionMotion,
                                reorderHandle:
                                    group.$4 == null || knownSources.length < 2
                                    ? null
                                    : SubscriptionDragHandle(
                                        c: c,
                                        source: group.$4!,
                                      ),
                                availabilityNote: c.sourceAvailabilityNote(
                                  group.$4,
                                ),
                                refreshing: c.refreshingSources.value.contains(
                                  group.$4?['id'],
                                ),
                                refreshError: c.sourceIssue(group.$4),
                                onCancelRefresh: () =>
                                    c.cancelRefresh(group.$4!['id'].toString()),
                                name: group.$2,
                                source: group.$4,
                                count: group.$3.length,
                                collapsed: folded.contains(group.$1),
                                onToggle: () => setState(() {
                                  if (!folded.add(group.$1)) {
                                    folded.remove(group.$1);
                                  }
                                }),
                                onRefresh:
                                    group.$4?['remote'] == true && !c.busy.value
                                    ? () => c.refreshSource(
                                        group.$4!['id'].toString(),
                                      )
                                    : null,
                                onProbe:
                                    group.$3.any((s) => s.availableForCore) &&
                                        !c.probing.value &&
                                        c.connection.value['available'] == true
                                    ? () => runBatch(
                                        c.servers.value
                                            .where(
                                              (s) =>
                                                  s.json['subscriptionId'] ==
                                                  group.$4?['id'],
                                            )
                                            .toList(),
                                      )
                                    : null,
                                onInspect:
                                    group.$4 != null &&
                                        c.preferences.value['devMode'] ==
                                            true &&
                                        c.group.value['owner'] != false
                                    ? () => editSource(
                                        context,
                                        c,
                                        group.$4!,
                                        inspect: true,
                                      )
                                    : null,
                                onDetails: group.$4 == null
                                    ? null
                                    : () => editSource(context, c, group.$4!),
                              ),
                            ),
                          );
                        },
                      ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 13),
                child: Column(
                  children: [
                    if (expressive) const SizedBox(height: 6),
                    const Divider(height: 1),
                    Container(
                      height: tight
                          ? 42
                          : expressive
                          ? 52
                          : 50,
                      padding: expressive
                          ? const EdgeInsets.only(left: 4)
                          : null,
                      child: Row(
                        children: [
                          Expanded(
                            child: ListenableBuilder(
                              listenable: Listenable.merge([
                                c.probeCounts,
                                c.refreshProgress,
                                c.refreshingSources,
                              ]),
                              builder: (context, _) {
                                final (done, total) = c.probeCounts.value;
                                final progress = c.probing.value && total > 0;
                                final status = progress
                                    ? '${c.retryingProbes ? 'Повтор' : 'Проверено'} $done из $total'
                                    : c.refreshingSources.value.isNotEmpty &&
                                          c.refreshProgress.value.isNotEmpty
                                    ? c.refreshProgress.value
                                    : filtered.length == c.servers.value.length
                                    ? serverCount(filtered.length)
                                    : '${filtered.length} из ${c.servers.value.length} серверов';
                                return Row(
                                  children: [
                                    if (progress) ...[
                                      SizedBox.square(
                                        dimension: 16,
                                        child: CircularProgressIndicator(
                                          value: done / total,
                                          strokeWidth: 2,
                                          backgroundColor: p.edge,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                    ],
                                    Flexible(
                                      child: Text(
                                        status,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: p.muted,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 13,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                          if (expressive &&
                              actionsVisible &&
                              MediaQuery.textScalerOf(context).scale(14) <= 19)
                            ValueListenableBuilder(
                              valueListenable: c.refreshingSources,
                              builder: (context, busy, _) => IconButton(
                                tooltip: 'Обновить все подписки',
                                onPressed: busy.isNotEmpty || c.busy.value
                                    ? null
                                    : c.refreshSubscriptions,
                                icon: const SvoiIcon(
                                  LucideIcons.refreshCw,
                                  size: 17,
                                ),
                              ),
                            ),
                          if (expressive) const SizedBox(width: 6),
                          TextButton.icon(
                            style: expressive
                                ? TextButton.styleFrom(
                                    backgroundColor: c.probing.value
                                        ? p.selected
                                        : p.surface,
                                    foregroundColor: c.probing.value
                                        ? p.accent
                                        : p.ink,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        c.probing.value ? 14 : 24,
                                      ),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    minimumSize: const Size(0, 40),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  )
                                : null,
                            onPressed: c.probing.value
                                ? c.cancelProbes
                                : c.connection.value['available'] == true &&
                                      filtered.any((s) => s.availableForCore)
                                ? () => runBatch(filtered)
                                : null,
                            icon: SvoiIcon(
                              c.probing.value
                                  ? LucideIcons.square
                                  : LucideIcons.activity,
                              size: 16,
                            ),
                            label: Text(
                              c.probing.value
                                  ? 'Остановить'
                                  : 'Проверить задержку',
                            ),
                          ),
                          if (!c.probing.value)
                            PopupMenuButton<String>(
                              tooltip: 'Способ проверки задержки',
                              icon: const SvoiIcon(
                                LucideIcons.chevronDown,
                                size: 16,
                              ),
                              onSelected: (method) =>
                                  runBatch(filtered, tcp: method == 'tcp'),
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'get',
                                  enabled:
                                      c.connection.value['available'] == true &&
                                      filtered.any((s) => s.availableForCore),
                                  child: const Text('GET через профиль'),
                                ),
                                PopupMenuItem(
                                  value: 'tcp',
                                  enabled: filtered.any(
                                    (s) =>
                                        s.availableForCore &&
                                        s.supportsTcpCheck,
                                  ),
                                  child: const Text(
                                    'TCP до узлов · без проверки VPN',
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

String _protocolLabel(ServerEntry server) => server.protocolNames.length == 1
    ? server.protocolNames.single
    : server.protocol;

String _serverTransport(ServerEntry server) => [
  if (server.usesQuic)
    'QUIC'
  else if (server.json['network'] != null)
    server.json['network'].toString().toUpperCase(),
  if (server.json['security'] != null && server.json['security'] != 'none')
    server.json['security'].toString().toUpperCase(),
].join(' / ');

class DesktopServerRow extends StatelessWidget {
  const DesktopServerRow({
    super.key,
    required this.c,
    required this.server,
    this.last = false,
  });
  final bool last;
  final SvoiController c;
  final ServerEntry server;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      c.selected,
      c.connection,
      c.connectionIssue,
      c.connectionPhase,
      c.checking,
      c.favorites,
      c.busy,
      c.probing,
    ]),
    builder: (context, _) {
      final selected = c.selected.value == server.id;
      final active =
          c.connection.value['state'] == 'running' &&
          c.connection.value['serverId'] == server.id;
      final p = appColors(context);
      final favorite = c.favorites.value.contains(server.id);
      final wide =
          MediaQuery.sizeOf(context).width >= 825 &&
          MediaQuery.textScalerOf(context).scale(14) <= 18;
      final info = _serverTransport(server);
      final state = active
          ? (ConnectionView(c).verified ? 'Подключён' : 'VPN включён')
          : selected
          ? 'Выбран'
          : favorite
          ? 'Избранный'
          : server.id == c.lastUsed.value
          ? 'Последний запуск'
          : server.country.label;
      final expressive = isExpressive(context);
      final fill = active && expressive
          ? PanelFill.of(context)
          : PanelFill.none;
      final accent = active && !expressive ? p.success : fill.tone(p);
      final highlighted = selected || active;
      final shortProtocol = expressive
          ? _protocolLabel(server)
          : server.protocol;
      final radius = expressive
          ? highlighted
                ? BorderRadius.circular(25)
                : BorderRadius.vertical(
                    top: const Radius.circular(5),
                    bottom: Radius.circular(last ? 20 : 5),
                  )
          : BorderRadius.zero;
      return Padding(
        padding: EdgeInsets.only(bottom: expressive ? (last ? 6 : 2) : 0),
        child: Material(
          color: fill != PanelFill.none
              ? fill.surface(p)
              : highlighted
              ? Color.alphaBlend(
                  accent.withValues(
                    alpha: expressive
                        ? (p.brightness == Brightness.light ? .07 : .12)
                        : .105,
                  ),
                  p.canvas,
                )
              : expressive
              ? Color.lerp(p.canvas, p.surface, .65)!
              : Colors.transparent,
          shape: expressive
              ? RoundedRectangleBorder(borderRadius: radius)
              : Border(
                  bottom: BorderSide(color: p.edge.withValues(alpha: .55)),
                ),
          clipBehavior: expressive ? Clip.antiAlias : Clip.none,
          animationDuration: connectionMotion(context),
          child: InkWell(
            key: ValueKey('select-server-${server.id}'),
            hoverColor: expressive ? p.ink.withValues(alpha: .05) : null,
            focusColor: expressive ? accent.withValues(alpha: .15) : null,
            onTap: c.busy.value || !server.availableForCore
                ? null
                : () => c.selectServer(server.id),
            child: Semantics(
              selected: selected,
              enabled: server.availableForCore,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: Row(
                  children: [
                    if (expressive)
                      SizedBox(
                        width: 32,
                        child: highlighted
                            ? Semantics(
                                label: state,
                                child: TweenAnimationBuilder<double>(
                                  duration: connectionMotion(context),
                                  curve: Curves.easeOutBack,
                                  tween: Tween(begin: 0, end: 1),
                                  builder: (context, value, child) =>
                                      Transform.scale(
                                        scale: value,
                                        child: child,
                                      ),
                                  child: SvoiIcon(
                                    active
                                        ? LucideIcons.power
                                        : LucideIcons.check,
                                    size: 16,
                                    color: accent,
                                  ),
                                ),
                              )
                            : null,
                      )
                    else ...[
                      AnimatedContainer(
                        duration: connectionMotion(context),
                        height: selected || active ? 29 : 0,
                        width: 3,
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    CountryMark(country: server.country, plain: true),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Tooltip(
                                  message: server.country.title,
                                  child: Text(
                                    server.country.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: expressive ? 14.5 : 14,
                                      fontWeight: selected || active
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: !server.availableForCore
                                          ? p.muted
                                          : selected || active
                                          ? accent
                                          : p.ink,
                                    ),
                                  ),
                                ),
                              ),
                              if (favorite && !expressive)
                                Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: SvoiIcon(
                                    LucideIcons.star,
                                    size: 13,
                                    color: p.accent,
                                  ),
                                ),
                              if (active && !expressive)
                                Padding(
                                  padding: const EdgeInsets.only(left: 6),
                                  child: SvoiIcon(
                                    LucideIcons.check,
                                    size: 15,
                                    color: p.success,
                                  ),
                                ),
                            ],
                          ),
                          if (!wide)
                            Text(
                              '${server.protocol} · $state',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: active ? accent : p.muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (wide) const SizedBox(width: 12),
                    if (wide)
                      SizedBox(
                        width: expressive
                            ? (MediaQuery.sizeOf(context).width < 960
                                  ? 106
                                  : 132)
                            : 146,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Tooltip(
                              message: [
                                server.protocol,
                                if (info.isNotEmpty) info,
                              ].join(' · '),
                              child: Text(
                                shortProtocol,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: expressive
                                      ? FontWeight.w400
                                      : FontWeight.w600,
                                  fontSize: 12,
                                  color: !expressive && server.availableForCore
                                      ? p.ink
                                      : fill.caption(p),
                                ),
                              ),
                            ),
                            if (!expressive && info.isNotEmpty)
                              Text(
                                info,
                                style: TextStyle(
                                  fontFamily: 'Consolas',
                                  fontSize: 11,
                                  color: p.muted,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                    SizedBox(
                      width: wide ? (expressive ? 86 : 92) : 72,
                      child: ServerPingButton(
                        c: c,
                        server: server,
                        dense: true,
                      ),
                    ),
                    if (expressive && server.availableForCore)
                      IconButton(
                        key: ValueKey('favorite-${server.id}'),
                        tooltip: favorite
                            ? 'Убрать из избранного'
                            : 'В избранное',
                        isSelected: favorite,
                        style: IconButton.styleFrom(
                          minimumSize: const Size(34, 36),
                          padding: EdgeInsets.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: () => c.toggleFavorite(server.id),
                        icon: AnimatedSwitcher(
                          duration: connectionMotion(context),
                          transitionBuilder: (child, a) =>
                              ScaleTransition(scale: a, child: child),
                          child: SvoiIcon(
                            favorite ? Icons.star_rounded : LucideIcons.star,
                            key: ValueKey(favorite),
                            size: favorite ? 20 : 16,
                            color: favorite ? p.accent : p.muted,
                          ),
                        ),
                      ),
                    PopupMenuButton<String>(
                      enabled: server.availableForCore,
                      tooltip: 'Действия сервера',
                      icon: SvoiIcon(
                        LucideIcons.ellipsis,
                        size: 18,
                        color: appColors(context).muted,
                      ),
                      onSelected: (value) {
                        if (value == 'config') {
                          showConfig(context, c, server);
                        } else if (value == 'tcp') {
                          showTCPCheck(context, c, server);
                        } else if (value == 'nodes') {
                          showProfileNodes(context, c, server);
                        } else {
                          c.toggleFavorite(server.id);
                        }
                      },
                      itemBuilder: (context) => [
                        if (server.json['fullProfile'] == true &&
                            server.json['sourceProfileCore'] == null)
                          const PopupMenuItem(
                            value: 'nodes',
                            child: MenuLabel(
                              LucideIcons.network,
                              'Создать отдельные узлы',
                            ),
                          ),
                        if (server.supportsTcpCheck)
                          const PopupMenuItem(
                            value: 'tcp',
                            child: MenuLabel(
                              LucideIcons.activity,
                              'Проверить адрес · TCP',
                            ),
                          ),
                        const PopupMenuItem(
                          value: 'config',
                          child: MenuLabel(
                            LucideIcons.fileCode,
                            'Конфигурация',
                          ),
                        ),
                        PopupMenuItem(
                          value: 'favorite',
                          child: MenuLabel(
                            LucideIcons.star,
                            c.favorites.value.contains(server.id)
                                ? 'Убрать из избранного'
                                : 'В избранное',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class DesktopConnection extends StatelessWidget {
  const DesktopConnection({super.key, required this.c, required this.compact});
  final SvoiController c;
  final bool compact;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      c.connection,
      c.foreground,
      c.selected,
      c.servers,
      c.mode,
      c.busy,
      c.connectionPhase,
      c.connectionIssue,
      c.checking,
      c.scenarioApplying,
      c.preferences,
    ]),
    builder: (context, _) {
      final view = ConnectionView(c);
      final server = c.servers.value
          .where((s) => s.id == c.selected.value)
          .firstOrNull;
      final pending = c.pendingConnectionChoice && !view.switching;
      final locked = c.busy.value || view.switching;
      final ready =
          c.connection.value['available'] == true &&
          server?.availableForCore == true;
      final action = view.running ? 'Отключить VPN' : 'Подключить';
      final VoidCallback? toggle = locked || (!view.running && !ready)
          ? null
          : view.running
          ? c.stop
          : c.toggleConnection;
      final active = c.servers.value
          .where((s) => s.id == c.connection.value['serverId'])
          .firstOrNull;
      final expressive = isExpressive(context) && !compact;
      final p = appColors(context);
      final fill = isExpressive(context)
          ? PanelFill.of(context)
          : PanelFill.none;
      final activeChoice =
          view.running &&
          !view.switching &&
          !pending &&
          server != null &&
          server.id == view.state['serverId'];
      final surface = fill.surface(p, active: activeChoice);
      final caption = fill.caption(p, active: activeChoice);
      final tinted = fill != PanelFill.none;
      final selection = Row(
        children: [
          CountryMark(
            country: server?.country ?? const ServerCountry(null, ''),
            plain: expressive,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Tooltip(
                  message: server?.country.title ?? 'Выберите сервер',
                  excludeFromSemantics: true,
                  child: Text(
                    server?.country.title ?? 'Выберите сервер',
                    maxLines: compact ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: expressive ? 18 : 16,
                      letterSpacing: expressive ? -.3 : 0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (expressive && server != null && !pending) ...[
                  const SizedBox(height: 3),
                  _ConnectionProtocol(server: server, c: c, caption: caption),
                ] else
                  Text(
                    server == null
                        ? 'Откройте список серверов'
                        : '${server.protocol}${pending ? ' · Для переключения' : ''}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: caption, fontSize: 11),
                  ),
              ],
            ),
          ),
          IconButton(
            style: expressive
                ? IconButton.styleFrom(
                    foregroundColor: tinted ? p.ink : p.muted,
                    backgroundColor: tinted
                        ? p.surface.withValues(alpha: .5)
                        : null,
                  )
                : null,
            tooltip: 'Конфигурация сервера',
            onPressed: server == null || !server.availableForCore
                ? null
                : () => showConfig(context, c, server),
            icon: const SvoiIcon(LucideIcons.fileCode, size: 18),
          ),
        ],
      );
      final controls = Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          if (pending)
            FilledButton(
              key: const ValueKey('switch-server'),
              onPressed: locked || !ready ? null : c.toggleConnection,
              child: const Text('Переключиться'),
            ),
          if (compact && pending)
            OutlinedButton(onPressed: toggle, child: Text(action))
          else if (compact)
            FilledButton(
              key: const ValueKey('desktop-connect'),
              onPressed: toggle,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (appColors(context).halloween) ...[
                    ExcludeSemantics(
                      child: Image.asset(
                        'assets/themes/pumpkin-power.png',
                        width: 24,
                        height: 24,
                        cacheWidth: 64,
                        cacheHeight: 64,
                      ),
                    ),
                    const SizedBox(width: 7),
                  ] else if (isExpressive(context)) ...[
                    const SvoiIcon(LucideIcons.power, size: 17),
                    const SizedBox(width: 8),
                  ],
                  Text(view.switching ? view.title : action),
                ],
              ),
            ),
        ],
      );
      if (compact) {
        return Material(
          color: surface,
          animationDuration: connectionMotion(context),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(child: selection),
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * .48,
                      ),
                      child: controls,
                    ),
                  ],
                ),
                SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => showDiagnostics(context, c),
                        child: ValueListenableBuilder(
                          valueListenable: c.publicIP,
                          builder: (context, ip, _) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              isExpressive(context) &&
                                      !view.running &&
                                      !view.needsStatus
                                  ? ip['ip']?.toString() ?? 'IP не определён'
                                  : '${view.title}${view.error.isNotEmpty ? ' · нужна проверка' : ''}${ip['ip'] == null ? '' : ' · ${ip['ip']}'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: view.error.isNotEmpty
                                    ? appColors(context).accent
                                    : appColors(context).ink,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    ScenarioLauncher(c: c),
                    IconButton(
                      tooltip: 'Режим и правила трафика',
                      onPressed: () => showDesktopSheet(
                        context,
                        'Параметры подключения',
                        SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: ListenableBuilder(
                            listenable: Listenable.merge([
                              c.mode,
                              c.preferences,
                              c.busy,
                              c.connection,
                            ]),
                            builder: (context, _) => ModePicker(c: c),
                          ),
                        ),
                      ),
                      icon: const SvoiIcon(
                        LucideIcons.slidersHorizontal,
                        size: 17,
                      ),
                    ),
                    TextButton(
                      onPressed: () => showDiagnostics(context, c),
                      child: Text(
                        view.error.isNotEmpty ? 'Что делать' : 'Подробнее',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }

      return ConnectionPreviewPane(
        surface: surface,
        tone: activeChoice ? fill.tone(p) : p.accent,
        c: c,
        view: view,
        selection: selection,
        toggle: toggle,
        action: action,
        pending: pending,
        controls: controls,
        activeName:
            active?.country.title ??
            c.connection.value['serverName']?.toString() ??
            'другой сервер',
        server: server,
      );
    },
  );
}

class _ProtocolPicker extends StatelessWidget {
  const _ProtocolPicker({
    required this.values,
    required this.selected,
    required this.onSelect,
  });
  final List<String> values;
  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final active = selected != null;
    final color = active ? p.secondaryAccent : p.muted;
    final label = selected ?? 'Протокол';
    return LayoutBuilder(
      builder: (context, box) {
        final compact =
            box.maxWidth < MediaQuery.textScalerOf(context).scale(112);
        return Align(
          alignment: Alignment.centerLeft,
          child: PopupMenuButton<String>(
            key: const ValueKey('protocol-picker'),
            tooltip: active ? 'Протокол · $label' : 'Фильтр по протоколу',
            position: PopupMenuPosition.under,
            offset: const Offset(0, 5),
            borderRadius: BorderRadius.circular(20),
            onSelected: onSelect,
            itemBuilder: (_) => [
              for (final v in ['', ...values])
                CheckedPopupMenuItem<String>(
                  checked: (selected ?? '') == v,
                  value: v,
                  child: Text(
                    v.isEmpty ? 'Все протоколы' : v,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            child: Ink(
              height: 32,
              decoration: ShapeDecoration(
                color: active ? p.secondaryContainer : p.surface,
                shape: const StadiumBorder(),
              ),
              padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 13),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (compact)
                    SvoiIcon(LucideIcons.listFilter, size: 16, color: color)
                  else ...[
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    SvoiIcon(LucideIcons.chevronDown, size: 15, color: color),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ImportSplitButton extends StatelessWidget {
  const _ImportSplitButton({required this.c});
  final SvoiController c;
  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final enabled = !c.busy.value;
    const height = 46.0;
    final largeText = MediaQuery.textScalerOf(context).scale(14) > 18;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton.icon(
          key: const ValueKey('import-main'),
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, height),
            visualDensity: VisualDensity.standard,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            disabledBackgroundColor: p.surface,
            disabledForegroundColor: p.muted,
            padding: EdgeInsets.only(left: largeText ? 12 : 18, right: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.horizontal(
                left: const Radius.circular(25),
                right: Radius.circular(largeText ? 25 : 5),
              ),
            ),
            foregroundColor: p.ink,
            backgroundColor: p.raised,
          ),
          icon: ValueListenableBuilder(
            valueListenable: c.importing,
            builder: (context, loading, _) => AnimatedSwitcher(
              duration: connectionMotion(context),
              transitionBuilder: (child, animation) =>
                  ScaleTransition(scale: animation, child: child),
              child:
                  loading &&
                      !MediaQuery.disableAnimationsOf(context) &&
                      TickerMode.valuesOf(context).enabled
                  ? SizedBox.square(
                      dimension: 17,
                      child: CircularProgressIndicator(
                        color: p.accent,
                        strokeWidth: 2,
                      ),
                    )
                  : SvoiIcon(
                      LucideIcons.plus,
                      size: 17,
                      color: enabled ? p.accent : p.muted,
                    ),
            ),
          ),
          label: const Text('Добавить подписку'),
          onPressed: enabled ? () => importDialog(context, c) : null,
        ),
        if (!largeText) ...[
          const SizedBox(width: 3),
          PopupMenuButton<ImportSource>(
            key: const ValueKey('import-shortcuts'),
            tooltip: 'Другие способы добавления',
            enabled: enabled,
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(5),
              right: Radius.circular(25),
            ),
            position: PopupMenuPosition.under,
            offset: const Offset(0, 5),
            onSelected: (source) => importDialog(context, c, source: source),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: ImportSource.clipboard,
                child: MenuLabel(
                  LucideIcons.clipboardPaste,
                  'Вставить из буфера',
                ),
              ),
              PopupMenuItem(
                value: ImportSource.file,
                child: MenuLabel(LucideIcons.fileInput, 'Открыть файл'),
              ),
              PopupMenuItem(
                value: ImportSource.code,
                child: MenuLabel(LucideIcons.users, 'Ввести код SVOI'),
              ),
            ],
            child: Ink(
              width: 44,
              height: height,
              decoration: BoxDecoration(
                color: enabled ? p.raised : p.surface,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(5),
                  right: Radius.circular(25),
                ),
              ),
              child: SvoiIcon(
                LucideIcons.chevronDown,
                size: 18,
                color: enabled ? p.ink : p.muted,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ConnectionProtocol extends StatelessWidget {
  const _ConnectionProtocol({
    required this.server,
    required this.c,
    required this.caption,
  });
  final Color caption;
  final ServerEntry server;
  final SvoiController c;
  @override
  Widget build(BuildContext context) {
    final probe = c.probes[server.id];
    final p = appColors(context);
    final transport = _serverTransport(server);
    final label = _protocolLabel(server);
    final description = [
      server.protocol,
      if (transport.isNotEmpty) transport,
    ].join(' · ');
    final protocol = Tooltip(
      message: description,
      child: DefaultTextStyle(
        style: TextStyle(fontFamily: 'Segoe UI', fontSize: 12, color: caption),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        child: transport.isEmpty
            ? Text(label)
            : LayoutBuilder(
                builder: (context, bounds) {
                  final style = DefaultTextStyle.of(context).style;
                  final text = '$label · $transport';
                  final measure = TextPainter(
                    text: TextSpan(text: text, style: style),
                    textScaler: MediaQuery.textScalerOf(context),
                    textDirection: Directionality.of(context),
                  )..layout();
                  final fits = measure.width <= bounds.maxWidth;
                  measure.dispose();
                  return Text(fits ? text : label);
                },
              ),
      ),
    );
    if (probe == null || !server.availableForCore) return protocol;
    return ValueListenableBuilder(
      valueListenable: probe,
      builder: (context, result, _) {
        final ms = result.latency;
        if (ms == null || result.error != null || result.busy) return protocol;
        return Row(
          children: [
            Flexible(child: protocol),
            const SizedBox(width: 10),
            Tooltip(
              message: [
                'Задержка · ${clockLabel(result.checkedAt)}',
                ...result.timingDetails,
              ].join('\n'),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SvoiIcon(LucideIcons.activity, size: 14, color: p.ink),
                  const SizedBox(width: 5),
                  Text(
                    result.tcp ? 'TCP $ms мс' : '$ms мс',
                    style: TextStyle(
                      color: p.ink,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
