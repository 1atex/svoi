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
  final search = TextEditingController();
  final pending = <RequestCancellation>{};
  String query = '', error = '';
  bool loading = true, running = false, saving = false;
  final failedSetup = <String>{};
  int generation = 0;
  int passed = 0;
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
      results.clear();
      failedSetup.clear();
      error = '';
      passed = 0;
    });
    final slots =
        ((widget.c.preferences.value['probe']?['parallel'] as num?)?.toInt() ??
                4)
            .clamp(1, 10);
    var cursor = 0;
    Future<void> worker() async {
      while (current == generation && cursor < rows.length) {
        final node = rows[cursor++]['id'].toString();
        final token = RequestCancellation();
        pending.add(token);
        int? ms;
        try {
          final response = await widget.c.api.request(
            'library/probe?id=$id&revision=$revision&node=${Uri.encodeComponent(node)}',
            method: 'POST',
            cancellation: token,
          );
          ms = (response['latency'] as num?)?.toInt();
        } catch (e) {
          if (current != generation) return;
          if (e is ApiException && e.status == 422) {
            failedSetup.add(node);
          }
          if (e is! ApiException || ![422, 502, 504].contains(e.status)) {
            setState(() {
              stop();
              error = e.toString();
            });
            return;
          }
        } finally {
          pending.remove(token);
        }
        if (current == generation && mounted) {
          setState(() {
            results[node] = ms;
            if (ms != null) passed++;
          });
        }
      }
    }

    await Future.wait([for (var i = 0; i < slots; i++) worker()]);
    if (mounted && current == generation) setState(() => running = false);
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
                color: colors.raised,
                borderRadius: BorderRadius.circular(10),
              ),
              child: SvoiIcon(
                dns ? LucideIcons.globe : LucideIcons.network,
                size: 16,
                color: colors.muted,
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
            Text(
              failedSetup.contains(node)
                  ? 'Ошибка запуска'
                  : ms != null
                  ? '$ms мс'
                  : results.containsKey(node)
                  ? 'n/a'
                  : '—',
              style: TextStyle(
                color: ms != null ? colors.success : colors.muted,
                fontSize: 13,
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
        ? rows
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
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
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (results.isNotEmpty)
                          Flexible(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Text(
                                'Ответили $passed / ${results.length}',
                                style: TextStyle(
                                  color: passed > 0
                                      ? colors.success
                                      : colors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        IconButton(
                          tooltip: 'Обновить список',
                          onPressed: running || saving ? null : () => load(),
                          icon: const SvoiIcon(LucideIcons.refreshCw, size: 16),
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
                        style: TextStyle(color: colors.accent, fontSize: 12),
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
              onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
            ),
          const SizedBox(height: 6),
          if (running || !expressive && results.isNotEmpty)
            LinearProgressIndicator(
              value: results.length / rows.length,
              minHeight: 3,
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
                    itemBuilder: (_, i) =>
                        _LibraryPanel(child: row(visible[i])),
                    separatorBuilder: (_, _) => expressive
                        ? const SizedBox(height: 3)
                        : const Divider(height: 1),
                  ),
          ),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (history)
                TextButton(
                  onPressed: rows.isEmpty || saving
                      ? null
                      : () async {
                          if (await confirmAction(
                                context,
                                'Очистить историю IP?',
                                'Удалить сохранённые адреса этой подписки с устройства?',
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
                  builder: (context, probing, _) => AppButton(
                    label: running
                        ? 'Стоп · ${results.length}/${rows.length}'
                        : 'Проверить все',
                    icon: running ? LucideIcons.square : LucideIcons.activity,
                    onPressed: rows.isEmpty || saving || (!running && probing)
                        ? null
                        : check,
                  ),
                ),
              AppButton(
                primary: true,
                label: history ? 'Сохранить JSON' : 'Экспорт',
                icon: LucideIcons.download,
                onPressed: rows.isEmpty || saving || running ? null : save,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LibraryPanel extends StatelessWidget {
  const _LibraryPanel({required this.child, this.padding = EdgeInsets.zero});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    if (!isExpressive(context)) return child;
    return Material(
      color: appColors(context).canvas,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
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
