part of 'main.dart';

class SubscriptionExport extends StatefulWidget {
  const SubscriptionExport({
    super.key,
    required this.rows,
    required this.links,
    required this.results,
    required this.query,
  });
  final List<Map<String, dynamic>> rows;
  final Set<String> links;
  final Map<String, int?> results;
  final String query;
  @override
  State<SubscriptionExport> createState() => _SubscriptionExportState();
}

class _SubscriptionExportState extends State<SubscriptionExport> {
  bool uri = false, names = false, working = false, filtered = false;
  final protocols = <String>{};
  final excluded = <String>{};
  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final expressive = isExpressive(context);
    final all = widget.rows.map((r) => r['protocol'] as String).toSet();
    final candidates = widget.rows
        .where(
          (r) =>
              (!working || widget.results[r['id']] != null) &&
              (!filtered ||
                  [
                    r['name'],
                    r['address'],
                    r['protocol'],
                  ].join(' ').toLowerCase().contains(widget.query)) &&
              (protocols.isEmpty || protocols.contains(r['protocol'])),
        )
        .toList();
    final compatible = [
      for (final r in candidates)
        if (!uri || widget.links.contains(r['id'])) r['id'],
    ];
    final skipped = candidates.length - compatible.length;
    final selected = compatible.where((id) => !excluded.contains(id)).toList();
    return _SvoiDialog(
      showClose: true,
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: const SheetTitle('Экспорт узлов', LucideIcons.download),
      content: SizedBox(
        width: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (expressive)
              _LibraryChoices(
                items: const [
                  (LucideIcons.fileCode, 'Xray JSON'),
                  (Icons.link_rounded, 'Ссылки'),
                ],
                selected: uri ? 1 : 0,
                onChanged: (i) => setState(() => uri = i == 1),
              )
            else
              SegmentedButton<bool>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(
                  selectedForegroundColor: p.accent,
                  selectedBackgroundColor: p.selected,
                  foregroundColor: p.muted,
                  side: BorderSide(color: p.edge),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(9),
                  ),
                ),
                segments: const [
                  ButtonSegment(
                    icon: SvoiIcon(LucideIcons.fileCode, size: 17),
                    value: false,
                    label: Text('Xray JSON'),
                  ),
                  ButtonSegment(
                    icon: SvoiIcon(Icons.link_rounded, size: 17),
                    value: true,
                    label: Text('Ссылки'),
                  ),
                ],
                selected: {uri},
                onSelectionChanged: (v) => setState(() => uri = v.first),
              ),
            const SizedBox(height: 12),
            Text(
              uri
                  ? 'vless://, trojan://, ss:// и другие. По одному узлу на строку.'
                  : names
                  ? 'Список отдельных профилей с полем remarks.'
                  : 'Один JSON с массивом outbounds. Только параметры подключения.',
              style: TextStyle(
                color: p.muted,
                fontSize: expressive ? 12 : null,
              ),
            ),
            const SizedBox(height: 14),
            if (all.length > 1) ...[
              Text(protocols.isEmpty ? 'Все протоколы' : 'Выбранные протоколы'),
              Wrap(
                spacing: 6,
                children: [
                  for (final k in all)
                    FilterChip(
                      label: Text(ServerEntry.protocolName(k)),
                      selected: protocols.contains(k),
                      onSelected: (v) => setState(() {
                        if (v) {
                          protocols.add(k);
                        } else {
                          protocols.remove(k);
                        }
                      }),
                    ),
                ],
              ),
            ],
            if (!expressive) const Divider(height: 22),
            _LibraryPanel(
              child: Column(
                children: [
                  _LibraryToggle(
                    title: const Text('Добавить названия'),
                    value: names,
                    onChanged: (v) => setState(() => names = v),
                  ),
                  _LibraryToggle(
                    title: const Text('Только ответившие узлы'),
                    subtitle: widget.results.isEmpty
                        ? const Text('Сначала нажмите «Проверить все»')
                        : null,
                    value: working,
                    onChanged: widget.results.isEmpty
                        ? null
                        : (v) => setState(() => working = v),
                  ),
                  if (widget.query.isNotEmpty)
                    _LibraryToggle(
                      title: Tooltip(
                        message: widget.query,
                        child: Text(
                          'Только по запросу «${widget.query}»',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      value: filtered,
                      onChanged: (v) => setState(() => filtered = v),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _LibraryPanel(
              child: ExpansionTile(
                shape: expressive ? const Border() : null,
                collapsedShape: expressive ? const Border() : null,
                leading: expressive
                    ? SvoiIcon(
                        LucideIcons.layers,
                        size: 18,
                        color: p.secondaryAccent,
                      )
                    : null,
                title: Text(
                  'Выбрать узлы',
                  style: expressive
                      ? const TextStyle(fontWeight: FontWeight.w600)
                      : null,
                ),
                tilePadding: expressive
                    ? const EdgeInsets.symmetric(horizontal: 14)
                    : EdgeInsets.zero,
                subtitle: Text(
                  'Включено · ${selected.length} из ${compatible.length}',
                  style: TextStyle(color: p.muted, fontSize: 12),
                ),
                children: [
                  Wrap(
                    children: [
                      TextButton(
                        onPressed: () =>
                            setState(() => excluded.removeAll(compatible)),
                        child: const Text('Все'),
                      ),
                      TextButton(
                        onPressed: () => setState(
                          () => excluded.addAll(compatible.cast<String>()),
                        ),
                        child: const Text('Снять выбор'),
                      ),
                    ],
                  ),
                  if (candidates.isNotEmpty)
                    SizedBox(
                      height:
                          candidates.length <= 2 &&
                              MediaQuery.textScalerOf(context).scale(14) <= 16
                          ? candidates.length * 70.0
                          : 180,
                      child: ListView.builder(
                        itemCount: candidates.length,
                        itemBuilder: (_, i) {
                          final r = candidates[i];
                          final id = r['id'] as String;
                          final allowed = !uri || widget.links.contains(id);
                          return CheckboxListTile(
                            secondary: expressive && !allowed
                                ? Tooltip(
                                    message: 'Только в JSON',
                                    child: SvoiIcon(
                                      LucideIcons.fileCode,
                                      size: 18,
                                      color: p.muted,
                                    ),
                                  )
                                : null,

                            dense: true,
                            contentPadding: expressive
                                ? const EdgeInsets.symmetric(horizontal: 14)
                                : EdgeInsets.zero,
                            title: Tooltip(
                              message: r['name'] as String,
                              excludeFromSemantics: true,
                              child: Text(
                                r['name'] as String,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            subtitle: Text(
                              allowed
                                  ? '${ServerEntry.protocolName(r['protocol'])} · ${r['address']}:${r['port']}'
                                  : 'Только в JSON',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            value: allowed && !excluded.contains(id),
                            onChanged: !allowed
                                ? null
                                : (v) => setState(() {
                                    if (v == true) {
                                      excluded.remove(id);
                                    } else {
                                      excluded.add(id);
                                    }
                                  }),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (candidates.isEmpty)
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'По этим фильтрам нет узлов.',
                    style: TextStyle(color: p.muted, fontSize: 12),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      protocols.clear();
                      working = filtered = false;
                    }),
                    child: const Text('Сбросить фильтры'),
                  ),
                ],
              ),

            if (skipped > 0)
              Text(
                'Только в JSON · $skipped. Ссылка не сохранит все параметры этих узлов.',
                style: TextStyle(color: p.accent, fontSize: 12),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  SvoiIcon(LucideIcons.shield, size: 15, color: p.muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Файл содержит ключи доступа. Не передавайте его посторонним.',
                      style: TextStyle(color: p.muted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        AppButton(
          label: 'Сохранить · ${selected.length}',
          primary: true,
          onPressed: selected.isEmpty
              ? null
              : () => Navigator.pop(context, <String, dynamic>{
                  'format': uri ? 'uri' : 'json',
                  'names': names,
                  'nodes': selected,
                }),
        ),
      ],
    );
  }
}
