part of 'main.dart';

class SpeedTools extends StatefulWidget {
  const SpeedTools({super.key, required this.c});
  final SvoiController c;
  @override
  State<SpeedTools> createState() => _SpeedToolsState();
}

class _SpeedToolsState extends State<SpeedTools> {
  SvoiController get c => widget.c;
  Widget routeIdentity(Map<String, dynamic> row) {
    final p = appColors(context);
    final direct = (row['serverId']?.toString() ?? '').isEmpty;
    final country = ServerCountry.parse(row['name']?.toString() ?? 'Сервер');
    final code =
        row['countryCode'] as String? ??
        c.servers.value
            .where((s) => s.id == row['serverId'])
            .firstOrNull
            ?.country
            .code;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (direct)
          SizedBox(
            width: 44,
            height: 44,
            child: SvoiIcon(LucideIcons.monitor, color: p.muted),
          )
        else
          CountryMark(
            key: ValueKey('speed-result-flag-${row['serverId']}'),
            country: ServerCountry.parse(
              country.title,
              countryCode: code ?? country.code,
            ),
          ),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                direct ? 'Напрямую' : country.title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                direct
                    ? 'Без подключения SVOI'
                    : 'Через профиль · ${row['protocol'] ?? ''}',
                style: TextStyle(color: p.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  final selected = <String>{};
  final search = TextEditingController();
  final choicesScroll = ScrollController();
  Timer? timer;
  TabController? toolTabs;
  RequestCancellation? polling;
  Map<String, dynamic> data = {};
  String error = '', query = '', groupId = '', routeKey = '';
  bool working = false, stopping = false, starting = false, showSetup = true;
  int generation = 0;
  String get currentRoute =>
      '${c.connection.value['core']}/${c.connection.value['state']}/${c.connection.value['serverId']}/${c.connection.value['startedAt']}';

  bool availableServer(String id) =>
      c.servers.value.any((s) => s.id == id && s.availableForCore);
  bool get tunActive =>
      c.connection.value['state'] == 'running' &&
      c.connection.value['mode'] == 'tun';
  List<Map<String, dynamic>> get results => (data['results'] as List? ?? [])
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();

  @override
  void initState() {
    super.initState();
    groupId = c.group.value['id']?.toString() ?? '';
    routeKey = currentRoute;
    final saved = c.speedView.value;
    if (saved['groupId'] == groupId) {
      data = Map<String, dynamic>.from(saved['data'] as Map? ?? {});
      selected.addAll(
        (saved['selected'] as List? ?? []).map((e) => e.toString()),
      );
    }
    if (selected.isEmpty && availableServer(c.selected.value)) {
      selected.add(c.selected.value);
    }
    selected.removeWhere((id) => !availableServer(id));
    working = data['state'] == 'running';
    showSetup = results.isEmpty;
    if (working) _schedule();
    c.group.addListener(_groupChanged);
    c.connection.addListener(_routeChanged);
    c.connectionPhase.addListener(_phaseChanged);
    c.busy.addListener(_busyChanged);
    c.foreground.addListener(_visibilityChanged);
    c.servers.addListener(_serversChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = DefaultTabController.maybeOf(context);
    if (next != toolTabs) {
      toolTabs?.removeListener(_tabChanged);
      toolTabs = next;
      toolTabs?.addListener(_tabChanged);
    }
  }

  void _tabChanged() {
    if (toolTabs?.index != 0 && working) unawaited(stop());
  }

  void _save() {
    c.speedView.value = {
      'groupId': groupId,
      'selected': selected.toList(),
      'data': data,
    };
  }

  void _groupChanged() {
    final next = c.group.value['id']?.toString() ?? '';
    if (next == groupId) return;
    if (working) unawaited(_cancel());
    generation++;
    timer?.cancel();
    polling?.cancel();
    groupId = next;
    selected.clear();
    showSetup = true;
    data = {};
    working = false;
    starting = false;
    stopping = false;
    error = '';
    _save();
    if (mounted) setState(() {});
  }

  void _routeChanged() {
    if (routeKey == currentRoute) return;
    routeKey = currentRoute;
    if (working) unawaited(stop());
    if (mounted) setState(() {});
  }

  void _phaseChanged() {
    if (c.connectionPhase.value.isNotEmpty && working) unawaited(stop());
    if (mounted) setState(() {});
  }

  void _busyChanged() {
    if (mounted) setState(() {});
  }

  void _visibilityChanged() {
    if (!c.visible && working) unawaited(stop());
  }

  void _serversChanged() {
    final unavailable = selected.any((id) => !availableServer(id));
    if (unavailable && working) unawaited(stop());
    selected.removeWhere((id) => !availableServer(id));
    if (unavailable) _save();
    if (mounted) setState(() {});
  }

  Future<void> _cancel() async {
    try {
      await c.api.request('tools/speed/cancel', method: 'POST');
    } catch (_) {}
  }

  Future<void> stop() async {
    if (!working || stopping) return;
    setState(() => stopping = true);
    await _cancel();
    if (!starting && mounted) _schedule(immediate: true);
  }

  Future<void> start() async {
    if (working ||
        tunActive ||
        c.busy.value ||
        c.connectionPhase.value.isNotEmpty) {
      return;
    }
    if (selected.any((id) => !availableServer(id))) {
      setState(
        () => error = 'Выбранный сервер недоступен для текущего ядра. Выберите доступный сервер.',
      );
      return;
    }
    c.cancelProbes();
    final own = ++generation;
    final previous = data;
    setState(() {
      working = true;
      showSetup = false;
      starting = true;
      stopping = false;
      error = '';
      data = {};
    });
    try {
      final started = await c.api.request(
        'tools/speed/start',
        method: 'POST',
        body: {'serverIds': selected.toList()},
      );
      if (!mounted || own != generation) {
        await _cancel();
        return;
      }
      data = {'id': started['id'], 'state': 'running', 'results': []};
      _save();
      if (stopping) await _cancel();
      starting = false;
      await poll();
    } catch (e) {
      if (mounted && own == generation) {
        setState(() {
          working = false;
          starting = false;
          stopping = false;
          error = e.toString();
          showSetup = true;
          data = previous;
        });
      }
    }
  }

  void _schedule({bool immediate = false}) {
    timer?.cancel();
    if (working && mounted) {
      timer = Timer(
        Duration(milliseconds: immediate ? 1 : 500),
        () => unawaited(poll()),
      );
    }
  }

  Future<void> poll() async {
    if (!working || data['id'] == null) return;
    final own = generation;
    final request = RequestCancellation();
    polling = request;
    try {
      final result = await c.api.request(
        'tools/speed/status?id=${Uri.encodeQueryComponent(data['id'].toString())}',
        cancellation: request,
      );
      if (!mounted || own != generation) return;
      setState(() {
        data = result;
        working = result['state'] == 'running';
        if (!working) stopping = false;
      });
      _save();
      _schedule();
    } catch (e) {
      if (mounted && own == generation) {
        await _cancel();
        if (mounted && own == generation) {
          setState(() {
            working = false;
            stopping = false;
            error = 'Не удалось получить результат. ${e.toString()}';
            data = {
              ...data,
              'state': 'cancelled',
              'results': results
                  .map(
                    (row) =>
                        row['state'] == 'running' || row['state'] == 'queued'
                        ? {...row, 'state': 'cancelled'}
                        : row,
                  )
                  .toList(),
            };
          });
          _save();
        }
      }
    } finally {
      if (polling == request) polling = null;
    }
  }

  @override
  void dispose() {
    generation++;
    timer?.cancel();
    polling?.cancel();
    toolTabs?.removeListener(_tabChanged);
    if (working) unawaited(_cancel());
    c.group.removeListener(_groupChanged);
    c.connection.removeListener(_routeChanged);
    c.connectionPhase.removeListener(_phaseChanged);
    c.busy.removeListener(_busyChanged);
    c.foreground.removeListener(_visibilityChanged);
    c.servers.removeListener(_serversChanged);
    choicesScroll.dispose();
    search.dispose();
    super.dispose();
  }

  String phase(Map<String, dynamic> row) => switch (row['state']) {
    'queued' => 'Ожидает',
    'error' => 'Ошибка замера',
    'cancelled' => 'Остановлено',
    'done' =>
      row['downloadFullWindow'] == true && row['uploadFullWindow'] == true
          ? 'Готово'
          : 'Короткий замер',
    _ => switch (row['phase']) {
      'latency' => 'Проверяем отклик',
      'download' => 'Измеряем загрузку',
      'upload' => 'Измеряем отдачу',
      _ => 'Готовим маршрут',
    },
  };
  String number(Object? value) =>
      value is num ? value.toStringAsFixed(value >= 100 ? 0 : 1) : '—';

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final expressive = isExpressive(context);
    final visible = c.servers.value
        .where((s) => query.isEmpty || s.search.contains(query))
        .toList();
    final rows = results;
    final chartScale = SpeedChart.scaleFor(rows);
    final active = rows.where((r) => r['state'] == 'running').firstOrNull;
    final completed = rows.where((r) => r['state'] == 'done').length;
    return Column(
      children: [
        Expanded(
          child: ListView(
            key: const ValueKey('speed-results-scroll'),
            padding: const EdgeInsets.all(24),
            children: [
              WorkspaceTitle(
                'Интернетометр',
                subtitle: expressive
                    ? 'Сначала замер напрямую, затем по очереди через выбранные серверы. Системный VPN не включится.'
                    : 'Проверим скорость напрямую и через выбранные серверы по очереди. Можно выбрать до трёх серверов. Системный VPN не включится.',
              ),
              const SizedBox(height: 18),
              if (showSetup)
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (expressive) ...[
                        _ToolHeading(
                          'Серверы для сравнения',
                          LucideIcons.layers,
                          action: Tooltip(
                            message: 'Можно выбрать до трёх серверов',
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (MediaQuery.sizeOf(context).width >= 490)
                                  for (var n = 1; n <= 3; n++)
                                    AnimatedContainer(
                                      duration: connectionMotion(context),
                                      curve: Curves.easeOutCubic,
                                      margin: const EdgeInsets.only(right: 3),
                                      width: n <= selected.length ? 22 : 14,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.horizontal(
                                          left: Radius.circular(
                                            n == 1 ? 10 : 3,
                                          ),
                                          right: Radius.circular(
                                            n == 3 ? 10 : 3,
                                          ),
                                        ),
                                        color: n <= selected.length
                                            ? p.accent
                                            : p.edge,
                                      ),
                                    ),
                                const SizedBox(width: 8),
                                Text(
                                  '${selected.length} / 3',
                                  style: TextStyle(
                                    color: selected.isEmpty
                                        ? p.muted
                                        : p.accent,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                      ] else ...[
                        Row(
                          children: [
                            SvoiIcon(
                              LucideIcons.layers,
                              size: 18,
                              color: p.accent,
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Text(
                                'Серверы для сравнения',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                            Text(
                              '${selected.length} / 3',
                              style: TextStyle(color: p.muted, fontSize: 12),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Выберите до трёх серверов для проверки по очереди.',
                          style: TextStyle(
                            color: p.muted,
                            fontSize: 12,
                            height: 1.6,
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (c.servers.value.isNotEmpty)
                        TextField(
                          controller: search,
                          onChanged: (v) {
                            if (choicesScroll.hasClients) {
                              choicesScroll.jumpTo(0);
                            }
                            setState(() => query = v.trim().toLowerCase());
                          },
                          decoration: InputDecoration(
                            suffixIcon: search.text.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Очистить поиск',
                                    icon: const SvoiIcon(
                                      LucideIcons.x,
                                      size: 16,
                                    ),
                                    onPressed: () {
                                      search.clear();
                                      setState(() => query = '');
                                    },
                                  ),
                            prefixIcon: const SvoiIcon(Icons.search, size: 18),
                            hintText: 'Найти сервер',
                          ),
                        ),
                      const SizedBox(height: 10),
                      if (c.servers.value.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Text(
                            'Добавьте подписку для сравнения серверов. Прямое соединение можно проверить уже сейчас.',
                            style: TextStyle(color: p.muted, height: 1.6),
                          ),
                        ),

                      if (expressive &&
                          selected.isNotEmpty &&
                          query.isNotEmpty) ...[
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final entry in c.servers.value.where(
                              (v) => selected.contains(v.id),
                            ))
                              InputChip(
                                key: ValueKey('speed-remove-${entry.id}'),
                                deleteButtonTooltipMessage:
                                    'Убрать из сравнения',
                                deleteIcon: const SvoiIcon(
                                  LucideIcons.x,
                                  size: 15,
                                ),
                                onDeleted: working
                                    ? null
                                    : () {
                                        setState(() {
                                          selected.remove(entry.id);
                                          error = '';
                                        });
                                        _save();
                                      },
                                label: Text(
                                  entry.country.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (visible.isNotEmpty)
                        SizedBox(
                          height: visible.length < 4
                              ? visible.length * 64.0 + 8
                              : 256,
                          child: Material(
                            color: Colors.transparent,
                            clipBehavior: Clip.antiAlias,
                            borderRadius: BorderRadius.circular(
                              expressive ? 18 : 9,
                            ),
                            child: Scrollbar(
                              controller: choicesScroll,
                              child: ListView.builder(
                                controller: choicesScroll,
                                primary: false,
                                padding: expressive
                                    ? const EdgeInsets.only(right: 8)
                                    : EdgeInsets.zero,
                                itemCount: visible.length,
                                itemBuilder: (context, i) {
                                  final s = visible[i];
                                  return CheckboxListTile(
                                    key: ValueKey('speed-server-${s.id}'),
                                    secondary: CountryMark(
                                      country: s.country,
                                      plain: true,
                                    ),
                                    selected: selected.contains(s.id),
                                    selectedTileColor: expressive
                                        ? p.secondaryContainer
                                        : p.selected,
                                    activeColor: expressive
                                        ? p.secondaryAccent
                                        : p.accent,
                                    tileColor: expressive
                                        ? Color.lerp(p.canvas, p.surface, .35)
                                        : null,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: !expressive
                                          ? BorderRadius.circular(9)
                                          : selected.contains(s.id)
                                          ? BorderRadius.circular(22)
                                          : BorderRadius.vertical(
                                              top: Radius.circular(
                                                i == 0 ? 18 : 6,
                                              ),
                                              bottom: Radius.circular(
                                                i + 1 == visible.length
                                                    ? 18
                                                    : 6,
                                              ),
                                            ),
                                      side: expressive
                                          ? BorderSide(
                                              color: p.surface,
                                              width: 1,
                                            )
                                          : BorderSide.none,
                                    ),
                                    dense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    value: selected.contains(s.id),
                                    onChanged: working || !s.availableForCore
                                        ? null
                                        : (value) {
                                            if (value == true &&
                                                selected.length >= 3) {
                                              setState(
                                                () => error = 'Можно сравнить до трёх серверов за один запуск.',
                                              );
                                              return;
                                            }
                                            setState(() {
                                              if (value == true) {
                                                selected.add(s.id);
                                              } else {
                                                selected.remove(s.id);
                                              }
                                              error = '';
                                            });
                                            _save();
                                          },
                                    title: Tooltip(
                                      message: s.country.title,
                                      excludeFromSemantics: true,
                                      child: Text(
                                        s.country.title,
                                        style: expressive
                                            ? const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              )
                                            : null,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    subtitle: Text(
                                      !s.availableForCore
                                          ? 'Недоступен для выбранного ядра'
                                          : s.json['fullProfile'] == true
                                          ? s.protocol
                                          : '${s.protocol} · ${s.country.label}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                      if (visible.isEmpty && c.servers.value.isNotEmpty)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: Text('Серверы не найдены. Измените поиск.'),
                        ),
                      const SizedBox(height: 14),
                      Text(
                        'Измеряем скорость до svoi.space. На других сайтах она может отличаться.',
                        style: TextStyle(
                          color: p.muted,
                          fontSize: 12,
                          height: 1.6,
                        ),
                      ),
                    ],
                  ),
                ),
              if (!showSetup)
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      selected.isEmpty
                          ? 'Только напрямую'
                          : 'Напрямую + ${selected.length} сервер${selected.length == 1 ? '' : 'а'}',
                      style: TextStyle(color: p.muted),
                    ),
                    if (!working)
                      TextButton(
                        onPressed: () => setState(() => showSetup = true),
                        child: const Text('Изменить серверы'),
                      ),
                  ],
                ),
              if (error.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    error,
                    style: TextStyle(color: p.error, height: 1.6),
                  ),
                ),
              if (working)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const LinearProgressIndicator(),
                      const SizedBox(height: 12),
                      Text(
                        starting
                            ? 'Запускаем сравнение…'
                            : stopping
                            ? 'Завершаем текущий замер…'
                            : '${active?['name'] ?? ''} · ${active == null ? 'Готовим маршрут' : phase(active)} · готово $completed из ${rows.length}',
                        style: TextStyle(color: p.muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              if (rows.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  working
                      ? 'Результаты по мере готовности'
                      : data['state'] == 'cancelled'
                      ? 'Проверка остановлена · готовые результаты сохранены'
                      : 'Последнее сравнение',
                  style: TextStyle(
                    color: p.ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 14),
                for (final row in rows)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Panel(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final details = Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                spacing: 18,
                                runSpacing: 10,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  routeIdentity(row),
                                  Text(
                                    phase(row),
                                    style: TextStyle(
                                      color: row['state'] == 'error'
                                          ? p.error
                                          : expressive && row['state'] == 'done'
                                          ? p.success
                                          : p.muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              Wrap(
                                spacing: 28,
                                runSpacing: 14,
                                children: [
                                  _metric(
                                    'Загрузка',
                                    number(row['downloadMbps']),
                                    'Мбит/с',
                                    p,
                                  ),
                                  _metric(
                                    'Отдача',
                                    number(row['uploadMbps']),
                                    'Мбит/с',
                                    p,
                                  ),
                                  _metric(
                                    'Отклик',
                                    number(row['latencyMs']),
                                    'мс',
                                    p,
                                  ),
                                ],
                              ),
                              if (row['downloadSeconds'] is num ||
                                  row['uploadSeconds'] is num)
                                Padding(
                                  padding: const EdgeInsets.only(top: 14),
                                  child: Text(
                                    'Загрузка: ${number(row['downloadSeconds'])} с · ${number((row['downloadBytes'] as num? ?? 0) / 1048576)} МиБ${row['downloadCapped'] == true ? ' · лимит данных' : ''}\nОтдача: ${number(row['uploadSeconds'])} с · ${number((row['uploadBytes'] as num? ?? 0) / 1048576)} МиБ${row['uploadCapped'] == true ? ' · лимит данных' : ''}',
                                    style: TextStyle(
                                      color: p.muted,
                                      fontSize: 12,
                                      height: 1.6,
                                    ),
                                  ),
                                ),
                              if (row['serverId'] != '' &&
                                  row['state'] == 'done' &&
                                  rows.firstOrNull?['state'] == 'done' &&
                                  (row['downloadFullWindow'] != true ||
                                      rows.firstOrNull?['downloadFullWindow'] !=
                                          true))
                                Padding(
                                  padding: const EdgeInsets.only(top: 14),
                                  child: Text(
                                    'Процент не рассчитан: загрузка на одном из маршрутов проверялась слишком короткое время.',
                                    style: TextStyle(
                                      color: p.muted,
                                      fontSize: 12,
                                      height: 1.6,
                                    ),
                                  ),
                                ),
                              if (row['serverId'] != '' &&
                                  rows.firstOrNull?['state'] == 'done' &&
                                  row['state'] == 'done' &&
                                  row['downloadFullWindow'] == true &&
                                  rows.firstOrNull?['downloadFullWindow'] ==
                                      true &&
                                  rows.firstOrNull?['downloadMbps'] is num &&
                                  row['downloadMbps'] is num &&
                                  ((rows.first['downloadMbps'] as num) > 0))
                                Padding(
                                  padding: const EdgeInsets.only(top: 15),
                                  child: Text(
                                    '${((row['downloadMbps'] as num) / (rows.first['downloadMbps'] as num) * 100).toStringAsFixed(0)}% от результата без VPN в этом тесте',
                                    style: TextStyle(
                                      color: p.muted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              if (row['warning']?.toString().isNotEmpty == true)
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Text(
                                    row['warning'].toString(),
                                    style: TextStyle(
                                      color: p.accent,
                                      fontSize: 12,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                              if (row['error']?.toString().isNotEmpty == true)
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Text(
                                    row['error'].toString(),
                                    style: TextStyle(
                                      color: p.error,
                                      fontSize: 12,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                            ],
                          );
                          final chart = SpeedChart(row: row, maxY: chartScale);
                          return constraints.maxWidth >= 800
                              ? Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    SizedBox(width: 448, child: details),
                                    const SizedBox(width: 32),
                                    Expanded(child: chart),
                                  ],
                                )
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    details,
                                    const SizedBox(height: 20),
                                    chart,
                                  ],
                                );
                        },
                      ),
                    ),
                  ),
                Text(
                  'Измерена скорость до svoi.space. На других сайтах результат может отличаться. Один замер не подтверждает ускорение VPN. Отклик — медиана HTTPS-запросов без нагрузки.',
                  style: TextStyle(color: p.muted, fontSize: 12, height: 1.6),
                ),
              ],
            ],
          ),
        ),
        if (!expressive) const Divider(height: 1),
        Container(
          margin: expressive ? const EdgeInsets.fromLTRB(18, 0, 18, 14) : null,
          decoration: expressive
              ? BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(28),
                )
              : null,
          padding: expressive
              ? const EdgeInsets.fromLTRB(18, 10, 10, 10)
              : const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (tunActive)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    'Для сравнения сначала отключите TUN на вкладке «Подключение». SVOI не отключает VPN автоматически.',
                    style: TextStyle(color: p.accent, height: 1.6),
                  ),
                ),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 14,
                runSpacing: 8,
                children: [
                  Text(
                    'До ${(selected.length + 1) * 48} МиБ · обычно 10–20 с на маршрут',
                    style: TextStyle(color: p.muted, fontSize: 12),
                  ),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        style: expressive
                            ? _toolAction(context, active: working)
                            : null,
                        onPressed:
                            working ||
                                tunActive ||
                                c.busy.value ||
                                c.connectionPhase.value.isNotEmpty
                            ? null
                            : start,
                        icon: const SvoiIcon(
                          Icons.play_arrow_rounded,
                          size: 19,
                        ),
                        label: Text(
                          working ? 'Идёт замер…' : 'Сравнить скорость',
                        ),
                      ),
                      if (working)
                        OutlinedButton.icon(
                          onPressed: stopping ? null : stop,
                          icon: const SvoiIcon(Icons.stop_rounded, size: 18),
                          label: Text(
                            stopping ? 'Останавливаем…' : 'Остановить',
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _metric(String label, String value, String unit, SvoiColors p) =>
      SizedBox(
        width: 130,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: p.muted, fontSize: 12)),
            const SizedBox(height: 5),
            RichText(
              text: TextSpan(
                style: TextStyle(color: p.ink, fontFamily: 'Segoe UI'),
                children: [
                  TextSpan(
                    text: value,
                    style: TextStyle(
                      color: !isExpressive(context)
                          ? p.ink
                          : switch (label) {
                              'Загрузка' => p.accent,
                              'Отдача' => p.secondaryAccent,
                              _ => p.ink,
                            },
                      fontFeatures: const [FontFeature.tabularFigures()],
                      fontSize: isExpressive(context) ? 28 : 25,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextSpan(
                    text: ' $unit',
                    style: TextStyle(color: p.muted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}
