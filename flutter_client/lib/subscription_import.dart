part of 'main.dart';

enum ImportSource { text, code, file, clipboard }

class SubscriptionImportDialog extends StatefulWidget {
  const SubscriptionImportDialog({super.key, this.source = ImportSource.text});
  final ImportSource source;
  @override
  State<SubscriptionImportDialog> createState() =>
      _SubscriptionImportDialogState();
}

class _SubscriptionImportDialogState extends State<SubscriptionImportDialog> {
  final input = TextEditingController();
  String error = '', filename = '';
  int mode = 0;
  bool reading = false;
  bool clean = false, names = true, metadata = true;
  final protocols = <String>{};
  bool get local =>
      !input.text.trim().startsWith('https://') &&
      !input.text.trim().startsWith('SVOI1.');

  @override
  void initState() {
    super.initState();
    mode = switch (widget.source) {
      ImportSource.file => 2,
      ImportSource.code => 1,
      _ => 0,
    };
    if (widget.source == ImportSource.clipboard ||
        widget.source == ImportSource.file) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (widget.source == ImportSource.file) {
          openFile();
        } else {
          paste();
        }
      });
    }
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void accept(String value, {String file = ''}) {
    if (value.trim().isEmpty || value.length > 12 * 1024 * 1024) {
      setState(
        () => error = value.trim().isEmpty
            ? 'Здесь пока пусто. Скопируйте ссылку или конфигурацию.'
            : 'Размер больше 12 МБ. Выберите меньшую конфигурацию.',
      );
      return;
    }
    setState(() {
      input.value = TextEditingValue(
        text: value,
        selection: TextSelection.collapsed(offset: value.length),
      );
      filename = file;
      error = '';
      if (file.isEmpty) mode = value.trim().startsWith('SVOI1.') ? 1 : 0;
    });
  }

  Future<void> paste() async {
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (mounted) accept(data?.text ?? '');
    } catch (_) {
      if (mounted) {
        setState(
          () => error =
              'Не удалось прочитать буфер обмена. Вставьте текст вручную.',
        );
      }
    }
  }

  Future<void> openFile() async {
    setState(() {
      reading = true;
      error = '';
    });
    try {
      final path = await windowChannel.invokeMethod<String>('openFile');
      if (path == null || !mounted) return;
      final file = File(path);
      if (await file.length() > 12 * 1024 * 1024) {
        if (mounted) {
          setState(() => error = 'Файл больше 12 МБ. Выберите меньший файл.');
        }
        return;
      }
      final value = await file.readAsString();
      if (mounted) accept(value, file: path.split(RegExp(r'[/\\]')).last);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Не удалось прочитать файл. Выберите текстовый JSON, YAML или TXT.',
        );
      }
    } finally {
      if (mounted) setState(() => reading = false);
    }
  }

  void submit() {
    final value = input.text.trim();
    if (value.isEmpty) return;
    if (value.length > 12 * 1024 * 1024) {
      setState(
        () => error = 'Размер больше 12 МБ. Выберите меньшую конфигурацию.',
      );
      return;
    }
    Navigator.pop(context, {
      'content': value,
      'responseFormat': 'auto',
      if (mode != 1 &&
          !value.startsWith('SVOI1.') &&
          (clean || !names || !metadata))
        'options': jsonEncode({
          'clean': clean,
          'omitNames': !names,
          'omitMetadata': !metadata,
          if (clean && protocols.isNotEmpty) 'protocols': protocols.toList(),
        }),
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = appColors(context);
    final expressive = isExpressive(context);
    const modes = [
      (Icons.link_rounded, 'Ссылка / текст'),
      (LucideIcons.users, 'Код SVOI'),
      (Icons.article_outlined, 'Из файла'),
    ];
    void selectMode(int index) {
      setState(() {
        mode = index;
        error = '';
      });
    }

    final hasInput = input.text.trim().isNotEmpty;
    final isCode = input.text.trim().startsWith('SVOI1.');
    return _SvoiDialog(
      showClose: true,
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      title: const SheetTitle('Добавить подписку', LucideIcons.plus),
      content: SizedBox(
        width: 500,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (expressive)
              _LibraryChoices(
                items: modes,
                selected: mode,
                onChanged: reading ? null : selectMode,
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (i, item) in modes.indexed)
                    ChoiceChip(
                      avatar: SvoiIcon(
                        item.$1,
                        size: 16,
                        color: mode == i ? p.accent : p.muted,
                      ),
                      label: Text(item.$2),
                      selected: mode == i,
                      showCheckmark: false,
                      side: BorderSide.none,
                      backgroundColor: p.raised,
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: mode == i ? p.accent : p.muted,
                      ),
                      onSelected: reading ? null : (_) => selectMode(i),
                    ),
                ],
              ),
            SizedBox(height: expressive ? 12 : 20),
            AnimatedSize(
              duration: connectionMotion(context),
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: connectionMotion(context),
                child: mode == 2
                    ? Container(
                        key: const ValueKey('import-file-panel'),
                        width: double.infinity,
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: p.canvas,
                          border: Border.all(color: p.edge),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          children: [
                            SvoiIcon(
                              filename.isEmpty
                                  ? Icons.article_outlined
                                  : LucideIcons.circleCheck,
                              size: 32,
                              color: p.accent,
                            ),
                            const SizedBox(height: 12),
                            Tooltip(
                              message: filename,
                              excludeFromSemantics: true,
                              child: Text(
                                filename.isEmpty
                                    ? 'JSON, YAML или TXT'
                                    : filename,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(height: 16),
                            AppButton(
                              label: reading
                                  ? 'Читаем файл…'
                                  : filename.isEmpty
                                  ? 'Выбрать файл'
                                  : 'Другой файл',
                              onPressed: reading ? null : openFile,
                            ),
                          ],
                        ),
                      )
                    : Column(
                        key: ValueKey('import-text-$mode'),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                mode == 1
                                    ? 'Код профиля'
                                    : 'Ссылка или конфигурация',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              TextButton.icon(
                                style: expressive
                                    ? TextButton.styleFrom(
                                        foregroundColor: p.secondaryAccent,
                                        minimumSize: const Size(0, 32),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap,
                                      )
                                    : null,
                                onPressed: paste,
                                icon: const SvoiIcon(
                                  LucideIcons.clipboardPaste,
                                  size: 17,
                                ),
                                label: const Text('Вставить из буфера'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            key: ValueKey('import-input-$mode'),
                            controller: input,
                            onChanged: (_) => setState(() {
                              error = '';
                              filename = '';
                            }),
                            autofocus: true,
                            style: const TextStyle(
                              fontFamily: 'Consolas',
                              fontSize: 14,
                              height: 1.55,
                            ),
                            minLines: 3,
                            maxLines: 6,
                            enableSuggestions: false,
                            autocorrect: false,
                            decoration: InputDecoration(
                              hintText: mode == 1
                                  ? 'SVOI1.…'
                                  : 'https://…  или  vless://…',
                              suffixIcon: !hasInput
                                  ? null
                                  : IconButton(
                                      tooltip: 'Очистить поле',
                                      onPressed: () => setState(() {
                                        input.clear();
                                        filename = '';
                                        error = '';
                                      }),
                                      icon: const SvoiIcon(
                                        LucideIcons.x,
                                        size: 16,
                                      ),
                                    ),
                              filled: true,
                              fillColor: p.canvas,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            mode == 1 ? 'Сначала покажем состав профиля.' : 'Поддерживаются JSON, YAML и ссылки по одной на строку.',
                            style: TextStyle(color: p.muted, fontSize: 12),
                          ),
                        ],
                      ),
              ),
            ),
            if (mode != 1 && !isCode && hasInput) ...[
              const SizedBox(height: 12),
              _LibraryPanel(
                child: ExpansionTile(
                  shape: expressive ? const Border() : null,
                  collapsedShape: expressive ? const Border() : null,
                  childrenPadding: expressive
                      ? const EdgeInsets.only(bottom: 10)
                      : EdgeInsets.zero,
                  leading: SvoiIcon(
                    LucideIcons.slidersHorizontal,
                    color: expressive ? p.secondaryAccent : p.muted,
                    size: 18,
                  ),
                  tilePadding: expressive
                      ? const EdgeInsets.symmetric(horizontal: 14)
                      : EdgeInsets.zero,
                  title: Text(
                    'Параметры импорта',
                    style: expressive
                        ? const TextStyle(fontWeight: FontWeight.w600)
                        : null,
                  ),
                  subtitle: Text(
                    [
                      clean ? 'Отдельные узлы Xray' : 'Исходный профиль',
                      if (!names) 'без названий',
                      if (!metadata) 'без метаданных',
                      if (clean && protocols.isNotEmpty)
                        'протоколов ${protocols.length}',
                    ].join(' · '),
                    style: TextStyle(color: p.muted, fontSize: 12),
                  ),
                  children: [
                    _LibraryToggle(
                      title: const Text('Только узлы Xray'),
                      subtitle: Text(
                        local
                            ? 'Без маршрутов, DNS и дублей. Для ссылок и Xray JSON.'
                            : 'При каждом обновлении убирать маршруты, DNS и дубли в варианте Xray. Другие ядра сохраняют свои настройки.',
                      ),
                      value: clean,
                      onChanged: (v) => setState(() {
                        clean = v;
                        if (!v) names = true;
                      }),
                    ),
                    _LibraryToggle(
                      title: const Text('Сохранить названия узлов Xray'),
                      value: names,
                      onChanged: (v) => setState(() {
                        names = v;
                        if (!v) clean = true;
                      }),
                    ),
                    _LibraryToggle(
                      title: const Text('Данные провайдера'),
                      subtitle: const Text(
                        'Лимит, срок и объявления из заголовков',
                      ),
                      value: metadata,
                      onChanged: (v) => setState(() => metadata = v),
                    ),
                    if (clean) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 2),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            protocols.isEmpty
                                ? 'Все протоколы'
                                : 'Только выбранные протоколы',
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Wrap(
                          spacing: 6,
                          children: [
                            for (final k in [
                              'vless',
                              'vmess',
                              'trojan',
                              'shadowsocks',
                              'hysteria2',
                              'wireguard',
                              'socks',
                              'http',
                            ])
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
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (error.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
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
          label: isCode ? 'Посмотреть профиль' : 'Добавить',
          primary: true,
          icon: isCode ? LucideIcons.arrowRight : LucideIcons.plus,
          onPressed: hasInput && !reading && (mode != 2 || filename.isNotEmpty)
              ? submit
              : null,
        ),
      ],
    );
  }
}
