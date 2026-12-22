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
    return AlertDialog(
      scrollable: true,
      title: const SheetTitle('Экспорт узлов', LucideIcons.download),
      content: SizedBox(
        width: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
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
              style: TextStyle(color: p.muted),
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
            const Divider(height: 22),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Добавить названия'),
              value: names,
              onChanged: (v) => setState(() => names = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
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
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Только по запросу «${widget.query}»'),
                value: filtered,
                onChanged: (v) => setState(() => filtered = v),
              ),
            ExpansionTile(
              title: const Text('Выбрать узлы'),
              tilePadding: EdgeInsets.zero,
              subtitle: Text(
                'Включено · ${selected.length} из ${compatible.length}',
                style: TextStyle(color: p.muted, fontSize: 12),
              ),
              children: [
                Row(
                  children: [
                    TextButton(
                      onPressed: () => setState(() => excluded.clear()),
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
                SizedBox(
                  height: 180,
                  child: ListView.builder(
                    itemCount: candidates.length,
                    itemBuilder: (_, i) {
                      final r = candidates[i];
                      final id = r['id'] as String;
                      final allowed = !uri || widget.links.contains(id);
                      return CheckboxListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          r['name'] as String,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
            const Divider(),
            if (skipped > 0)
              Text(
                'Только в JSON · $skipped. Ссылка не сохранит все параметры этих узлов.',
                style: TextStyle(color: p.accent),
              ),
            Text(
              'В файле будут ключи доступа. Храните его в безопасном месте.',
              style: TextStyle(color: p.muted, fontSize: 12),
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
