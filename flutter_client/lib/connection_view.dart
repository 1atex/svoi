part of 'main.dart';

String clockLabel(DateTime? time) {
  if (time == null) return 'ещё не проверено';
  final local = time.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  final now = DateTime.now();
  final day =
      local.year == now.year && local.month == now.month && local.day == now.day
      ? ''
      : '${two(local.day)}.${two(local.month)} ';
  return '$day${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
}

String modeLabel(String? mode, Map<String, dynamic>? routing) => switch (mode) {
  'tun' => switch (routing?['mode']) {
    'include' => 'Выбранные приложения',
    'exclude' => 'Приложения с исключениями',
    _ => 'Все приложения',
  },
  'system' => 'Системный прокси',
  'local' => 'Ручной прокси',
  _ => 'Не задан',
};

class ConnectionView {
  ConnectionView(this.c);
  final SvoiController c;
  Map<String, dynamic> get state => c.connection.value;
  bool get running => state['state'] == 'running';
  String get phase => c.connectionPhase.value.isNotEmpty
      ? c.connectionPhase.value
      : switch (state['state']) {
          'starting' => 'starting',
          'stopping' => 'stopping',
          _ => c.checking.value ? 'checking' : '',
        };
  bool get switching => phase.isNotEmpty && phase != 'checking';
  String get error => c.connectionIssue.value.isNotEmpty
      ? c.connectionIssue.value
      : state['error']?.toString() ?? '';
  bool get verified =>
      running && state['checked'] == true && error.isEmpty && phase.isEmpty;
  DateTime? get checkedAt =>
      DateTime.tryParse(state['checkedAt']?.toString() ?? '');
  UserFailure get failure => connectionFailure(
    error,
    running: running,
    available: state['available'] == true,
  );
  String get title => switch (phase) {
    'starting' => 'Подключаемся…',
    'switching' => 'Меняем сервер…',
    'scenario' => 'Применяем сценарий…',
    'checking' => 'VPN включён',
    'stopping' => 'Отключаемся…',
    _ =>
      verified
          ? 'Подключено'
          : running
          ? 'VPN включён'
          : error.isNotEmpty
          ? failure.title
          : state['available'] != true
          ? 'Ядро недоступно'
          : 'VPN выключен',
  };
  bool get needsStatus =>
      phase.isNotEmpty || error.isNotEmpty || state['available'] != true;
  String get detail => switch (phase) {
    'starting' => 'Запускаем соединение с выбранными настройками.',
    'switching' => 'Готовим новый профиль и переключаем соединение.',
    'scenario' => c.scenarioApplying.value,
    'checking' => 'Соединение запущено. Проверяем интернет; VPN можно отключить или переключить.',
    'stopping' => 'Завершаем соединение и восстанавливаем настройки.',
    _ =>
      verified
          ? 'HTTPS-проверка пройдена · ${clockLabel(checkedAt)}'
          : running
          ? error.isEmpty
                ? 'Ядро работает. Доступ в интернет ещё не проверен.'
                : failure.text
          : error.isNotEmpty
          ? failure.action
          : state['available'] != true
          ? 'Проверьте установку ядра в параметрах подключения.'
          : 'Нажмите на кнопку включения, чтобы подключиться.',
  };
}

class ConnectionPath extends StatelessWidget {
  const ConnectionPath({super.key, required this.view});
  final ConnectionView view;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
    decoration: BoxDecoration(
      color: appColors(context).canvas.withValues(alpha: .6),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      children: [
        Row(
          children: [
            _step(
              LucideIcons.monitor,
              'Ваш ПК',
              'Клиент открыт',
              appColors(context).muted,
            ),
            _line(context, view.running),
            _step(
              LucideIcons.shield,
              'VPN',
              view.phase == 'stopping'
                  ? 'Завершается…'
                  : view.running
                  ? '${coreLabel(view.state['core'] as String?)} запущен'
                  : 'Не запущен',
              view.running
                  ? appColors(context).accent
                  : appColors(context).muted,
            ),
            _line(context, view.verified),
            _step(
              LucideIcons.globe,
              'Интернет',
              view.verified
                  ? 'HTTPS: ответ'
                  : view.phase == 'checking'
                  ? 'Проверяем…'
                  : view.running && view.error.isNotEmpty
                  ? 'Нет ответа'
                  : 'Не проверен',
              view.verified
                  ? appColors(context).success
                  : view.error.isNotEmpty
                  ? appColors(context).error
                  : appColors(context).muted,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          view.state['mode'] == 'tun' &&
                  (view.state['routing']?['mode'] == 'include' ||
                      view.state['routing']?['mode'] == 'exclude')
              ? 'Проверка из SVOI · маршрут зависит от правил приложений'
              : 'Сквозная проверка · доступность VPN-сервера отдельно не измеряется',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 10, color: appColors(context).muted),
        ),
      ],
    ),
  );
  Widget _line(BuildContext context, bool active) => Container(
    width: 20,
    height: 1,
    color: active
        ? appColors(context).accent.withValues(alpha: .6)
        : appColors(context).edge,
  );
  Widget _step(IconData icon, String title, String detail, Color color) =>
      Expanded(
        child: Column(
          children: [
            SvoiIcon(icon, size: 20, color: color),
            const SizedBox(height: 7),
            Text(
              title,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 4),
            Text(
              detail,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, color: color),
            ),
          ],
        ),
      );
}

Future<void> showDiagnostics(
  BuildContext context,
  SvoiController c,
) => showDialog<void>(
  context: context,
  builder: (dialog) => _SvoiDialog(
    title: const SheetTitle('Диагностика соединения', LucideIcons.activity),
    content: SizedBox(
      width: 540,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          c.connection,
          c.connectionPhase,
          c.connectionIssue,
          c.checking,
          c.scenarioApplying,
          c.selected,
          c.servers,
          c.mode,
          c.preferences,
        ]),
        builder: (context, _) {
          final view = ConnectionView(c), state = c.connection.value;
          final colors = appColors(context);
          final fill = PanelFill.of(context);
          final target = view.running ? state['serverId'] : c.selected.value;
          final server = c.servers.value
              .where((v) => v.id == target)
              .firstOrNull;
          final title = view.running ? state['serverName'] as String? : null;
          final mode = view.running ? state['mode'] : c.mode.value;
          final routing = view.running
              ? state['routing']
              : c.preferences.value['routing'];
          final core = coreLabel(state['core'] as String?);
          final version = (state['version'] as String? ?? '').trim();
          final fields = <String, String>{
            view.running
                ? 'Активный сервер'
                : 'Выбранный сервер': title?.isNotEmpty == true
                ? title!
                : server?.country.title ?? (view.running ? '—' : 'Не выбран'),
            'Режим': modeLabel(
              mode,
              routing == null ? null : Map<String, dynamic>.from(routing),
            ),
            'Ядро': version.isEmpty
                ? core
                : version.toLowerCase().startsWith(core.toLowerCase())
                ? version
                : '$core · $version',
            if (view.running && view.checkedAt != null && !view.verified)
              'Проверка': clockLabel(view.checkedAt),
            if (view.running && state['socksPort'] != null)
              'SOCKS5': '127.0.0.1:${state['socksPort']}',
            if (view.running && state['httpPort'] != null)
              'HTTP': '127.0.0.1:${state['httpPort']}',
          };
          return SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isExpressive(context)
                        ? fill.surface(colors, active: view.running)
                        : colors.canvas,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SvoiIcon(
                        view.verified
                            ? LucideIcons.shieldCheck
                            : LucideIcons.shield,
                        size: 24,
                        color: view.running ? fill.tone(colors) : colors.accent,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              view.title,
                              style: TextStyle(
                                color: colors.ink,
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (view.needsStatus || view.running) ...[
                              const SizedBox(height: 4),
                              Text(
                                view.detail,
                                style: TextStyle(
                                  color: colors.muted,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: colors.canvas,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: [
                      for (final field in fields.entries) ...[
                        if (field.key != fields.keys.first)
                          const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 2,
                                child: Text(
                                  field.key,
                                  style: TextStyle(
                                    color: colors.muted,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                flex: 3,
                                child: SelectableText(
                                  field.value,
                                  textAlign: TextAlign.end,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                PublicIPLine(c: c),
                TextButton.icon(
                  onPressed: () {
                    Navigator.pop(dialog);
                    showDesktopSheet(
                      context,
                      'Проверить сайт',
                      SiteCheckPanel(c: c),
                    );
                  },
                  icon: const SvoiIcon(LucideIcons.search, size: 16),
                  label: const Text('Проверить сайт'),
                ),
                if (view.error.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SelectableText(
                    view.error,
                    style: TextStyle(
                      color: colors.error,
                      fontFamily: 'Consolas',
                      fontSize: 12,
                      height: 1.45,
                    ),
                  ),
                ],
                if (view.running &&
                    (mode == 'tun' &&
                            ['include', 'exclude'].contains(routing?['mode']) ||
                        view.error.isNotEmpty)) ...[
                  const SizedBox(height: 10),
                  Text(
                    'SVOI проверяет один адрес. Если вы выбрали отдельные приложения, результат зависит от правил для SVOI.',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.muted,
                      height: 1.45,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => showLogs(context, c),
        child: const Text('Журнал ядра'),
      ),
      ListenableBuilder(
        listenable: Listenable.merge([
          c.busy,
          c.connection,
          c.checking,
          c.connectionPhase,
        ]),
        builder: (context, _) => c.connection.value['state'] != 'running'
            ? const SizedBox.shrink()
            : TextButton(
                onPressed:
                    c.busy.value ||
                        c.checking.value ||
                        c.connectionPhase.value.isNotEmpty
                    ? null
                    : c.check,
                child: const Text('Повторить проверку'),
              ),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(dialog),
        child: const Text('Закрыть'),
      ),
    ],
  ),
);
