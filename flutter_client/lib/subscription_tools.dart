part of 'main.dart';

class SubscriptionTools extends StatefulWidget {
  const SubscriptionTools({
    super.key,
    required this.c,
    required this.source,
    required this.history,
  });
  final SvoiController c;
  final Map<String, dynamic> source;
  final bool history;
  @override
  State<SubscriptionTools> createState() => _SubscriptionToolsState();
}

class _SubscriptionToolsState extends State<SubscriptionTools>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  Map<String, dynamic> data = {};
  List<Map<String, dynamic>> rows = [];
  final results = <String, int?>{};
  final measurements = <String, ProbeState>{};
  int done = 0, total = 0;
  bool retrying = false;
  final search = TextEditingController();
  final pending = <RequestCancellation>{};
  String query = '', error = '';
  bool loading = true, running = false, saving = false;
  final failedSetup = <String>{};
  int generation = 0;
  int passed = 0;
  bool byLatency = false, responsiveOnly = false;
  String get id => Uri.encodeComponent(widget.source['id'].toString());
  String get revision => data['revision'] as String;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({String method = 'GET', bool? resolve}) async {
    setState(() {
      loading = true;
      error = '';
    });
    try {
      final response = await widget.c.api.request(
        'library/${widget.history ? 'history' : 'xray'}?id=$id',
        method: method,
        body: resolve == null ? null : {'resolve': resolve},
      );
      if (!mounted) return;
      data = response;
      query = '';
      search.clear();
      rows = List<Map<String, dynamic>>.from(
        data[widget.history ? 'entries' : 'nodes'] ?? [],
      );
      results.clear();
      measurements.clear();
      byLatency = responsiveOnly = false;
      failedSetup.clear();
      passed = 0;
    } catch (e) {
      if (mounted) error = e.toString();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void stop() {
    generation++;
    for (final r in pending) {
      r.cancel();
    }
    pending.clear();
    running = false;
  }

  @override
  void dispose() {
    stop();
    search.dispose();
    super.dispose();
  }

  Future<void> check() async {
    if (running) {
      setState(stop);
      return;
    }
    final current = ++generation;
    setState(() {
      running = true;
      responsiveOnly = false;
      results.clear();
      measurements.clear();
      failedSetup.clear();
      error = '';
      passed = 0;
    });
    final slots =
        ((widget.c.preferences.value['probe']?['parallel'] as num?)?.toInt() ??
                4)
            .clamp(1, 10);
    bool active() => current == generation && mounted;
    await runProbeBatch(
      items: rows,
      parallel: slots,
      active: active,
      progress: (count, length, retry) => setState(() {
        done = count;
        total = length;
        retrying = retry;
      }),
      check: (item, retry) async {
        final node = item['id'].toString();
        final token = RequestCancellation();
        pending.add(token);
        try {
          final response = await widget.c.requestProbe(
            'library/probe?id=$id&revision=$revision&node=${Uri.encodeComponent(node)}',
            token,
          );
          if (!active()) return false;
          final value = ProbeState.measured(response, retried: retry);
          measurements[node] = value;
          results[node] = value.latency;
          passed++;
        } catch (e) {
          if (!active()) return false;
          if (e is ApiException &&
              (e.status == 422 || (retry && e.status == 408))) {
            failedSetup.add(node);
          } else if (!retryableProbeError(e)) {
            setState(() {
              stop();
              error = e.toString();
            });
            return false;
          }
          results[node] = null;
          return !retry && retryableProbeError(e);
        } finally {
          pending.remove(token);
        }
        return false;
      },
    );
    if (mounted && current == generation) {
      setState(() {
        running = false;
        byLatency = passed > 0;
      });
    }
  }

  Future<void> save() async {
    setState(() {
      saving = true;
      error = '';
    });
    try {
      if (widget.history) {
        await saveText(
          'svoi-ip-history.json',
          const JsonEncoder.withIndent('  ').convert(rows),
        );
      } else {
        final options = await showDialog<Map<String, dynamic>>(
          context: context,
          builder: (_) => SubscriptionExport(
            rows: rows,
            links: Set<String>.from(data['links'] ?? []),
            results: results,
            query: query,
          ),
        );
        if (!mounted || options == null) return;
        final response = await widget.c.api.request(
          'library/export?id=$id&revision=$revision',
          method: 'POST',
          body: options,
        );
        if (mounted) {
          await saveText(
            options['format'] == 'uri' ? 'svoi-links.txt' : 'svoi-xray.json',
            response['text'] as String,
          );
        }
      }
    } catch (e) {
      if (mounted) error = e.toString();
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  String stamp(dynamic raw) {
    final d = DateTime.tryParse(raw.toString())?.toLocal();
    if (d == null) return '—';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.day)}.${two(d.month)}.${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  Widget row(Map<String, dynamic> item) {
    final colors = appColors(context);
    final history = widget.history;
    final node = item['id'];
    final ms = results[node];
    final dns = history && item['host'] != item['ip'];
    final title = history ? item['ip'].toString() : item['name'].toString();
    final expressive = isExpressive(context);
    final subtitle = history
        ? [
            if (dns) 'DNS · ${item['host']}',
            'Обновлений · ${item['seen']}',
            '${stamp(item['first'])} → ${stamp(item['last'])}',
          ].join('   ·   ')
        : '${ServerEntry.protocolName(item['protocol'])}   ·   ${item['address']}:${item['port']}';
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: expressive ? 8 : 10,
        horizontal: expressive ? 12 : 0,
      ),
      child: Row(
        children: [
          if (history)
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: expressive ? colors.secondaryContainer : colors.raised,
                borderRadius: BorderRadius.circular(expressive ? 15 : 10),
              ),
              child: SvoiIcon(
                dns ? LucideIcons.globe : LucideIcons.network,
                size: 16,
                color: expressive ? colors.secondaryAccent : colors.muted,
              ),
            )
          else
            CountryMark(country: ServerCountry.parse(title)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Tooltip(
                  message: title,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(color: colors.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (history)
            IconButton(
              icon: const SvoiIcon(LucideIcons.copy, size: 16),
              tooltip: 'Скопировать IP',
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: title));
                widget.c.notify('IP скопирован');
              },
            )
          else
            Tooltip(
              message: measurements[node]?.timingDetails.join('\n') ?? '',
              child: Text(
                failedSetup.contains(node)
                    ? 'Ошибка запуска'
                    : ms != null
                    ? '$ms мс'
                    : results.containsKey(node)
                    ? 'n/a'
                    : '—',
                style: TextStyle(
                  fontFeatures: const [FontFeature.tabularFigures()],
                  fontWeight: expressive && ms != null ? FontWeight.w700 : null,
                  color: ms != null ? colors.success : colors.muted,
                  fontSize: 13,
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (loading) return const Center(child: CircularProgressIndicator());
    final colors = appColors(context);
    final expressive = isExpressive(context);
    if (rows.isEmpty && error.isNotEmpty) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error, textAlign: TextAlign.center),
              TextButton(onPressed: load, child: const Text('Повторить')),
            ],
          ),
        ),
      );
    }
    final history = widget.history;
    final visible = query.isEmpty
        ? rows.toList()
        : rows
              .where(
                (r) => [
                  r['name'],
                  r['address'],
                  r['protocol'],
                  r['ip'],
                  r['host'],
                ].whereType<String>().join(' ').toLowerCase().contains(query),
              )
              .toList();
    if (!history && responsiveOnly) {
      visible.removeWhere((r) => results[r['id']] == null);
    }
    if (!history && byLatency && !running) {
      final positions = {
        for (var i = 0; i < rows.length; i++) rows[i]['id']: i,
      };
      visible.sort((a, b) {
        final diff = (results[a['id']] ?? 1 << 30).compareTo(
          results[b['id']] ?? 1 << 30,
        );
        return diff == 0
            ? positions[a['id']]!.compareTo(positions[b['id']]!)
            : diff;
      });
    }
    final summary = history
        ? 'Адресов · ${rows.length}'
        : 'Узлов · ${rows.length}';
    final detail = history
        ? 'Даты показывают первое и последнее появление IP в подписке.'
        : [
            'Проверка через Xray без правил провайдера, DNS и балансировщиков.',
            if (data['stale'] == true) 'Последняя доступная копия Xray.',
            if ((data['skipped'] ?? 0) > 0)
              'Пропущено зависимых или неподдерживаемых выходов · ${data['skipped']}.',
            if ((data['duplicates'] ?? 0) > 0)
              'Повторов · ${data['duplicates']}.',
          ].join(' ');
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
                Flexible(
                  flex: 0,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * .29,
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  summary,
                                  style: TextStyle(
                                    fontSize: expressive ? 20 : 16,
                                    fontWeight: expressive
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (results.isNotEmpty)
                                Flexible(
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: Container(
                                      decoration: expressive
                                          ? BoxDecoration(
                                              color: passed > 0
                                                  ? colors.secondaryContainer
                                                  : colors.raised,
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                            )
                                          : null,
                                      padding: expressive
                                          ? const EdgeInsets.symmetric(
                                              vertical: 6,
                                              horizontal: 10,
                                            )
                                          : EdgeInsets.zero,
                                      child: Text(
                                        'Ответили $passed / ${results.length}',
                                        style: TextStyle(
                                          color: passed > 0
                                              ? expressive
                                                    ? colors.secondaryAccent
                                                    : colors.success
                                              : colors.muted,
                                          fontSize: 12,
                                          fontWeight: expressive
                                              ? FontWeight.w600
                                              : null,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              if (!history && !running && passed > 0) ...[
                                IconButton(
                                  tooltip: 'По задержке',
                                  isSelected: byLatency,
                                  color: byLatency
                                      ? colors.accent
                                      : colors.muted,
                                  onPressed: () =>
                                      setState(() => byLatency = !byLatency),
                                  icon: const SvoiIcon(
                                    LucideIcons.arrowDownUp,
                                    size: 16,
                                  ),
                                ),
                                IconButton(
                                  tooltip: responsiveOnly
                                      ? 'Показать все узлы'
                                      : 'Только с ответом',
                                  isSelected: responsiveOnly,
                                  color: responsiveOnly
                                      ? colors.accent
                                      : colors.muted,
                                  onPressed: () => setState(
                                    () => responsiveOnly = !responsiveOnly,
                                  ),
                                  icon: const SvoiIcon(
                                    LucideIcons.listFilter,
                                    size: 16,
                                  ),
                                ),
                              ],
                              IconButton(
                                tooltip: 'Обновить список',
                                onPressed: running || saving
                                    ? null
                                    : () => load(),
                                icon: const SvoiIcon(
                                  LucideIcons.refreshCw,
                                  size: 16,
                                ),
                              ),
                            ],
                          ),
                          Text(
                            detail,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.4,
                              color: colors.muted,
                            ),
                          ),
                          if (expressive &&
                              history &&
                              widget.source['remote'] == true)
                            const SizedBox(height: 10),
                          if (history && widget.source['remote'] == true)
                            _LibraryPanel(
                              child: _LibraryToggle(
                                title: const Text('Сохранять IP доменных имён'),
                                subtitle: const Text(
                                  'Запрашивать адреса через системный DNS при обновлении',
                                ),
                                value: data['resolve'] == true,
                                onChanged: saving
                                    ? null
                                    : (v) => load(method: 'PUT', resolve: v),
                              ),
                            ),
                          if (error.isNotEmpty && rows.isNotEmpty)
                            Text(
                              error,
                              style: TextStyle(
                                color: colors.accent,
                                fontSize: 12,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                if (rows.isNotEmpty)
                  _LibrarySearch(
                    controller: search,
                    hint: history
                        ? 'Найти хост или IP'
                        : 'Найти узел, протокол или IP',
                    onChanged: (v) =>
                        setState(() => query = v.trim().toLowerCase()),
                  ),
                const SizedBox(height: 6),
                if (running || !expressive && results.isNotEmpty)
                  LinearProgressIndicator(
                    value: running && total > 0
                        ? done / total
                        : results.length / rows.length,
                    minHeight: expressive ? 5 : 3,
                    color: colors.accent,
                    backgroundColor: colors.edge,
                  ),
                Expanded(
                  child: visible.isEmpty
                      ? _LibraryEmpty(
                          query.isNotEmpty
                              ? 'Совпадений нет'
                              : history
                              ? 'Адресов пока нет'
                              : 'В подписке нет отдельных узлов Xray',
                          query.isNotEmpty
                              ? LucideIcons.search
                              : history
                              ? LucideIcons.globe
                              : LucideIcons.layers,
                          reset: query.isEmpty
                              ? null
                              : () {
                                  search.clear();
                                  setState(() => query = '');
                                },
                        )
                      : ListView.separated(
                          itemCount: visible.length,
                          itemBuilder: (_, i) => _LibraryPanel(
                            radius: _libraryRowShape(i, visible.length),
                            child: row(visible[i]),
                          ),
                          separatorBuilder: (_, _) => expressive
                              ? const SizedBox(height: 3)
                              : const Divider(height: 1),
                        ),
                ),
              ],
            ),
          ),
        ),
        _WindowActions(
          actions: [
            if (history)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: colors.error),
                onPressed: rows.isEmpty || saving
                    ? null
                    : () async {
                        if (await confirmAction(
                              context,
                              'Очистить историю IP?',
                              'Удалить сохранённые адреса этой подписки с устройства?',
                              action: 'Очистить',
                              destructive: true,
                            ) &&
                            mounted) {
                          await load(method: 'DELETE');
                        }
                      },
                child: const Text('Очистить'),
              )
            else
              ValueListenableBuilder(
                valueListenable: widget.c.probing,
                builder: (context, probing, _) => OutlinedButton.icon(
                  label: Text(
                    running
                        ? '${retrying ? 'Стоп · повтор' : 'Стоп'} · $done/$total'
                        : 'Проверить все',
                  ),
                  icon: SvoiIcon(
                    running ? LucideIcons.square : LucideIcons.activity,
                    size: 16,
                  ),
                  onPressed: rows.isEmpty || saving || (!running && probing)
                      ? null
                      : check,
                ),
              ),
            FilledButton.icon(
              label: Text(history ? 'Сохранить JSON' : 'Экспорт'),
              icon: const SvoiIcon(LucideIcons.download, size: 16),
              onPressed: rows.isEmpty || saving || running ? null : save,
            ),
          ],
        ),
      ],
    );
  }
}

BorderRadius _libraryRowShape(int i, int length) => BorderRadius.vertical(
  top: Radius.circular(i == 0 ? 20 : 5),
  bottom: Radius.circular(i + 1 == length ? 20 : 5),
);

class _LibraryPanel extends StatelessWidget {
  const _LibraryPanel({
    required this.child,
    this.radius = const BorderRadius.all(Radius.circular(18)),
  });
  final BorderRadius radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!isExpressive(context)) return child;
    return Material(
      color: appColors(context).canvas,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _LibraryEmpty extends StatelessWidget {
  const _LibraryEmpty(this.message, this.icon, {this.reset});
  final String message;
  final IconData icon;
  final VoidCallback? reset;

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isExpressive(context)) ...[
              SurfaceIcon(icon),
              const SizedBox(height: 10),
            ],
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(color: p.muted, fontSize: 13),
            ),
            if (reset != null)
              TextButton(
                onPressed: reset,
                child: const Text('Сбросить фильтры'),
              ),
          ],
        ),
      ),
    );
  }
}

class _LibrarySearch extends StatelessWidget {
  const _LibrarySearch({
    required this.controller,
    required this.hint,
    required this.onChanged,
  });
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) {
    final expressive = isExpressive(context);
    void clear() {
      controller.clear();
      onChanged('');
    }

    return CallbackShortcuts(
      bindings: {
        if (controller.text.isNotEmpty)
          const SingleActivator(LogicalKeyboardKey.escape): clear,
      },
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        decoration: InputDecoration(
          isDense: true,
          hintText: hint,
          contentPadding: expressive
              ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
              : null,
          prefixIcon: const Center(
            widthFactor: 1,
            heightFactor: 1,
            child: SvoiIcon(LucideIcons.search, size: 16),
          ),
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Очистить поиск',
                  onPressed: clear,
                  icon: const SvoiIcon(LucideIcons.x, size: 16),
                ),
        ),
      ),
    );
  }
}

class _LibraryToggle extends StatelessWidget {
  const _LibraryToggle({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });
  final Widget title;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final Widget? subtitle;
  @override
  Widget build(BuildContext context) {
    final expressive = isExpressive(context);
    return SwitchListTile(
      visualDensity: expressive ? const VisualDensity(vertical: -1) : null,
      activeTrackColor: expressive ? appColors(context).secondaryAccent : null,
      activeThumbColor: expressive ? appColors(context).canvas : null,
      contentPadding: expressive
          ? const EdgeInsets.symmetric(horizontal: 14)
          : EdgeInsets.zero,
      title: expressive
          ? DefaultTextStyle.merge(
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              child: title,
            )
          : title,
      subtitle: expressive && subtitle != null
          ? DefaultTextStyle.merge(
              style: TextStyle(
                color: appColors(context).muted,
                fontSize: 12,
                height: 1.45,
              ),
              child: subtitle!,
            )
          : subtitle,
      value: value,
      onChanged: onChanged,
    );
  }
}

class _LibraryChoices extends StatelessWidget {
  const _LibraryChoices({
    required this.items,
    required this.selected,
    required this.onChanged,
  });
  final List<(IconData, String)> items;
  final int selected;
  final ValueChanged<int>? onChanged;
  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final compact =
        MediaQuery.sizeOf(context).width < 580 ||
        MediaQuery.textScalerOf(context).scale(14) > 17;
    Widget choice(int index) {
      final active = selected == index;
      final (icon, label) = items[index];
      final foreground = active ? p.secondaryAccent : p.ink;
      return Semantics(
        selected: active,
        inMutuallyExclusiveGroup: true,
        child: TextButton(
          onPressed: onChanged == null ? null : () => onChanged!(index),
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.standard,
            minimumSize: const Size(0, 40),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 12 : 6,
              vertical: 8,
            ),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            backgroundColor: active ? p.secondaryContainer : p.raised,
            foregroundColor: foreground,
            animationDuration: connectionMotion(context),
            shape: compact
                ? RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(active ? 20 : 12),
                  )
                : segmentShape(context, index, items.length, active),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SvoiIcon(icon, size: 17, color: active ? foreground : p.muted),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (compact) {
      return Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [for (var i = 0; i < items.length; i++) choice(i)],
      );
    }
    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          Expanded(flex: items.length == 3 && i == 0 ? 4 : 3, child: choice(i)),
        ],
      ],
    );
  }
}
