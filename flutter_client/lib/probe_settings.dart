part of 'main.dart';

class ProbeSettingsPanel extends StatefulWidget {
  const ProbeSettingsPanel({super.key, required this.c});
  final SvoiController c;

  @override
  State<ProbeSettingsPanel> createState() => _ProbeSettingsPanelState();
}

class _ProbeSettingsPanelState extends State<ProbeSettingsPanel> {
  final form = GlobalKey<FormState>();
  late final TextEditingController url;
  late int timeout, parallel;
  late bool useProviderUrl;
  bool saved = false;

  @override
  void initState() {
    super.initState();
    final prefs = widget.c.preferences.value['probe'] as Map? ?? {};
    url = TextEditingController(
      text: prefs['url'] as String? ?? defaultProbeUrl,
    );
    useProviderUrl =
        prefs['urlSource'] == 'subscription' ||
        (prefs['urlSource'] != 'custom' && url.text == defaultProbeUrl);
    timeout = ((prefs['timeoutSeconds'] as num?)?.toInt() ?? 4).clamp(1, 15);
    parallel = ((prefs['parallel'] as num?)?.toInt() ?? 4).clamp(1, 10);
  }

  @override
  void dispose() {
    url.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    final draft = {
      'url': url.text.trim(),
      'urlSource': useProviderUrl ? 'subscription' : 'custom',
      'timeoutSeconds': timeout,
      'parallel': parallel,
    };
    setState(() => saved = false);
    await widget.c.settings({'probe': draft});
    if (!mounted) return;
    final stored = widget.c.preferences.value['probe'] as Map? ?? {};
    setState(
      () => saved =
          widget.c.message.value.isEmpty &&
          draft.entries.every((entry) => stored[entry.key] == entry.value),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.c.busy, widget.c.probing]),
    builder: (context, _) {
      final locked = widget.c.busy.value || widget.c.probing.value;
      return Section(
        'Проверка задержки',
        subtitle: 'Показываем лучший из двух GET через сервер. Наведите на задержку, чтобы увидеть оба замера и время установки HTTPS-соединения.',
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Адрес проверки из подписки'),
            subtitle: const Text(
              'Если провайдер не указал адрес, SVOI использует запасной URL.',
            ),
            value: useProviderUrl,
            onChanged: locked
                ? null
                : (value) => setState(() {
                    useProviderUrl = value;
                    saved = false;
                  }),
          ),
          const SizedBox(height: 12),
          Form(
            key: form,
            child: TextFormField(
              key: const ValueKey('probe-url'),
              controller: url,
              enabled: !locked,
              autocorrect: false,
              keyboardType: TextInputType.url,
              autovalidateMode: AutovalidateMode.onUserInteraction,
              decoration: InputDecoration(
                prefixIcon: isExpressive(context)
                    ? const SvoiIcon(LucideIcons.globe, size: 17)
                    : null,
                errorMaxLines: 3,
                labelText: useProviderUrl ? 'Запасной URL' : 'Тестовый URL',
                hintText: 'https://example.org/generate_204',
              ),
              onChanged: (_) => setState(() => saved = false),
              validator: (text) {
                final value = text?.trim() ?? '';
                final uri = Uri.tryParse(value);
                if (value.isEmpty ||
                    value.length > 2048 ||
                    RegExp(r'[\s\\]').hasMatch(value) ||
                    uri == null ||
                    !['http', 'https'].contains(uri.scheme) ||
                    uri.host.isEmpty ||
                    uri.userInfo.isNotEmpty ||
                    uri.hasFragment) {
                  return 'Введите HTTP(S)-адрес без логина, пароля и фрагмента';
                }
                return null;
              },
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final preset in {
                'Gstatic': defaultProbeUrl,
                'HiCloud': 'http://connectivitycheck.platform.hicloud.com/generate_204',
              }.entries)
                TextButton(
                  style: isExpressive(context)
                      ? TextButton.styleFrom(
                          backgroundColor: url.text == preset.value
                              ? appColors(context).selected
                              : appColors(context).raised,
                          foregroundColor: url.text == preset.value
                              ? appColors(context).accent
                              : appColors(context).muted,
                          minimumSize: const Size(84, 34),
                        )
                      : null,
                  onPressed: locked
                      ? null
                      : () => setState(() {
                          url.text = preset.value;
                          saved = false;
                        }),
                  child: Text(preset.key),
                ),
            ],
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, bounds) {
              final width = isExpressive(context)
                  ? bounds.maxWidth >=
                            MediaQuery.textScalerOf(context).scale(440)
                        ? (bounds.maxWidth - 16) / 2
                        : bounds.maxWidth
                  : 240.0;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  SizedBox(
                    width: width,
                    child: DropdownButtonFormField<int>(
                      key: ValueKey('probe-timeout-$timeout'),
                      isExpanded: true,
                      initialValue: timeout,
                      decoration: const InputDecoration(labelText: 'Тайм-аут'),
                      items: [
                        for (var i = 1; i <= 15; i++)
                          DropdownMenuItem(value: i, child: Text('$i с')),
                      ],
                      onChanged: locked
                          ? null
                          : (v) => setState(() {
                              timeout = v!;
                              saved = false;
                            }),
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: DropdownButtonFormField<int>(
                      key: ValueKey('probe-parallel-$parallel'),
                      isExpanded: true,
                      initialValue: parallel,
                      decoration: const InputDecoration(
                        labelText: 'Одновременно',
                      ),
                      items: [
                        for (var i = 1; i <= 10; i++)
                          DropdownMenuItem(value: i, child: Text('$i')),
                      ],
                      onChanged: locked
                          ? null
                          : (v) => setState(() {
                              parallel = v!;
                              saved = false;
                            }),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            'После первого прохода повторно проверяем узлы без ответа. Тайм-аут действует на один проход после запуска ядра. TCP проверяется отдельно в меню сервера.',
            style: TextStyle(
              color: appColors(context).muted,
              fontSize: 12.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton(
                onPressed: locked ? null : save,
                child: const Text('Сохранить настройки'),
              ),
              if (widget.c.probing.value)
                const Text(
                  'Дождитесь проверки или остановите её в списке серверов.',
                )
              else if (saved)
                Semantics(
                  liveRegion: true,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SvoiIcon(
                        LucideIcons.circleCheck,
                        size: 16,
                        color: appColors(context).success,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Настройки сохранены',
                          style: TextStyle(color: appColors(context).success),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      );
    },
  );
}
