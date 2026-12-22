part of 'main.dart';

class TelegramProxyPanel extends StatelessWidget {
  const TelegramProxyPanel({super.key, required this.c});
  final SvoiController c;

  Future<void> openTelegram(BuildContext context, String link) async {
    try {
      await windowChannel.invokeMethod('openTelegramProxy', link);
    } catch (_) {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const SheetTitle('Откройте Telegram Desktop', Icons.telegram),
          content: const Text(
            'Установите Telegram Desktop или скопируйте ссылку и откройте её в Telegram. Подтвердите подключение к прокси в появившемся окне.',
          ),
          actions: [
            TextButton(
              onPressed: () => Clipboard.setData(ClipboardData(text: link)),
              child: const Text('Скопировать ссылку'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Закрыть'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Section(
    'Telegram',
    children: [
      RemotePanel(
        c: c,
        path: 'tg-proxy',
        builder: (context, data, acting, act) {
          final expressive = isExpressive(context);
          final running = data['running'] == true;
          final version = data['version']?.toString().trim() ?? '';
          final installed = data['installed'] == true;
          final link = data['link']?.toString() ?? '';
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (expressive)
                Row(
                  children: [
                    ExpressiveEmblem(
                      size: 54,
                      active: running,
                      color: running
                          ? appColors(context).secondaryAccent
                          : appColors(context).accent,
                      child: SvoiIcon(
                        Icons.telegram,
                        size: 26,
                        color: running
                            ? appColors(context).secondaryContainer
                            : appColors(context).onAccent,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'tg-ws-proxy · Flowseal',
                            style: TextStyle(
                              color: appColors(context).muted,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            running
                                ? 'Работает'
                                : installed
                                ? 'Остановлен'
                                : 'Прокси не установлен',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              color: running
                                  ? appColors(context).secondaryAccent
                                  : appColors(context).ink,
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
                      Icons.telegram,
                      size: 24,
                      color: appColors(context).accent,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'tg-ws-proxy · Flowseal',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    StatusPill(
                      running ? 'Работает' : 'Остановлен',
                      active: running,
                    ),
                  ],
                ),
              const SizedBox(height: 12),
              Text(
                running
                    ? 'Откройте Telegram Desktop и подтвердите подключение к прокси.'
                    : 'Локальный прокси для Telegram Desktop работает независимо от zapret и VPN.',
                style: TextStyle(color: appColors(context).muted, height: 1.5),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: expressive ? 5 : 10,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: const ValueKey('tg-proxy-power'),
                    style: expressive && running
                        ? FilledButton.styleFrom(
                            backgroundColor: appColors(context).raised,
                            foregroundColor: appColors(context).ink,
                          )
                        : null,
                    onPressed: acting || !installed
                        ? null
                        : () => act(running ? 'stop' : 'start', null),
                    icon: SvoiIcon(
                      running ? LucideIcons.square : LucideIcons.play,
                      size: 16,
                    ),
                    label: Text(
                      acting
                          ? 'Подождите…'
                          : running
                          ? 'Остановить'
                          : 'Запустить',
                    ),
                  ),
                  OutlinedButton.icon(
                    style: expressive && running && !acting && link.isNotEmpty
                        ? OutlinedButton.styleFrom(
                            backgroundColor: appColors(context).accent,
                            foregroundColor: appColors(context).onAccent,
                            side: BorderSide.none,
                          )
                        : null,
                    onPressed: running && !acting && link.isNotEmpty
                        ? () => openTelegram(context, link)
                        : null,
                    icon: const SvoiIcon(Icons.telegram, size: 17),
                    label: const Text('Подключить Telegram'),
                  ),
                  IconButton(
                    tooltip: 'Скопировать ссылку прокси',
                    onPressed: running && link.isNotEmpty
                        ? () async {
                            await Clipboard.setData(ClipboardData(text: link));
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Ссылка скопирована'),
                                ),
                              );
                            }
                          }
                        : null,
                    icon: const SvoiIcon(LucideIcons.copy, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                running
                    ? 'Прокси доступен, пока открыт SVOI, в том числе в трее.'
                    : 'После остановки отключите этот прокси и в настройках Telegram.',
                style: TextStyle(fontSize: 12, color: appColors(context).muted),
              ),
              if (!installed)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Компонент отсутствует. Установите полную сборку SVOI.',
                  ),
                ),
              if ((data['error'] ?? '').toString().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    '${data['error']}',
                    style: TextStyle(color: appColors(context).accent),
                  ),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                children: [
                  TextButton(
                    onPressed: running || acting
                        ? null
                        : () async {
                            final form = GlobalKey<FormState>();
                            var current = '${data['port'] ?? 1443}';
                            final port = await showDialog<int>(
                              context: context,
                              builder: (dialog) {
                                void submit() {
                                  if (form.currentState!.validate()) {
                                    Navigator.pop(dialog, int.parse(current));
                                  }
                                }

                                return AlertDialog(
                                  scrollable: true,
                                  title: const SheetTitle(
                                    'Порт Telegram-прокси',
                                    LucideIcons.network,
                                  ),
                                  content: Form(
                                    key: form,
                                    child: TextFormField(
                                      autofocus: true,
                                      initialValue: current,
                                      onChanged: (value) =>
                                          current = value.trim(),
                                      onFieldSubmitted: (_) => submit(),
                                      keyboardType: TextInputType.number,
                                      autovalidateMode:
                                          AutovalidateMode.onUserInteraction,
                                      validator: (value) {
                                        final parsed = int.tryParse(
                                          value?.trim() ?? '',
                                          radix: 10,
                                        );
                                        return parsed != null &&
                                                parsed >= 1024 &&
                                                parsed <= 65535
                                            ? null
                                            : 'Введите число от 1024 до 65535';
                                      },
                                      decoration: const InputDecoration(
                                        labelText: 'Порт',
                                        helperText: 'После изменения повторно подключите Telegram.',
                                        helperMaxLines: 2,
                                        errorMaxLines: 2,
                                      ),
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(dialog),
                                      child: const Text('Отмена'),
                                    ),
                                    FilledButton(
                                      onPressed: submit,
                                      child: const Text('Сохранить'),
                                    ),
                                  ],
                                );
                              },
                            );
                            if (port != null) {
                              await act('config', {'port': port});
                            }
                          },
                    child: Text('Порт ${data['port'] ?? 1443}'),
                  ),
                  TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (dialog) => AlertDialog(
                        title: const SheetTitle(
                          'Журнал Telegram-прокси',
                          LucideIcons.scrollText,
                        ),
                        content: SizedBox(
                          width: 650,
                          child: SingleChildScrollView(
                            child: SelectableText(
                              (data['logs'] as List? ?? []).isEmpty
                                  ? 'Журнал пока пуст.'
                                  : (data['logs'] as List).join('\n'),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontFamily: 'Consolas',
                                height: 1.55,
                              ),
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
                    child: const Text('Журнал'),
                  ),
                  TextButton(
                    onPressed: () => windowChannel.invokeMethod(
                      'openExternal',
                      'https://github.com/Flowseal/tg-ws-proxy',
                    ),
                    child: Text(
                      version.isEmpty ? 'О проекте' : 'О проекте · $version',
                    ),
                  ),
                ],
              ),
              if (!expressive)
                Text(
                  'Встроен в SVOI и обновляется вместе с приложением.',
                  style: TextStyle(
                    fontSize: 11,
                    color: appColors(context).muted,
                  ),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 16),
      const Divider(),
      StartupPanel(c: c, telegramOnly: true),
    ],
  );
}
