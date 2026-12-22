part of 'main.dart';

class SheetTitle extends StatelessWidget {
  const SheetTitle(this.title, this.icon, {super.key});
  final String title;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      SurfaceIcon(icon, size: 21),
      const SizedBox(width: 12),
      Flexible(
        child: Text(title, style: Theme.of(context).dialogTheme.titleTextStyle),
      ),
    ],
  );
}

Future<void> showDesktopSheet(
  BuildContext context,
  String title,
  Widget child, {
  double width = 780,
  IconData? icon,
}) => showDialog<void>(
  context: context,
  builder: (dialog) => Dialog(
    clipBehavior: Clip.antiAlias,
    backgroundColor: appColors(dialog).canvas,
    child: SizedBox(
      width: width,
      height: MediaQuery.sizeOf(dialog).height * .87,
      child: Column(
        children: [
          ColoredBox(
            color: appColors(dialog).surface,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: SheetTitle(
                      title,
                      icon ??
                          switch (child) {
                            ProfilePage _ => LucideIcons.users,
                            ScenarioManager _ => LucideIcons.layers,
                            RoutingPage _ => LucideIcons.network,
                            DnsTools _ => Icons.dns_outlined,
                            _ => LucideIcons.slidersHorizontal,
                          },
                    ),
                  ),
                  IconButton(
                    tooltip: 'Закрыть',
                    onPressed: () => Navigator.pop(dialog),
                    icon: const SvoiIcon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
            ),
          ),
          const Divider(),
          Expanded(child: child),
        ],
      ),
    ),
  ),
);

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
          builder: (context, _) => SingleChildScrollView(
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
              if (compact) const Divider() else const VerticalDivider(width: 1),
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
  bool favoritesOnly = false, byLatency = false;

  @override
  void dispose() {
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
                (!favoritesOnly || c.favorites.value.contains(s.id)),
          ),
          latency: byLatency,
        );
        final showMatches = query.isNotEmpty || favoritesOnly;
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
          if (group.$3.isEmpty &&
              (query.isNotEmpty || favoritesOnly || group.$4 == null)) {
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
                        if (MediaQuery.sizeOf(context).width >= 930 &&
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
                          selectedColor: p.selected,
                          side: BorderSide.none,
                          backgroundColor: isExpressive(context)
                              ? appColors(context).raised
                              : Colors.transparent,
                          label: const Text('Избранные'),
                          avatar: SvoiIcon(
                            LucideIcons.star,
                            size: 15,
                            color: favoritesOnly ? p.accent : p.muted,
                          ),
                          labelStyle: TextStyle(
                            color: favoritesOnly ? p.accent : p.ink,
                            fontSize: 12,
                          ),
                          selected: favoritesOnly,
                          onSelected: (v) => setState(() {
                            favoritesOnly = v;
                            _filteredCollapsed.clear();
                          }),
                        ),
                        const SizedBox(width: 6),
                        FilterChip(
                          showCheckmark: false,
                          selectedColor: p.selected,
                          side: BorderSide.none,
                          backgroundColor: isExpressive(context)
                              ? appColors(context).raised
                              : Colors.transparent,
                          labelStyle: TextStyle(
                            color: byLatency ? p.accent : p.ink,
                            fontSize: 12,
                          ),
                          avatar: SvoiIcon(
                            LucideIcons.arrowDownUp,
                            color: byLatency ? p.accent : p.muted,
                            size: 14,
                          ),
                          label: const Text('По задержке'),
                          selected: byLatency,
                          onSelected: (v) => setState(() => byLatency = v),
                        ),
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
                child: filtered.isEmpty && (query.isNotEmpty || favoritesOnly)
                    ? Center(
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (expressive) ...[
                                SurfaceIcon(
                                  favoritesOnly && query.isEmpty
                                      ? LucideIcons.star
                                      : LucideIcons.search,
                                ),
                                const SizedBox(height: 12),
                              ],
                              Text(
                                favoritesOnly && query.isEmpty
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
                                    favoritesOnly && query.isEmpty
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
                                    _filteredCollapsed.clear();
                                    byLatency = false;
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
                              key: ValueKey('row-$index-${row.id}'),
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
                                    ? () => c.probe(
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
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Divider(),
                    SizedBox(
                      height: tight ? 42 : 50,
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
                                    ? 'Проверено $done из $total'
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
                                          fontSize: 12,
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
                          TextButton.icon(
                            style: expressive
                                ? TextButton.styleFrom(
                                    backgroundColor: p.selected,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    minimumSize: const Size(0, 36),
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  )
                                : null,
                            onPressed: c.probing.value
                                ? c.cancelProbes
                                : c.connection.value['available'] == true &&
                                      filtered.any((s) => s.availableForCore)
                                ? () => c.probe(filtered)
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
      final info = [
        if (server.usesQuic)
          'QUIC'
        else if (server.json['network'] != null)
          server.json['network'].toString().toUpperCase(),
        if (server.json['security'] != null &&
            server.json['security'] != 'none')
          server.json['security'].toString().toUpperCase(),
      ].join(' / ');
      final state = active
          ? 'Подключён'
          : selected
          ? 'Выбран'
          : favorite
          ? 'Избранный'
          : server.id == c.lastUsed.value
          ? 'Последний запуск'
          : server.country.label;
      final accent = active ? p.success : p.accent;
      final expressive = isExpressive(context);
      final highlighted = selected || active;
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
          color: highlighted
              ? Color.alphaBlend(
                  accent.withValues(alpha: expressive ? .18 : .105),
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
            focusColor: expressive ? p.accent.withValues(alpha: .15) : null,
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
                        width: 36,
                        child: AnimatedScale(
                          duration: connectionMotion(context),
                          curve: Curves.easeOutBack,
                          scale: highlighted ? 1 : 0,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: accent,
                              shape: BoxShape.circle,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(3),
                              child: SvoiIcon(
                                active ? LucideIcons.power : LucideIcons.check,
                                size: 13,
                                color: p.onAccent,
                              ),
                            ),
                          ),
                        ),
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
                                      fontSize: 14,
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
                                color: active ? p.success : p.muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (wide) const SizedBox(width: 12),
                    if (wide)
                      SizedBox(
                        width: expressive ? 136 : 146,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Tooltip(
                              message: server.protocol,
                              child: Text(
                                server.protocol,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                  color: server.availableForCore
                                      ? p.ink
                                      : p.muted,
                                ),
                              ),
                            ),
                            if (info.isNotEmpty)
                              Text(
                                info,
                                style: TextStyle(
                                  fontFamily: expressive
                                      ? 'Segoe UI'
                                      : 'Consolas',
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
                        if (server.json['fullProfile'] != true &&
                            !server.usesQuic)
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
      final selection = Row(
        children: [
          CountryMark(
            country: server?.country ?? const ServerCountry(null, ''),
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
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  server == null
                      ? 'Откройте список серверов'
                      : '${server.protocol}${pending ? ' · Для переключения' : ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: appColors(context).muted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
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
          color: appColors(context).surface,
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
