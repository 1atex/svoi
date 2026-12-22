part of 'main.dart';

class ZapretPage extends StatefulWidget {
  const ZapretPage({super.key, required this.c});
  final SvoiController c;
  @override
  State<ZapretPage> createState() => _ZapretPageState();
}

class _ZapretPageState extends State<ZapretPage> {
  String kind = 'standard';
  int tab = 0;
  bool? compare;
  bool problemsOnly = false;
  final excluded = <String>{};
  @override
  Widget build(BuildContext context) => FeatureBody(
    children: [
      RemotePanel(
        c: widget.c,
        path: 'zapret',
        builder: (context, z, acting, act) {
          final expressive = isExpressive(context);
          final p = appColors(context);
          final logs = (z['logs'] as List? ?? []).join('\n');
          final strategies = List<String>.from(z['strategies'] ?? []);
          final current =
              z['running'] == true && strategies.contains(z['strategy'])
              ? z['strategy']?.toString()
              : strategies.contains(z['savedStrategy'])
              ? z['savedStrategy']?.toString()
              : strategies.firstOrNull;
          final job = Map<String, dynamic>.from(z['job'] ?? {});
          final running = z['running'] == true,
              working =
                  acting || job['busy'] == true || z['pausedForVPN'] == true;
          final installed = strategies.isNotEmpty;
          final sweep = compare ?? (installed && z['elevated'] == true);
          final selected = strategies
              .where((s) => !excluded.contains(s))
              .toList();
          final checking = job['busy'] == true && job['sweep'] == true;
          final fill = PanelFill.of(context);
          final active = running && !checking;
          final badge = active ? fill.tone(p) : p.accent;

          final version = [
            'Flowseal',
            if (z['managed'] == true &&
                z['version']?.toString().isNotEmpty == true)
              z['version'],
            if (z['binary'] != null) z['binary'],
          ].join(' · ');
          final results = (job['results'] as List? ?? [])
              .map((r) => Map<String, dynamic>.from(r))
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 8,
                spacing: 10,
                children: [
                  Wrap(
                    spacing: isExpressive(context) ? 3 : 8,
                    runSpacing: 6,
                    children: [
                      for (final entry in [
                        (0, 'Управление', LucideIcons.slidersHorizontal),
                        (1, 'Проверки', LucideIcons.activity),
                        (2, 'Журнал', LucideIcons.scrollText),
                      ])
                        ChoiceChip(
                          shape: segmentShape(
                            context,
                            entry.$1,
                            3,
                            tab == entry.$1,
                          ),
                          showCheckmark: false,
                          chipAnimationStyle: expressive
                              ? ChipAnimationStyle(
                                  selectAnimation: AnimationStyle(
                                    duration: connectionMotion(context),
                                    reverseDuration: connectionMotion(context),
                                  ),
                                )
                              : null,
                          padding: expressive
                              ? const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 10,
                                )
                              : null,
                          selectedColor: expressive ? p.accent : null,
                          backgroundColor: expressive ? p.raised : null,
                          selected: tab == entry.$1,
                          avatar: SvoiIcon(
                            entry.$3,
                            size: 15,
                            color: tab == entry.$1
                                ? (expressive ? p.onAccent : p.accent)
                                : (expressive ? p.ink : p.muted),
                          ),
                          labelStyle: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: tab == entry.$1
                                ? (expressive ? p.onAccent : p.accent)
                                : (expressive ? p.ink : p.muted),
                          ),
                          side: BorderSide.none,
                          label: Text(entry.$2),
                          onSelected: (_) => setState(() => tab = entry.$1),
                        ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (dialog) => _SvoiDialog(
                        title: const SheetTitle(
                          'Telegram-прокси',
                          Icons.telegram,
                        ),
                        content: SizedBox(
                          width: 680,
                          child: SingleChildScrollView(
                            child: TelegramProxyPanel(
                              c: widget.c,
                              showHeading: false,
                            ),
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialog),
                            child: const Text('Закрыть'),
                          ),
                        ],
                      ),
                    ),
                    icon: const SvoiIcon(Icons.telegram, size: 18),
                    label: const Text('Telegram-прокси'),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (z['pausedForVPN'] == true)
                Padding(
                  padding: EdgeInsets.only(bottom: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SVOI вернёт прежнюю стратегию после отключения VPN.',
                        style: TextStyle(color: appColors(context).accent),
                      ),

                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed:
                                acting ||
                                    widget.c.connection.value['state'] ==
                                        'running'
                                ? null
                                : () => act('resume', null),
                            child: const Text('Вернуть zapret'),
                          ),
                          TextButton(
                            onPressed: acting ? null : () => act('stop', null),
                            child: const Text('Отменить возврат'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              if (job['busy'] == true ||
                  ((job['winner'] == null || tab == 1) &&
                      job['message']?.toString().isNotEmpty == true &&
                      job['state'] != 'idle')) ...[
                _jobStatus(job, acting, act),
                const SizedBox(height: 16),
              ],
              if (z['error']?.toString().isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Text(
                    z['error'],
                    style: TextStyle(
                      color: appColors(context).error,
                      fontSize: 12,
                    ),
                  ),
                ),
              if (tab == 0)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _columns(
                      _ToolSurface(
                        color: fill.surface(p, active: active),
                        shape: const BorderRadius.only(
                          topLeft: Radius.circular(34),
                          topRight: Radius.circular(34),
                          bottomLeft: Radius.circular(34),
                          bottomRight: Radius.circular(12),
                        ),

                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (expressive)
                              Row(
                                children: [
                                  ExpressiveEmblem(
                                    color: badge,
                                    size: 58,
                                    active: active,
                                    child: SvoiIcon(
                                      running && !checking
                                          ? LucideIcons.shieldCheck
                                          : LucideIcons.shield,
                                      size: 28,
                                      color: p.onAccent,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'zapret',
                                          style: TextStyle(
                                            color: badge,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                        Text(
                                          checking
                                              ? 'Сравнение стратегий'
                                              : running
                                              ? 'Активная стратегия'
                                              : installed
                                              ? 'Стратегия обхода'
                                              : 'Установка zapret',
                                          style: TextStyle(
                                            color: p.ink,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 23,
                                            letterSpacing: -.5,
                                            height: 1.2,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              )
                            else
                              Row(
                                children: [
                                  SvoiIcon(
                                    running && !checking
                                        ? LucideIcons.shieldCheck
                                        : LucideIcons.shield,
                                    size: 19,
                                    color: running && !checking
                                        ? appColors(context).success
                                        : appColors(context).muted,
                                  ),
                                  const SizedBox(width: 9),
                                  const Expanded(
                                    child: Text(
                                      'Стратегия обхода',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            const SizedBox(height: 16),
                            if (!installed && expressive)
                              Text(
                                'Скачайте сборку Flowseal, чтобы выбрать стратегию.',
                                style: TextStyle(color: p.ink, height: 1.5),
                              )
                            else if (running && current != null)
                              Container(
                                decoration: !expressive
                                    ? null
                                    : BoxDecoration(
                                        color: Color.lerp(
                                          p.canvas,
                                          p.surface,
                                          .65,
                                        ),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                padding: expressive
                                    ? const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 13,
                                      )
                                    : EdgeInsets.zero,
                                child: SelectableText(
                                  current,
                                  style: TextStyle(
                                    fontFamily: 'Consolas',
                                    fontSize: expressive ? 17 : 15,
                                    fontWeight: expressive
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: appColors(context).ink,
                                  ),
                                ),
                              )
                            else
                              DropdownButtonFormField<String>(
                                key: ValueKey('strategy-$current'),
                                initialValue: current,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  isDense: true,
                                ),
                                hint: const Text('Сначала установите zapret'),
                                items: strategies
                                    .map(
                                      (s) => DropdownMenuItem(
                                        value: s,
                                        child: Text(
                                          s,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: working || running
                                    ? null
                                    : (v) async {
                                        if (v == null) return;
                                        await act('select', {'strategy': v});
                                      },
                              ),
                            if (!expressive ||
                                (installed && (checking || running))) ...[
                              const SizedBox(height: 12),
                              Text(
                                checking
                                    ? 'Сравниваем стратегии. Дождитесь окончания проверки.'
                                    : running
                                    ? 'Чтобы сменить стратегию, сначала остановите zapret.'
                                    : 'Сравнить стратегии можно на вкладке «Проверки».',
                                style: TextStyle(
                                  color: expressive
                                      ? fill.caption(p, active: active)
                                      : p.muted,
                                  fontSize: 12,
                                  height: 1.5,
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            AppButton(
                              key: const ValueKey('zapret-power'),
                              label: checking
                                  ? 'Проверяем стратегии…'
                                  : !installed
                                  ? 'Скачать и установить'
                                  : running
                                  ? 'Остановить zapret'
                                  : 'Запустить zapret',
                              icon: !installed
                                  ? LucideIcons.download
                                  : running
                                  ? LucideIcons.square
                                  : LucideIcons.play,
                              primary: !running || expressive,
                              expand: true,
                              onPressed: working
                                  ? null
                                  : !installed
                                  ? () => act('job', {
                                      'kind': 'update',
                                      'sweep': false,
                                      'strategies': [],
                                    })
                                  : running
                                  ? () => act('stop', null)
                                  : current == null || z['elevated'] != true
                                  ? null
                                  : () => act('start', {'strategy': current}),
                            ),
                            if (z['elevated'] != true)
                              Padding(
                                padding: EdgeInsets.only(top: 12),
                                child: Text(
                                  'Нужны права администратора. В установщике можно включить постоянный запуск с повышением прав.',
                                  style: TextStyle(
                                    color: appColors(context).accent,
                                    fontSize: 12,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                            if (!expressive) ...[
                              const SizedBox(height: 16),
                              Text(
                                'Автозапуск при входе в Windows — в разделе «Автоматизация».',
                                style: TextStyle(
                                  color: appColors(context).muted,
                                  fontSize: 12,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      _ToolSurface(
                        shape: const BorderRadius.only(
                          topLeft: Radius.circular(34),
                          topRight: Radius.circular(34),
                          bottomRight: Radius.circular(34),
                          bottomLeft: Radius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                if (expressive)
                                  const Expanded(
                                    child: _ToolHeading(
                                      'Установка и обновления',
                                      LucideIcons.download,
                                    ),
                                  )
                                else
                                  const Expanded(
                                    child: Text(
                                      'Установка и обновления',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                if (installed)
                                  TextButton.icon(
                                    onPressed: working
                                        ? null
                                        : () => act('job', {
                                            'kind': 'update',
                                            'sweep': false,
                                            'strategies': [],
                                          }),
                                    icon: const SvoiIcon(
                                      LucideIcons.refreshCw,
                                      size: 15,
                                    ),
                                    label: const Text('Обновить'),
                                  ),
                              ],
                            ),
                            SizedBox(height: expressive ? 16 : 8),
                            Text(
                              installed
                                  ? version
                                  : 'Официальная сборка Flowseal с GitHub.',
                              style: TextStyle(
                                color: appColors(context).muted,
                                fontSize: expressive ? 14 : 12,
                              ),
                            ),
                            if (expressive) const Divider(height: 30),
                            if (z['pendingVersion']?.toString().isNotEmpty ==
                                true)
                              Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                  'Версия ${z['pendingVersion']} готова и применится после остановки.',
                                  style: TextStyle(
                                    color: appColors(context).accent,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ListenableBuilder(
                              listenable: Listenable.merge([
                                widget.c.preferences,
                                widget.c.busy,
                              ]),
                              builder: (context, _) => SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                secondary: expressive
                                    ? SvoiIcon(
                                        LucideIcons.refreshCw,
                                        size: 18,
                                        color: p.muted,
                                      )
                                    : null,
                                title: const Text(
                                  'Обновлять при запуске',
                                  style: TextStyle(fontSize: 13),
                                ),
                                value:
                                    widget
                                        .c
                                        .preferences
                                        .value['zapretAutoUpdate'] ==
                                    true,
                                onChanged: working || widget.c.busy.value
                                    ? null
                                    : (v) => widget.c.settings({
                                        'zapretAutoUpdate': v,
                                      }),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                style: expressive
                                    ? TextButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                      )
                                    : null,
                                icon: const SvoiIcon(
                                  LucideIcons.folder,
                                  size: 18,
                                ),
                                label: Text(
                                  z['managed'] == true
                                      ? 'Использовать свою папку'
                                      : 'Изменить папку zapret',
                                ),
                                onPressed: working || running
                                    ? null
                                    : () async {
                                        final result = await editFields(
                                          context,
                                          'Папка zapret',
                                          {
                                            'zapretFolder':
                                                'Полный путь к своей папке',
                                          },
                                          widget.c.preferences.value,
                                          hint: 'Оставьте пустым, чтобы использовать версию, скачанную SVOI.',
                                        );
                                        if (result != null) {
                                          await widget.c.settings(result);
                                        }
                                      },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (expressive && installed) ...[
                      const SizedBox(height: 8),
                      _ToolSurface(
                        shape: const BorderRadius.vertical(
                          top: Radius.circular(14),
                          bottom: Radius.circular(32),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 20,
                        ),
                        child: LayoutBuilder(
                          builder: (context, bounds) {
                            final summary = Row(
                              children: [
                                Container(
                                  constraints: const BoxConstraints(
                                    minWidth: 56,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.selected,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Text(
                                    '${strategies.length}',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: p.accent,
                                      fontSize: 26,
                                      fontWeight: FontWeight.w700,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Доступные стратегии',
                                        style: TextStyle(
                                          color: p.ink,
                                          fontSize: 17,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        checking
                                            ? 'Сравнение продолжается. Можно посмотреть первые результаты.'
                                            : 'Сравните доступность сайтов и время ответа для разных стратегий.',
                                        style: TextStyle(
                                          color: p.muted,
                                          fontSize: 13,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                            final action = FilledButton.icon(
                              onPressed: () => setState(() => tab = 1),
                              style: _toolAction(context, secondary: fill),
                              icon: const SvoiIcon(
                                LucideIcons.activity,
                                size: 18,
                              ),
                              label: Text(
                                checking ? 'Ход проверки' : 'К проверкам',
                              ),
                            );
                            if (bounds.maxWidth < 590 ||
                                MediaQuery.textScalerOf(context).scale(14) >
                                    18) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  summary,
                                  const SizedBox(height: 16),
                                  action,
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(child: summary),
                                const SizedBox(width: 18),
                                action,
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              if (tab == 1)
                _columns(
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (expressive)
                          const _ToolHeading(
                            'Что проверить',
                            LucideIcons.activity,
                          )
                        else
                          const Text(
                            'Что проверить',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        const SizedBox(height: 12),
                        RadioGroup<String>(
                          groupValue: kind,
                          onChanged: (v) {
                            if (!working && v != null) setState(() => kind = v);
                          },
                          child: Column(
                            children: [
                              RadioListTile<String>(
                                value: 'standard',
                                enabled: !working,
                                contentPadding: EdgeInsets.zero,
                                title: const Text(
                                  'Доступность сайтов',
                                  style: TextStyle(fontSize: 13),
                                ),
                                subtitle: Text(
                                  'Ответы сервисов и время запроса',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: appColors(context).muted,
                                  ),
                                ),
                              ),
                              RadioListTile<String>(
                                value: 'dpi',
                                enabled: !working,
                                contentPadding: EdgeInsets.zero,
                                title: const Text(
                                  'DPI-checkers · HTTP и TLS',
                                  style: TextStyle(fontSize: 13),
                                ),
                                subtitle: Text(
                                  'Признаки фильтрации соединений',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: appColors(context).muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Divider(),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Подобрать лучшую стратегию',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            sweep
                                ? 'Отключите VPN. При смене стратегий возможны короткие перерывы в соединении.'
                                : 'Проверить только текущую сеть без смены стратегии.',
                            style: TextStyle(
                              color: appColors(context).muted,
                              fontSize: 12,
                            ),
                          ),
                          value: sweep,
                          onChanged: working
                              ? null
                              : (v) => setState(() => compare = v),
                        ),
                        if (sweep && (!installed || z['elevated'] != true))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              !installed
                                  ? 'Сначала установите zapret во вкладке «Управление».'
                                  : 'Для подбора запустите SVOI от имени администратора.',
                              style: TextStyle(
                                fontSize: 12,
                                color: appColors(context).muted,
                              ),
                            ),
                          ),
                        if (sweep && selected.length > 64)
                          Text(
                            'Оставьте до 64 стратегий для одного запуска.',
                            style: TextStyle(
                              color: appColors(context).accent,
                              fontSize: 12,
                            ),
                          ),
                        if (sweep && installed) ...[
                          ExpansionTile(
                            tilePadding: EdgeInsets.zero,
                            title: Text(
                              'Стратегии · ${selected.length} из ${strategies.length}',
                              style: const TextStyle(fontSize: 13),
                            ),
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  onPressed: working
                                      ? null
                                      : () => setState(() {
                                          if (selected.length ==
                                              strategies.length) {
                                            excluded.addAll(strategies);
                                          } else {
                                            excluded.clear();
                                          }
                                        }),
                                  child: Text(
                                    selected.length == strategies.length
                                        ? 'Снять выбор'
                                        : 'Выбрать все',
                                  ),
                                ),
                              ),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    for (final s in strategies)
                                      FilterChip(
                                        label: Text(
                                          s,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        selected: !excluded.contains(s),
                                        onSelected: working
                                            ? null
                                            : (v) => setState(() {
                                                if (v) {
                                                  excluded.remove(s);
                                                } else {
                                                  excluded.add(s);
                                                }
                                              }),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                        ],
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            AppButton(
                              label: sweep
                                  ? 'Подобрать стратегию'
                                  : 'Начать проверку',
                              icon: sweep
                                  ? LucideIcons.play
                                  : LucideIcons.activity,
                              primary: true,
                              onPressed:
                                  working ||
                                      (sweep &&
                                          (z['elevated'] != true ||
                                              selected.isEmpty ||
                                              selected.length > 64))
                                  ? null
                                  : () => act('job', {
                                      'kind': kind,
                                      'sweep': sweep,
                                      'strategies': sweep ? selected : [],
                                    }),
                            ),
                            AppButton(
                              label: 'Диагностика Windows',
                              icon: LucideIcons.monitor,
                              onPressed: working
                                  ? null
                                  : () => act('job', {
                                      'kind': 'diagnostics',
                                      'sweep': false,
                                      'strategies': [],
                                    }),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          checking
                              ? 'Проверяем стратегии по очереди. При отмене вернём прежний выбор.'
                              : sweep
                              ? running
                                    ? 'После проверки включим лучший вариант.'
                                    : 'Сохраним лучший вариант для следующего запуска zapret.'
                              : 'Активный VPN влияет на результат. Таймаут сам по себе не доказывает DPI-блокировку.',
                          style: TextStyle(
                            fontSize: 11,
                            color: appColors(context).muted,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _results(results, job, sweep),
                ),
              if (tab == 2)
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          if (expressive)
                            const Expanded(
                              child: _ToolHeading(
                                'Журнал zapret',
                                LucideIcons.scrollText,
                              ),
                            )
                          else
                            const Expanded(
                              child: Text(
                                'Журнал zapret',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          TextButton.icon(
                            onPressed: logs.isEmpty
                                ? null
                                : () async {
                                    await Clipboard.setData(
                                      ClipboardData(text: logs),
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text('Журнал скопирован'),
                                        ),
                                      );
                                    }
                                  },
                            icon: const SvoiIcon(LucideIcons.copy, size: 15),
                            label: const Text('Копировать'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (expressive && logs.isEmpty)
                        const _ToolNote(
                          'Сообщений пока нет.',
                          icon: LucideIcons.scrollText,
                          center: true,
                        )
                      else
                        Container(
                          height: 360,
                          padding: expressive
                              ? const EdgeInsets.all(14)
                              : EdgeInsets.zero,
                          decoration: expressive
                              ? BoxDecoration(
                                  color: appColors(context).canvas,
                                  borderRadius: BorderRadius.circular(16),
                                )
                              : null,
                          child: SingleChildScrollView(
                            primary: false,
                            child: SelectableText(
                              logs.isEmpty ? 'Сообщений пока нет.' : logs,
                              style: TextStyle(
                                fontFamily: 'Consolas',
                                fontSize: 12.5,
                                color: appColors(context).ink,
                                height: 1.55,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    ],
  );

  Widget _columns(Widget left, Widget right) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 734 ||
          MediaQuery.textScalerOf(context).scale(14) > 18) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [left, const SizedBox(height: 16), right],
        );
      }
      final even = tab == 0 && isExpressive(context);
      final row = Row(
        crossAxisAlignment: even
            ? CrossAxisAlignment.stretch
            : CrossAxisAlignment.start,
        children: [
          Expanded(child: left),
          SizedBox(width: isExpressive(context) ? 8 : 18),
          Expanded(child: right),
        ],
      );
      return even ? IntrinsicHeight(child: row) : row;
    },
  );

  Widget _jobStatus(Map<String, dynamic> job, bool acting, RemoteAction act) =>
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                if (job['winner'] != null) ...[
                  SvoiIcon(
                    LucideIcons.circleCheck,
                    size: 18,
                    color: appColors(context).success,
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Text(
                    job['message']?.toString() ?? 'Подготовка…',
                    style: const TextStyle(fontSize: 12, height: 1.5),
                  ),
                ),
                if (job['busy'] == true)
                  TextButton(
                    onPressed: acting ? null : () => act('cancel', null),
                    child: const Text('Остановить проверку'),
                  ),
              ],
            ),
            if (job['busy'] == true) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(
                value: (job['total'] ?? 0) > 0
                    ? ((job['completed'] ?? 0) / job['total']).clamp(0.0, 1.0)
                    : (job['size'] ?? 0) > 0
                    ? ((job['downloaded'] ?? 0) / job['size']).clamp(0.0, 1.0)
                    : null,
                minHeight: 3,
                borderRadius: BorderRadius.circular(2),
              ),
            ],
          ],
        ),
      );

  Widget _results(
    List<Map<String, dynamic>> results,
    Map<String, dynamic> job,
    bool sweep,
  ) {
    final visible = results
        .where((r) => !problemsOnly || r['state'] != 'ok')
        .toList();
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (isExpressive(context))
                const Expanded(
                  child: _ToolHeading('Результаты', LucideIcons.layers),
                )
              else
                const Expanded(
                  child: Text(
                    'Результаты',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              if (results.isNotEmpty)
                IconButton(
                  tooltip: 'Сохранить полный отчёт',
                  icon: const SvoiIcon(LucideIcons.download, size: 18),
                  onPressed: () => widget.c.action(() async {
                    final report = await widget.c.api.request('zapret');
                    await saveText(
                      'svoi-zapret-report.json',
                      const JsonEncoder.withIndent('  ').convert(report),
                    );
                  }),
                ),
            ],
          ),
          if (results.isEmpty && isExpressive(context))
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: _ToolNote(
                job['busy'] == true
                    ? 'Ждём первые ответы…'
                    : sweep
                    ? 'Сначала сравним число доступных сайтов, затем количество успешных запросов и время ответа.'
                    : 'Здесь появятся ответы сайтов и время запроса.',
                icon: LucideIcons.activity,
                center: true,
              ),
            )
          else if (results.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 22),
              child: Text(
                job['busy'] == true
                    ? 'Ждём первые ответы…'
                    : sweep
                    ? 'Сначала сравним число доступных сайтов, затем количество успешных запросов и время ответа.'
                    : 'Здесь появятся ответы сайтов и время запроса.',
                style: TextStyle(fontSize: 12, color: appColors(context).muted),
              ),
            ),
          if (results.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '${job['successful'] ?? results.where((r) => r['state'] == 'ok').length} успешных из ${job['resultCount'] ?? results.length} · последние ${results.length} в списке',
              style: TextStyle(fontSize: 11, color: appColors(context).muted),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: FilterChip(
                label: const Text('Только проблемы'),
                selected: problemsOnly,
                onSelected: (v) => setState(() => problemsOnly = v),
              ),
            ),
            const SizedBox(height: 8),
            if (visible.isEmpty)
              Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'В показанных результатах проблем нет.',
                  style: TextStyle(
                    fontSize: 12,
                    color: appColors(context).success,
                  ),
                ),
              )
            else
              SizedBox(
                height: (visible.length * 68.0).clamp(68.0, 340.0),
                child: ListView.builder(
                  itemCount: visible.length,
                  primary: false,
                  itemExtent: MediaQuery.textScalerOf(context).scale(14) > 16
                      ? null
                      : 68,
                  itemBuilder: (context, index) {
                    final r = visible[index], ok = r['state'] == 'ok';
                    final title = '${r['target'] ?? ''}'.trim().isNotEmpty
                        ? '${r['target']}'
                        : '${r['check'] ?? 'Проверка'}';
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: SvoiIcon(
                        ok ? LucideIcons.circleCheck : LucideIcons.circleAlert,
                        color: ok
                            ? appColors(context).success
                            : appColors(context).accent,
                        size: 19,
                      ),
                      title: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12),
                      ),
                      subtitle: Text(
                        '${r['strategy'] ?? ''} ${r['check'] ?? ''} · ${r['detail'] ?? ''}'
                            .trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: appColors(context).muted,
                        ),
                      ),
                      trailing: Text(
                        ok
                            ? r['millis'] != null
                                  ? '${r['millis']} мс'
                                  : 'OK'
                            : 'Подробнее',
                        style: TextStyle(
                          fontSize: 11,
                          color: ok
                              ? appColors(context).success
                              : appColors(context).accent,
                        ),
                      ),
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (dialog) => _SvoiDialog(
                          title: SheetTitle(title, LucideIcons.activity),
                          content: SizedBox(
                            width: 480,
                            child: _WindowTextPanel(
                              [
                                for (final key in [
                                  'strategy',
                                  'check',
                                  'state',
                                ])
                                  if (r[key] != null) r[key],
                                if (r['detail'] != null) '\n${r['detail']}',
                              ].join('\n'),
                              monospace: false,
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialog),
                              child: const Text('Закрыть'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ],
      ),
    );
  }
}
