part of 'main.dart';

String scenarioDetail(Map<String, dynamic> s) => s['kind'] == 'zapret'
    ? 'zapret · ${s['strategy']}'
    : '${s['serverName'] ?? 'Сервер'} · ${modeLabel(s['mode'], s['routing'] as Map<String, dynamic>?)} · ${(s['directDomains'] as List? ?? []).length} сайтов напрямую';

Future<void> saveScenarioDialog(BuildContext context, SvoiController c) async {
  var name = '', kind = 'vpn', error = '';
  var saving = false;
  await showDialog<void>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (context, setLocal) => _SvoiDialog(
        showClose: true,
        title: const SheetTitle('Сохранить сценарий', LucideIcons.layers),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  key: const ValueKey('scenario-name'),
                  onChanged: (v) {
                    name = v;
                    if (error.isNotEmpty) setLocal(() => error = '');
                  },
                  maxLength: 40,
                  autofocus: true,
                  enabled: !saving,
                  decoration: const InputDecoration(
                    labelText: 'Название',
                    hintText: 'Работа, игры, повседневный',
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: kind,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Режим',
                    prefixIcon: isExpressive(context)
                        ? SvoiIcon(
                            kind == 'vpn'
                                ? LucideIcons.globe
                                : LucideIcons.shield,
                            size: 17,
                          )
                        : null,
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'vpn',
                      child: Text(
                        'Сервер и правила VPN',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'zapret',
                      child: Text(
                        'Стратегия zapret',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  onChanged: saving ? null : (v) => setLocal(() => kind = v!),
                ),
                const SizedBox(height: 14),
                Text(
                  'При запуске сценария VPN или zapret могут ненадолго отключиться.',
                  style: TextStyle(
                    color: appColors(context).muted,
                    height: 1.5,
                  ),
                ),
                if (error.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      error,
                      style: TextStyle(color: appColors(context).error),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: saving ? null : () => Navigator.pop(dialog),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: saving
                ? null
                : () async {
                    if (name.trim().isEmpty) {
                      setLocal(() => error = 'Введите название сценария.');
                      return;
                    }
                    setLocal(() => saving = true);
                    await c.saveScenario(name, kind);
                    if (!context.mounted) return;
                    if (c.message.value.isEmpty) {
                      Navigator.pop(dialog);
                    } else {
                      setLocal(() {
                        error = c.message.value;
                        saving = false;
                      });
                      c.message.value = '';
                    }
                  },
            child: Text(saving ? 'Сохраняем…' : 'Сохранить'),
          ),
        ],
      ),
    ),
  );
}

class ScenarioLauncher extends StatelessWidget {
  const ScenarioLauncher({super.key, required this.c});
  final SvoiController c;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      c.scenarios,
      c.group,
      c.busy,
      c.scenarioApplying,
      c.lastScenario,
      c.servers,
    ]),
    builder: (context, _) => PopupMenuButton<String>(
      tooltip:
          'Сценарии${c.currentScenarios.where((s) => s['id'] == c.lastScenario.value).firstOrNull == null ? '' : ' · последний запуск: ${c.currentScenarios.firstWhere((s) => s['id'] == c.lastScenario.value)['name']}'}',
      enabled: !c.busy.value,
      onSelected: (id) async {
        if (id == 'save') {
          await saveScenarioDialog(context, c);
        } else if (id == 'manage') {
          if (context.mounted) {
            await showDesktopSheet(context, 'Сценарии', ScenarioManager(c: c));
          }
        } else {
          await c.applyScenario(id);
        }
      },
      itemBuilder: (context) => [
        for (final scene in c.currentScenarios)
          PopupMenuItem(
            value: scene['id'].toString(),
            enabled: c.scenarioAvailableForCore(scene),
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: isExpressive(context)
                  ? SvoiIcon(
                      scene['kind'] == 'vpn'
                          ? LucideIcons.globe
                          : LucideIcons.shield,
                      size: 17,
                    )
                  : null,
              title: Text(
                scene['name'].toString(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                scenarioDetail(scene),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        if (c.currentScenarios.isNotEmpty) const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'save',
          child: Text('Сохранить текущие настройки'),
        ),
        const PopupMenuItem(
          value: 'manage',
          child: Text('Управлять сценариями'),
        ),
      ],
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isExpressive(context)
              ? Colors.transparent
              : appColors(context).raised,
          borderRadius: BorderRadius.circular(isExpressive(context) ? 24 : 16),
          border: isExpressive(context)
              ? null
              : Border.all(color: appColors(context).edge),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SvoiIcon(
                LucideIcons.layers,
                size: 15,
                color: isExpressive(context)
                    ? appColors(context).muted
                    : appColors(context).accent,
              ),
              SizedBox(width: 7),
              Text(
                'Сценарии',
                style: TextStyle(
                  fontSize: 13,
                  color: isExpressive(context)
                      ? appColors(context).muted
                      : null,
                ),
              ),
              SizedBox(width: 6),
              SvoiIcon(LucideIcons.chevronDown, size: 14),
            ],
          ),
        ),
      ),
    ),
  );
}

class ScenarioManager extends StatelessWidget {
  const ScenarioManager({super.key, required this.c});
  final SvoiController c;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      c.scenarios,
      c.group,
      c.busy,
      c.lastScenario,
      c.servers,
    ]),
    builder: (context, _) => FeatureBody(
      children: [
        Section(
          'Сценарии текущего профиля',
          showHeading: !isExpressive(context),
          subtitle: 'Сохраните сервер и правила VPN или стратегию zapret в текущем профиле. Запускайте сценарии здесь или из трея.',
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: c.busy.value || c.currentScenarios.length >= 8
                      ? null
                      : () => saveScenarioDialog(context, c),
                  icon: const SvoiIcon(LucideIcons.plus, size: 16),
                  label: const Text('Сохранить текущие настройки'),
                ),
                if (c.currentScenarios.isNotEmpty)
                  Text(
                    '${c.currentScenarios.length} / 8',
                    style: TextStyle(
                      color: appColors(context).muted,
                      fontSize: 13,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (c.currentScenarios.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Сценариев пока нет.',
                  style: TextStyle(color: appColors(context).muted),
                ),
              ),
            for (final scene in c.currentScenarios)
              _ScenarioRow(c: c, scene: scene),
          ],
        ),
      ],
    ),
  );
}

class _ScenarioRow extends StatelessWidget {
  const _ScenarioRow({required this.c, required this.scene});
  final SvoiController c;
  final Map<String, dynamic> scene;

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final expressive = isExpressive(context);
    final recent = scene['id'] == c.lastScenario.value;
    final available = c.scenarioAvailableForCore(scene);
    final name = scene['name'].toString();
    final actions = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton.icon(
          onPressed: c.busy.value || !available
              ? null
              : () => c.applyScenario(scene['id']),
          icon: const SvoiIcon(LucideIcons.play, size: 16),
          label: const Text('Запустить'),
        ),
        IconButton(
          tooltip: 'Удалить сценарий',
          onPressed: c.busy.value
              ? null
              : () async {
                  if (await confirmAction(
                        context,
                        'Удалить сценарий «$name»?',
                        'Сервер и правила профиля сохранятся.',
                      ) &&
                      context.mounted) {
                    await c.deleteScenario(scene['id']);
                  }
                },
          icon: const SvoiIcon(LucideIcons.x, size: 18),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Material(
        color: expressive
            ? recent
                  ? p.selected
                  : p.canvas
            : Colors.transparent,
        borderRadius: BorderRadius.circular(expressive ? 16 : 0),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: expressive ? 14 : 0,
            vertical: 10,
          ),
          child: LayoutBuilder(
            builder: (context, bounds) {
              final narrow =
                  bounds.maxWidth < MediaQuery.textScalerOf(context).scale(440);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (expressive) ...[
                        SvoiIcon(
                          scene['kind'] == 'vpn'
                              ? LucideIcons.globe
                              : LucideIcons.shield,
                          size: 19,
                          color: recent ? p.accent : p.muted,
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              scenarioDetail(scene),
                              style: TextStyle(
                                fontSize: 12.5,
                                color: p.muted,
                                height: 1.35,
                              ),
                            ),
                            if (!available || recent)
                              Text(
                                !available
                                    ? 'Недоступен для выбранного ядра'
                                    : 'Последний запуск',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: p.accent,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (!narrow) actions,
                    ],
                  ),
                  if (narrow)
                    Align(alignment: Alignment.centerRight, child: actions),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
