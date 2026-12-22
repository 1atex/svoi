part of 'main.dart';

const clientVersion = String.fromEnvironment(
  'SVOI_VERSION',
  defaultValue: '0.7.1-rc.4',
);

String get clientDisplayVersion =>
    clientVersion == '0.7.1-rc.4' ? '0.7.1 Release Candidate 4' : clientVersion;

class ConfigPane extends StatefulWidget {
  const ConfigPane({
    super.key,
    required this.c,
    required this.name,
    required this.text,
  });
  final SvoiController c;
  final String name, text;
  @override
  State<ConfigPane> createState() => _ConfigPaneState();
}

class _ConfigPaneState extends State<ConfigPane> {
  Timer? reset;
  String? feedback;
  @override
  void dispose() {
    reset?.cancel();
    super.dispose();
  }

  Future<void> copy() async {
    String result;
    try {
      await Clipboard.setData(ClipboardData(text: widget.text));
      result = 'Скопировано';
    } on PlatformException {
      result = 'Ошибка копирования';
    }
    if (!mounted) return;
    setState(() => feedback = result);
    reset?.cancel();
    reset = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => feedback = null);
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Wrap(
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: copy,
              icon: SvoiIcon(
                feedback == 'Скопировано'
                    ? LucideIcons.check
                    : LucideIcons.copy,
                size: 16,
              ),
              label: Text(feedback ?? 'Копировать'),
            ),
            TextButton.icon(
              onPressed: () =>
                  widget.c.action(() => saveText(widget.name, widget.text)),
              icon: const SvoiIcon(LucideIcons.download, size: 16),
              label: const Text('Сохранить файл'),
            ),
          ],
        ),
      ),
      Expanded(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: appColors(context).canvas,
            border: Border.all(color: appColors(context).edge),
            borderRadius: BorderRadius.circular(10),
          ),
          child: SingleChildScrollView(
            primary: false,
            padding: const EdgeInsets.all(16),
            child: _ConfigText(widget.text),
          ),
        ),
      ),
    ],
  );
}

class _ConfigText extends StatelessWidget {
  const _ConfigText(this.text);
  final String text;
  static final field = RegExp(r'^([ \t]*)("[\w.-]+")(?=\s*:)', multiLine: true);
  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontFamily: 'Consolas', fontSize: 13, height: 1.55);
    if (text.length > 65536) return SelectableText(text, style: style);
    final highlight = TextStyle(color: appColors(context).accent);
    final tokens = <InlineSpan>[];
    var offset = 0;
    for (final match in field.allMatches(text)) {
      tokens.add(
        TextSpan(text: text.substring(offset, match.start + match[1]!.length)),
      );
      tokens.add(TextSpan(text: match[2], style: highlight));
      offset = match.end;
    }
    tokens.add(TextSpan(text: text.substring(offset)));
    return SelectableText.rich(TextSpan(children: tokens), style: style);
  }
}

Future<void> saveText(String name, String content) async {
  final path = await windowChannel.invokeMethod<String>('saveFile', name);
  if (path != null) await File(path).writeAsString(content, flush: true);
}

Future<bool> confirmAction(
  BuildContext context,
  String title,
  String text, {
  String action = 'Продолжить',
  bool destructive = false,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: SheetTitle(title, LucideIcons.circleAlert),
        content: SizedBox(width: 440, child: Text(text)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  )
                : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

Future<Map<String, String>?> editFields(
  BuildContext context,
  String title,
  Map<String, String> labels,
  Map<String, dynamic> initial, {
  String? hint,
}) {
  final values = {
    for (final key in labels.keys) key: initial[key]?.toString() ?? '',
  };
  final form = GlobalKey<FormState>();
  void save(BuildContext dialog) {
    if (form.currentState!.validate()) Navigator.pop(dialog, values);
  }

  return showDialog<Map<String, String>>(
    context: context,
    builder: (context) => AlertDialog(
      title: SheetTitle(title, LucideIcons.slidersHorizontal),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 6, right: 8),
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hint != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Text(
                      hint,
                      style: TextStyle(color: appColors(context).muted),
                    ),
                  ),
                for (final entry in labels.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: TextFormField(
                      initialValue: values[entry.key],
                      autofocus: entry.key == labels.keys.first,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      textInputAction: entry.key == 'processes'
                          ? TextInputAction.newline
                          : entry.key == labels.keys.last
                          ? TextInputAction.done
                          : TextInputAction.next,
                      onFieldSubmitted:
                          entry.key == labels.keys.last &&
                              entry.key != 'processes'
                          ? (_) => save(context)
                          : null,
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        if (text.isEmpty) return null;
                        if (entry.key == 'url') {
                          final uri = Uri.tryParse(text);
                          if (uri == null ||
                              uri.scheme != 'https' ||
                              uri.host.isEmpty) {
                            return 'Введите HTTPS-ссылку на подписку';
                          }
                        }
                        if (entry.key == 'familyIp' &&
                            InternetAddress.tryParse(text) == null) {
                          return 'Введите IPv4 или IPv6 без порта';
                        }
                        return null;
                      },
                      maxLines: entry.key == 'processes' ? 7 : 1,
                      decoration: InputDecoration(labelText: entry.value),
                      autocorrect: false,
                      enableSuggestions: false,
                      onChanged: (value) => values[entry.key] =
                          ['familyIp', 'url'].contains(entry.key)
                          ? value.trim()
                          : value,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: () => save(context),
          child: const Text('Сохранить'),
        ),
      ],
    ),
  );
}

class FeatureBody extends StatelessWidget {
  const FeatureBody({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final inset = box.maxWidth < 680 ? 14.0 : 24.0;
      return ListView(
        padding: EdgeInsets.all(inset),
        children: [
          for (final child in children)
            Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1080),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: SizedBox(width: double.infinity, child: child),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class WorkspaceTitle extends StatelessWidget {
  const WorkspaceTitle(this.title, {super.key, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: appColors(context).ink,
                fontWeight: isExpressive(context)
                    ? FontWeight.w700
                    : FontWeight.w600,
                fontSize: isExpressive(context) ? 24 : 22,
                height: 1.3,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
      if (subtitle != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            subtitle!,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: appColors(context).muted,
            ),
          ),
        ),
    ],
  );
}

class Section extends StatelessWidget {
  const Section(
    this.title, {
    super.key,
    required this.children,
    this.subtitle,
    this.showHeading = true,
  });
  final String title;
  final String? subtitle;
  final bool showHeading;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (showHeading &&
          context.findAncestorWidgetOfExactType<SettingsDetailPage>()?.title !=
              title) ...[
        WorkspaceTitle(title, subtitle: subtitle),
        const SizedBox(height: 16),
      ] else if (subtitle != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(
            subtitle!,
            style: TextStyle(height: 1.5, color: appColors(context).muted),
          ),
        ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ],
  );
}

Future<void> editSource(
  BuildContext context,
  SvoiController c,
  Map<String, dynamic> source, {
  bool inspect = false,
}) async {
  final owner = c.group.value['owner'] != false;
  final dev = owner && c.preferences.value['devMode'] == true;
  final entries = c.servers.value
      .where((v) => v.json['subscriptionId'] == source['id'])
      .toList();
  final counts = <String, int>{};
  for (final entry in entries) {
    final protocol = entry.protocol;
    if (protocol.isNotEmpty) {
      counts.update(protocol, (n) => n + 1, ifAbsent: () => 1);
    }
  }
  final protocols = counts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final name = subscriptionDisplayName(source);
  await showDialog<void>(
    context: context,
    builder: (dialog) => DefaultTabController(
      length: dev
          ? 4
          : owner
          ? 3
          : 1,
      initialIndex: inspect && dev ? 3 : 0,
      child: Dialog(
        clipBehavior: Clip.antiAlias,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: dev ? 850 : 680,
            maxHeight: dev ? 710 : 610,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 10, 8),
                child: Row(
                  children: [
                    SurfaceIcon(
                      source['remote'] == true
                          ? LucideIcons.layers
                          : LucideIcons.fileCode,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Tooltip(
                            message: name,
                            excludeFromSemantics: true,
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 19,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            [
                              if (source['remote'] == true)
                                source['host'] ?? 'Подписка'
                              else
                                'Импорт из файла',
                              serverCount(entries.length),
                            ].join('   ·   '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: appColors(context).muted,
                              fontSize: 12,
                            ),
                          ),
                        ],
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
              if (owner)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    labelColor: appColors(context).accent,
                    indicatorColor: appColors(context).accent,
                    tabs: [
                      const Tab(text: 'Обзор'),
                      if (owner) const Tab(text: 'Xray Connect'),
                      if (owner) const Tab(text: 'История IP'),
                      if (dev) const Tab(text: 'Инфраструктура'),
                    ],
                  ),
                ),
              Expanded(
                child: TabBarView(
                  children: [
                    ListView(
                      padding: const EdgeInsets.all(20),
                      children: [
                        if (protocols.isNotEmpty) ...[
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final entry in protocols)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: appColors(context).canvas,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text.rich(
                                    TextSpan(
                                      children: [
                                        TextSpan(
                                          text: entry.key,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        TextSpan(
                                          text: '  ${entry.value}',
                                          style: TextStyle(
                                            color: appColors(context).accent,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                ),
                            ],
                          ),
                        ] else
                          Text(
                            'Нет серверов для выбранного ядра',
                            style: TextStyle(color: appColors(context).muted),
                          ),
                        if (subscriptionUpdated(source).isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              subscriptionUpdated(source),
                              style: TextStyle(
                                color: appColors(context).muted,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        SubscriptionDetails(source: source),
                        for (final warning
                            in source['report']?['warnings'] ?? [])
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              warning.toString(),
                              style: TextStyle(
                                color: appColors(context).accent,
                              ),
                            ),
                          ),
                        const SizedBox(height: 18),
                        if (owner)
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () async {
                                  Navigator.pop(dialog);
                                  final fields = await editFields(
                                    context,
                                    'Настройки подписки',
                                    {
                                      'name': 'Название',
                                      if (source['remote'] == true) 'url': 'Новая HTTPS-ссылка (необязательно)',
                                    },
                                    {'name': source['name']},
                                    hint: 'Пустая ссылка сохраняет текущую. Изменения URL применятся после обновления подписки.',
                                  );
                                  if (fields == null) return;
                                  await c.mutateGroup(
                                    'subscriptions/${Uri.encodeComponent(source['id'])}',
                                    body: fields,
                                  );
                                  if (c.message.value.isEmpty &&
                                      (fields['url']?.isNotEmpty ?? false)) {
                                    await c.refreshSource(source['id']);
                                  }
                                },
                                icon: const SvoiIcon(
                                  Icons.edit_outlined,
                                  size: 16,
                                ),
                                label: const Text('Изменить'),
                              ),
                              if (source['remote'] == true)
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    await c.action(() async {
                                      final exported = await c.api.request(
                                        'subscription/export?id=${Uri.encodeComponent(source['id'])}',
                                      );
                                      await saveText(
                                        'svoi-subscription.txt',
                                        exported['text'] ??
                                            jsonEncode(exported),
                                      );
                                    });
                                  },
                                  icon: const SvoiIcon(
                                    LucideIcons.download,
                                    size: 16,
                                  ),
                                  label: const Text('Сохранить оригинал'),
                                ),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: appColors(context).error,
                                ),
                                icon: const SvoiIcon(
                                  LucideIcons.trash2,
                                  size: 16,
                                ),
                                onPressed: () async {
                                  Navigator.pop(dialog);
                                  if (!await confirmAction(
                                    context,
                                    'Удалить подписку?',
                                    '«${source['name']}» и все её серверы будут удалены из списка. Активное соединение сохранится до отключения.',
                                    action: 'Удалить',
                                    destructive: true,
                                  )) {
                                    return;
                                  }
                                  await c.mutateGroup(
                                    'subscriptions/${Uri.encodeComponent(source['id'])}',
                                    method: 'DELETE',
                                  );
                                },
                                label: Text(
                                  'Удалить',
                                  style: TextStyle(
                                    color: appColors(context).error,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    if (owner)
                      SubscriptionTools(c: c, source: source, history: false),
                    if (owner)
                      SubscriptionTools(c: c, source: source, history: true),
                    if (dev) SubscriptionInfra(c: c, source: source),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> receivePreview(
  BuildContext context,
  SvoiController c,
  String code,
) async {
  try {
    final data = await c.api.request(
      'transfer/preview',
      method: 'POST',
      body: {'code': code},
    );
    if (!context.mounted) return;
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: SheetTitle('Получить «${data['name']}»', LucideIcons.fileInput),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Источников: ${(data['sources'] as List).length}. Серверов в файле: ${data['servers']}.',
                ),
                const SizedBox(height: 12),
                for (final source in data['sources'])
                  Text(
                    '• ${source['name']} · ${source['remote'] == true ? 'загрузится с ${source['host']}' : 'из файла'}',
                  ),
                const SizedBox(height: 16),
                const Text(
                  'Будут перенесены параметры профиля и ссылки подписок. Подписки загрузятся на этом ПК. Текущее VPN-соединение будет остановлено.',
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 'replace'),
            child: const Text('Заменить текущий'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'new'),
            child: const Text('Добавить профиль'),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'replace' &&
        !await confirmAction(
          context,
          'Заменить текущий профиль?',
          'Параметры запроса и все подписки текущего профиля будут заменены.',
        )) {
      return;
    }
    await c.receiveProfile(code, replace: choice == 'replace');
  } catch (e) {
    c.message.value = e.toString();
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key, required this.c});
  final SvoiController c;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([c.group, c.sessions, c.busy]),
    builder: (context, _) {
      final group = c.group.value,
          identity = Map<String, dynamic>.from(group['identity'] ?? {});
      return FeatureBody(
        children: [
          Section(
            'Ваши профили',
            subtitle: 'У каждого профиля свои подписки и параметры запроса.',
            children: [
              for (final session in c.sessions.value)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  selected: session['token'] == c.api.token,
                  selectedTileColor: appColors(context).selected,
                  selectedColor: appColors(context).ink,
                  leading: SvoiIcon(
                    LucideIcons.users,
                    color: appColors(context).muted,
                    size: 19,
                  ),
                  title: Text(
                    session['name'],
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: session['token'] == c.api.token
                      ? Tooltip(
                          message: 'Активный профиль',
                          child: SvoiIcon(
                            LucideIcons.circleCheck,
                            size: 20,
                            color: appColors(context).success,
                          ),
                        )
                      : const SvoiIcon(LucideIcons.chevronRight, size: 16),
                  onTap: c.busy.value || session['token'] == c.api.token
                      ? null
                      : () async {
                          if (c.connection.value['state'] == 'running' &&
                              !await confirmAction(
                                context,
                                'Сменить профиль?',
                                'Текущий VPN будет отключён.',
                                action: 'Сменить профиль',
                              )) {
                            return;
                          }
                          await c.switchProfile(session['token']);
                        },
                ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  OutlinedButton.icon(
                    onPressed: c.busy.value
                        ? null
                        : () async {
                            final fields = await editFields(
                              context,
                              'Новый профиль',
                              {'name': 'Название'},
                              {'name': 'Моя сеть'},
                              hint: 'При создании профиля текущее VPN-соединение отключится.',
                            );
                            if (fields != null) {
                              await c.createProfile(fields['name']!.trim());
                            }
                          },
                    icon: const SvoiIcon(LucideIcons.plus, size: 17),
                    label: const Text('Создать'),
                  ),
                  OutlinedButton.icon(
                    onPressed: c.busy.value
                        ? null
                        : () => importDialog(context, c),
                    icon: const SvoiIcon(LucideIcons.fileInput, size: 17),
                    label: const Text('Получить профиль'),
                  ),
                  FilledButton.icon(
                    onPressed: c.busy.value
                        ? null
                        : () async {
                            await c.action(() async {
                              final result = await c.api.request(
                                'transfer/export',
                                method: 'POST',
                              );
                              if (!context.mounted) return;
                              await showDialog<void>(
                                context: context,
                                builder: (context) => AlertDialog(
                                  scrollable: true,
                                  title: const SheetTitle(
                                    'Поделиться профилем',
                                    Icons.ios_share,
                                  ),
                                  content: SizedBox(
                                    width: 560,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Ссылок подписок: ${result['remoteSources']}. Встроенных серверов: ${result['servers']}.',
                                        ),
                                        const SizedBox(height: 16),
                                        const Text(
                                          'Код даёт доступ к подпискам. Копии профиля не синхронизируются. Отозвать доступ по коду нельзя.',
                                        ),
                                        const SizedBox(height: 16),
                                        SizedBox(
                                          height: 110,
                                          child: SingleChildScrollView(
                                            child: SelectableText(
                                              result['code'],
                                              style: const TextStyle(
                                                fontFamily: 'Consolas',
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () async {
                                        await saveText(
                                          'svoi-profile.svoi',
                                          result['code'],
                                        );
                                      },
                                      child: const Text('Сохранить .svoi'),
                                    ),
                                    FilledButton(
                                      onPressed: () async {
                                        await Clipboard.setData(
                                          ClipboardData(text: result['code']),
                                        );
                                        if (context.mounted) {
                                          Navigator.pop(context);
                                        }
                                      },
                                      child: const Text('Копировать код'),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: const Text('Закрыть'),
                                    ),
                                  ],
                                ),
                              );
                            });
                          },
                    icon: const SvoiIcon(Icons.ios_share, size: 17),
                    label: const Text('Поделиться'),
                  ),
                ],
              ),
            ],
          ),
          Section(
            'Параметры запроса',
            subtitle:
                'Эти данные отправляются провайдеру при обновлении подписок.',
            children: [
              LayoutBuilder(
                builder: (context, box) => Wrap(
                  spacing: 18,
                  runSpacing: 16,
                  children: [
                    for (final entry in {
                      'hwid': 'HWID',
                      'os': 'ОС',
                      'model': 'Устройство',
                      'locale': 'Язык',
                      'userAgent': 'User-Agent',
                      'familyIp': 'Общий IP группы',
                    }.entries)
                      SizedBox(
                        width: box.maxWidth >= 550
                            ? (box.maxWidth - 18) / 2
                            : box.maxWidth,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entry.value,
                              style: TextStyle(
                                color: appColors(context).muted,
                                fontSize: 12,
                              ),
                            ),
                            const SizedBox(height: 4),
                            SelectableText(
                              (identity[entry.key]?.toString().trim() ?? '')
                                      .isEmpty
                                  ? '—'
                                  : identity[entry.key].toString(),
                              style: const TextStyle(
                                fontFamily: 'Consolas',
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(height: 30),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: c.busy.value
                      ? null
                      : () async {
                          final result = await editFields(
                            context,
                            'Параметры запроса',
                            {
                              'hwid': 'HWID',
                              'os': 'ОС',
                              'model': 'Устройство',
                              'locale': 'Язык',
                              'userAgent': 'User-Agent',
                              'familyIp': 'Общий IP группы (необязательно)',
                            },
                            identity,
                            hint: 'Общий IP задаёт заголовок X-Remnawave-Real-IP и не меняет внешний адрес. Оставьте поле пустым, чтобы убрать заголовок. После изменения перенесите профиль на другие устройства заново.',
                          );
                          if (result != null) {
                            await c.mutateGroup(
                              'identity',
                              body: {'identity': result},
                            );
                          }
                        },
                  icon: const SvoiIcon(Icons.edit_outlined, size: 16),
                  label: const Text('Изменить параметры'),
                ),
              ),
            ],
          ),
          Section(
            'Локальные устройства',
            subtitle: 'Перенос по коду создаёт независимую копию профиля.',
            children: [
              if ((group['devices'] as List? ?? []).isEmpty)
                Text(
                  'В группе пока нет устройств',
                  style: TextStyle(color: appColors(context).muted),
                ),
              for (final device in group['devices'] ?? [])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const SurfaceIcon(LucideIcons.monitor),
                  title: Text(
                    device['name'] == 'Windows · Flutter'
                        ? 'Windows'
                        : device['name'],
                  ),
                  subtitle: Text(device['platform']),
                  trailing: device['owner'] == true
                      ? const Text('Владелец')
                      : IconButton(
                          tooltip: 'Отозвать доступ',
                          icon: const SvoiIcon(Icons.person_remove_outlined),
                          onPressed: c.busy.value
                              ? null
                              : () async {
                                  if (await confirmAction(
                                    context,
                                    'Отозвать доступ?',
                                    'Скачанные ранее конфигурации останутся на устройстве.',
                                    action: 'Отозвать доступ',
                                    destructive: true,
                                  )) {
                                    await c.mutateGroup(
                                      'devices/${Uri.encodeComponent(device['id'])}',
                                      method: 'DELETE',
                                    );
                                  }
                                },
                        ),
                ),
            ],
          ),
        ],
      );
    },
  );
}

class RoutingPage extends StatelessWidget {
  const RoutingPage({super.key, required this.c});
  final SvoiController c;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([c.preferences, c.busy]),
    builder: (context, _) {
      final routing = Map<String, dynamic>.from(
        c.preferences.value['routing'] ?? {'mode': 'all', 'processes': []},
      );
      final processes = List<String>.from(routing['processes'] ?? []);
      return FeatureBody(
        children: [
          Section(
            'Трафик приложений',
            subtitle: 'Работает в режиме TUN. Изменения применятся после переподключения VPN.',
            children: [
              for (final entry in {
                'all': 'Все приложения',
                'include': 'Только выбранные',
                'exclude': 'Все, кроме выбранных',
              }.entries)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                  selected: routing['mode'] == entry.key,
                  selectedTileColor: appColors(context).selected,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                  leading: SvoiIcon(
                    routing['mode'] == entry.key
                        ? Icons.radio_button_checked
                        : Icons.radio_button_off,
                    color: appColors(context).accent,
                  ),
                  title: Text(entry.value),
                  onTap: c.busy.value
                      ? null
                      : () async {
                          if (entry.key != 'all' && processes.isEmpty) {
                            c.message.value =
                                'Сначала добавьте хотя бы одно приложение.';
                            return;
                          }
                          await c.settings({
                            'routing': {...routing, 'mode': entry.key},
                          });
                        },
                ),
              const Divider(),
              const SizedBox(height: 12),
              for (final process in processes)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const SvoiIcon(Icons.apps),
                  title: Text(process),
                  trailing: IconButton(
                    tooltip: 'Убрать из списка',
                    icon: const SvoiIcon(Icons.close),
                    onPressed: c.busy.value
                        ? null
                        : () {
                            final next = processes
                                .where((p) => p != process)
                                .toList();
                            c.settings({
                              'routing': {
                                'mode': next.isEmpty ? 'all' : routing['mode'],
                                'processes': next,
                              },
                            });
                          },
                  ),
                ),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  FilledButton.icon(
                    onPressed: c.busy.value
                        ? null
                        : () => c.action(() async {
                            final path = await windowChannel
                                .invokeMethod<String>('openExe');
                            if (path != null) {
                              c.preferences.value = await c.api.request(
                                'settings',
                                method: 'PUT',
                                body: {
                                  ...c.preferences.value,
                                  'routing': {
                                    ...routing,
                                    'processes': {...processes, path}.toList(),
                                  },
                                },
                              );
                            }
                          }),
                    icon: const SvoiIcon(Icons.add),
                    label: const Text('Выбрать EXE'),
                  ),
                  OutlinedButton(
                    onPressed: c.busy.value
                        ? null
                        : () async {
                            final result = await editFields(
                              context,
                              'Список приложений',
                              {
                                'processes': 'Имя EXE или полный путь, по одному на строку',
                              },
                              {'processes': processes.join('\n')},
                            );
                            if (result == null) return;
                            final list = result['processes']!
                                .split('\n')
                                .map((s) => s.trim())
                                .where((s) => s.isNotEmpty)
                                .toList();
                            await c.settings({
                              'routing': {
                                'mode': list.isEmpty ? 'all' : routing['mode'],
                                'processes': list,
                              },
                            });
                          },
                    child: const Text('Ввести вручную'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Дочерние процессы приложения могут иметь другие имена. Добавьте их отдельно, если часть трафика идёт вне выбранного правила.',
                style: TextStyle(color: appColors(context).muted, height: 1.5),
              ),
            ],
          ),
        ],
      );
    },
  );
}

typedef RemoteAction = Future<void> Function(String action, Object? body);

class RemotePanel extends StatefulWidget {
  const RemotePanel({
    super.key,
    required this.c,
    required this.path,
    required this.builder,
  });
  final SvoiController c;
  final String path;
  final Widget Function(BuildContext, Map<String, dynamic>, bool, RemoteAction)
  builder;
  @override
  State<RemotePanel> createState() => _RemotePanelState();
}

class _RemotePanelState extends State<RemotePanel> {
  Map<String, dynamic> data = {};
  bool loading = false, acting = false;
  String error = '';
  Timer? timer;
  @override
  void initState() {
    super.initState();
    widget.c.foreground.addListener(visibilityChanged);
    unawaited(refresh());
  }

  void visibilityChanged() {
    timer?.cancel();
    if (widget.c.visible) unawaited(refresh());
  }

  Future<void> refresh() async {
    if (loading || !mounted) return;
    loading = true;
    try {
      if (widget.c.visible) {
        final result = await widget.c.api.request(
          widget.path == 'zapret'
              ? 'zapret?summary=1${data['resultsRevision'] != null ? '&since=${data['resultsRevision']}' : ''}'
              : widget.path,
        );
        final sameResults = result.remove('resultsUnchanged') == true;
        final previous = sameResults
            ? {
                ...data,
                'job': {
                  ...Map<String, dynamic>.from(data['job'] ?? {}),
                  'results': [],
                },
              }
            : data;
        final changed = jsonEncode(previous) != jsonEncode(result);
        if (widget.path == 'zapret' && sameResults) {
          result['job']['results'] = data['job']?['results'] ?? [];
        }
        if (mounted && (changed || error.isNotEmpty)) {
          setState(() {
            data = result;
            error = '';
          });
        }
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      loading = false;
      timer?.cancel();
      if (mounted && widget.c.visible) {
        timer = Timer(
          Duration(
            seconds:
                data['job']?['busy'] == true ||
                    [
                      'checking',
                      'downloading',
                      'connecting',
                      'disconnecting',
                    ].contains(data['state'])
                ? 2
                : 10,
          ),
          refresh,
        );
      }
    }
  }

  Future<void> act(String action, Object? body) async {
    if (acting) return;
    setState(() => acting = true);
    try {
      if (widget.path == 'warp' && action == 'refresh') {
        await refresh();
        return;
      }
      await widget.c.api.request(
        '${widget.path}/$action',
        method: 'POST',
        body: body,
      );
      if (widget.path == 'updates' && action == 'install') {
        await widget.c.close();
        await windowChannel.invokeMethod('close');
        return;
      }
      await refresh();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => acting = false);
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    widget.c.foreground.removeListener(visibilityChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (error.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(error, style: TextStyle(color: appColors(context).error)),
        ),
      if (data.isEmpty)
        error.isEmpty
            ? const LinearProgressIndicator()
            : OutlinedButton(onPressed: refresh, child: const Text('Повторить'))
      else
        widget.builder(context, data, acting, act),
    ],
  );
}

class PreferencesPage extends StatelessWidget {
  const PreferencesPage({super.key, required this.c});
  final SvoiController c;
  @override
  Widget build(BuildContext context) => Platform.isLinux
      ? LinuxPreferences(c: c)
      : SettingsBody(
          children: [
            const AppearancePanel(),
            if (c.group.value['owner'] != false)
              Section('Dev Mode', children: [DevModeSwitch(c: c)]),
            if (Platform.isWindows)
              Section('Интеграции', children: [NightIslandPanel(c: c)]),
            ScenarioManager(c: c),
            ProbeSettingsPanel(c: c),
            Section(
              'Автоматизация',
              children: [
                StartupPanel(c: c),
                const Divider(height: 28),
                ListenableBuilder(
                  listenable: Listenable.merge([c.preferences, c.busy]),
                  builder: (context, _) => Column(
                    children: [
                      for (final entry in {
                        'autoRefresh': 'Обновлять при запуске',
                        'autoUpdate': 'Проверять обновления приложения',
                        'autoDownload': 'Скачивать обновления автоматически',
                        'autoPauseZapret':
                            'Переключать zapret и VPN автоматически',
                      }.entries)
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(entry.value),
                          subtitle: entry.key == 'autoRefresh'
                              ? const Text('Подписки загрузятся в фоне.')
                              : entry.key == 'autoPauseZapret'
                              ? const Text(
                                  'Приостанавливать zapret из SVOI перед TUN и возвращать после отключения VPN.',
                                )
                              : null,
                          value: c.preferences.value[entry.key] == true,
                          onChanged: c.busy.value
                              ? null
                              : (value) => c.settings({entry.key: value}),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                ListenableBuilder(
                  listenable: Listenable.merge([
                    c.refreshingSources,
                    c.refreshProgress,
                  ]),
                  builder: (context, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OutlinedButton.icon(
                        onPressed: c.refreshingSources.value.isEmpty
                            ? c.refreshSubscriptions
                            : null,
                        icon: const SvoiIcon(Icons.refresh),
                        label: Text(
                          c.refreshingSources.value.isEmpty
                              ? 'Обновить подписки сейчас'
                              : 'Подписки обновляются…',
                        ),
                      ),
                      if (c.refreshProgress.value.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            c.refreshProgress.value,
                            style: TextStyle(
                              color: appColors(context).muted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            Section(
              'Обновления SVOI',
              subtitle:
                  'Версия $clientDisplayVersion. Проверка и загрузка выполняются в приложении.',
              children: [
                RemotePanel(
                  c: c,
                  path: 'updates',
                  builder: (context, u, acting, act) {
                    final state = u['state'];
                    final working =
                        acting ||
                        [
                          'checking',
                          'downloading',
                          'installing',
                        ].contains(state);
                    final labels = {
                      'idle': 'Проверка ещё не выполнялась',
                      'checking': 'Проверяем релизы…',
                      'current': 'Установлена актуальная версия',
                      'available': 'Доступна ${u['version']}',
                      'downloading': 'Загружаем ${u['version']}',
                      'ready': u['verification'] == 'ed25519'
                          ? '${u['version']} · подпись SVOI проверена'
                          : '${u['version']} скачана · SHA-256 совпадает',
                      'installing': 'Запускаем установщик…',
                      'error': 'Не удалось обновить приложение',
                    };
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          labels[state] ?? state ?? '',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (state == 'downloading')
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: LinearProgressIndicator(
                              value: (u['size'] ?? 0) > 0
                                  ? (u['downloaded'] ?? 0) / u['size']
                                  : null,
                            ),
                          ),
                        if (u['error']?.toString().isNotEmpty == true)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              u['error'],
                              style: TextStyle(color: appColors(context).error),
                            ),
                          ),
                        const SizedBox(height: 16),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            OutlinedButton(
                              onPressed: working
                                  ? null
                                  : () => act('check', null),
                              child: const Text('Проверить обновления'),
                            ),
                            if (state == 'available')
                              FilledButton(
                                onPressed: working
                                    ? null
                                    : () => act('download', null),
                                child: const Text('Скачать'),
                              ),
                            if (state == 'ready' &&
                                u['verification'] != 'blocked')
                              FilledButton(
                                onPressed: working
                                    ? null
                                    : () async {
                                        if (await confirmAction(
                                          context,
                                          'Установить обновление?',
                                          'После проверки подписи обновления VPN и zapret будут остановлены. SVOI обновит файлы через установщик в фоне и перезапустится. Профили и настройки сохранятся.',
                                        )) {
                                          await act('install', null);
                                        }
                                      },
                                child: const Text('Установить и перезапустить'),
                              ),
                            if (u['releaseUrl'] is String &&
                                (u['releaseUrl'] as String).startsWith(
                                  'https://github.com/1atex/svoi/releases/tag/',
                                ))
                              OutlinedButton.icon(
                                onPressed: () => windowChannel.invokeMethod(
                                  'openExternal',
                                  u['releaseUrl'],
                                ),
                                icon: const SvoiIcon(
                                  LucideIcons.externalLink,
                                  size: 16,
                                ),
                                label: const Text('Открыть релиз · вручную'),
                              ),
                            if (state == 'available' || state == 'ready') ...[
                              TextButton(
                                onPressed: working
                                    ? null
                                    : () => act('snooze', {
                                        'version': u['version'],
                                        'hours': 24,
                                      }),
                                child: const Text('Напомнить завтра'),
                              ),
                              TextButton(
                                onPressed: working
                                    ? null
                                    : () => act('dismiss', {
                                        'version': u['version'],
                                      }),
                                child: const Text('Пропустить эту версию'),
                              ),
                            ],
                          ],
                        ),
                        if (u['notes']?.toString().isNotEmpty == true)
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            title: const SheetTitle(
                              'Что нового',
                              LucideIcons.scrollText,
                            ),
                            children: [SelectableText(u['notes'])],
                          ),
                        const SizedBox(height: 12),
                        Text(
                          'Для установки в фоне SVOI проверяет подписанный манифест выпуска (Ed25519) или цифровую подпись того же издателя (Authenticode), а также SHA-256 файла. При отсутствии подтверждённой подписи доступна страница релиза для ручной установки. Время обновления зависит от загрузки и компьютера.',
                          style: TextStyle(
                            color: appColors(context).muted,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
            DnsTools(c: c),
            Section(
              'SVOI',
              children: [
                Text(
                  'SVOI · Xray Core',
                  style: TextStyle(color: appColors(context).muted),
                ),
                const SizedBox(height: 12),
                ValueListenableBuilder(
                  valueListenable: c.connection,
                  builder: (context, status, _) =>
                      Text(status['version']?.toString() ?? ''),
                ),
                const SizedBox(height: 16),
                Text(
                  'Данные приложения находятся в %APPDATA%\\SVOI. Подписки и настройки сохраняются при обновлении.',
                  style: TextStyle(
                    color: appColors(context).muted,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ],
        );
}
