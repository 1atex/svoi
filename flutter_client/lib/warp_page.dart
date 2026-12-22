part of 'main.dart';

class WarpPage extends StatelessWidget {
  const WarpPage({super.key, required this.c});
  final SvoiController c;
  Future<void> open(BuildContext context, String url) async {
    try {
      await windowChannel.invokeMethod('openExternal', url);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Не удалось открыть ссылку Cloudflare. Попробуйте ещё раз.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => FeatureBody(
    children: [
      RemotePanel(
        c: c,
        path: 'warp',
        builder: (context, data, acting, act) {
          final p = appColors(context);
          final expressive = isExpressive(context);
          final state = data['state']?.toString() ?? 'unknown';
          final installed = data['installed'] == true;
          final active = [
            'connected',
            'connecting',
            'disconnecting',
          ].contains(state);
          final conflict =
              data['vpnRunning'] == true || data['zapretRunning'] == true;
          final title = switch (state) {
            'not-installed' => 'Добавьте WARP',
            'unregistered' => 'Остался первый запуск',
            'connected' => 'WARP подключён',
            'disconnected' => 'Готов к подключению',
            'connecting' => 'Подключаем WARP…',
            'disconnecting' => 'Отключаем WARP…',
            _ => 'Проверьте службу WARP',
          };
          final body = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (expressive)
                const _ToolHeading('Cloudflare WARP', LucideIcons.cloud)
              else
                Row(
                  children: [
                    SvoiIcon(LucideIcons.cloud, color: p.accent, size: 21),
                    const SizedBox(width: 10),
                    const Flexible(
                      child: Text(
                        'Cloudflare WARP',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 18),
              Text(
                title,
                style: TextStyle(
                  fontSize: expressive ? 26 : 23,
                  letterSpacing: expressive ? -.5 : null,
                  fontWeight: FontWeight.w600,
                  color: state == 'connected' ? p.success : p.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                installed
                    ? 'WARP выбирает страну выхода автоматически. Подписка VPN не нужна.'
                    : 'Для подключения без VPN-подписки установите официальный клиент Cloudflare.',
                style: TextStyle(fontSize: 14, color: p.muted, height: 1.55),
              ),
              if ((data['error'] ?? '').toString().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    '${data['error']}',
                    style: TextStyle(color: p.accent),
                  ),
                ),
              if (conflict && !active)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    data['vpnRunning'] == true
                        ? 'Отключите VPN на вкладке «Подключение», чтобы включить WARP.'
                        : 'Остановите zapret, чтобы включить WARP.',
                    style: TextStyle(color: p.accent),
                  ),
                ),
              if (!installed) ...[
                const SizedBox(height: 14),
                AppButton(
                  label: data['componentAvailable'] == true
                      ? 'Установить WARP'
                      : 'Скачать Cloudflare WARP',
                  primary: true,
                  icon: LucideIcons.download,
                  onPressed: acting
                      ? null
                      : data['componentAvailable'] == true
                      ? () => act('install', null)
                      : () => open(
                          context,
                          Platform.isMacOS
                              ? 'https://downloads.cloudflareclient.com/v1/download/macos/ga'
                              : Platform.isLinux
                              ? 'https://pkg.cloudflareclient.com/'
                              : 'https://downloads.cloudflareclient.com/v1/download/windows/ga',
                        ),
                ),
                const SizedBox(height: 12),
                Text(
                  data['installerOpened'] == true
                      ? 'Установщик открыт. Завершите установку в системном окне, затем обновите состояние.'
                      : data['componentAvailable'] == true
                      ? 'Официальный компонент входит в сборку. Системный установщик запросит необходимые права.'
                      : 'Загрузите официальный клиент Cloudflare, установите его и обновите состояние.',
                  style: TextStyle(color: p.muted, fontSize: 13, height: 1.5),
                ),
              ],
              if (state == 'unregistered') ...[
                const SizedBox(height: 14),
                Text(
                  'Зарегистрируйте WARP один раз. Данные регистрации останутся в официальном клиенте Cloudflare.',
                  style: TextStyle(color: p.muted),
                ),
                const SizedBox(height: 12),
                AppButton(
                  label: 'Настроить WARP',
                  primary: true,
                  onPressed: acting
                      ? null
                      : () async {
                          final accepted = await showDialog<bool>(
                            context: context,
                            builder: (dialog) => AlertDialog(
                              scrollable: true,
                              title: const SheetTitle(
                                'Первый запуск WARP',
                                LucideIcons.cloud,
                              ),
                              content: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Регистрация выполняется в Cloudflare. Продолжая, вы принимаете их условия и политику конфиденциальности.',
                                  ),
                                  TextButton(
                                    onPressed: () => open(
                                      context,
                                      'https://www.cloudflare.com/application/terms/',
                                    ),
                                    child: const Text('Условия Cloudflare'),
                                  ),
                                  TextButton(
                                    onPressed: () => open(
                                      context,
                                      'https://www.cloudflare.com/application/privacypolicy/',
                                    ),
                                    child: const Text(
                                      'Политика конфиденциальности',
                                    ),
                                  ),
                                ],
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialog, false),
                                  child: const Text('Отмена'),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(dialog, true),
                                  child: const Text('Принять и настроить'),
                                ),
                              ],
                            ),
                          );
                          if (accepted == true) {
                            await act('register', {'accepted': true});
                          }
                        },
                ),
              ],
            ],
          );
          final dial = Center(
            child: ConnectionDial(
              activeLabel: 'Подключён',
              showElapsed: false,
              foreground: c.visible,
              running: state == 'connected',
              verified: false,
              busy: acting || ['connecting', 'disconnecting'].contains(state),
              hint: active ? 'Отключить WARP' : 'Включить WARP',
              onPressed:
                  acting || (!active && (state != 'disconnected' || conflict))
                  ? null
                  : () => act(active ? 'disconnect' : 'connect', null),
            ),
          );
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Panel(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                            horizontal: 8,
                          ),
                          child: LayoutBuilder(
                            builder: (context, box) {
                              if (!installed || state == 'unregistered') {
                                return body;
                              }
                              if (box.maxWidth < 590) {
                                return Column(
                                  children: [
                                    dial,
                                    const SizedBox(height: 20),
                                    body,
                                  ],
                                );
                              }
                              return Row(
                                children: [
                                  Expanded(child: body),
                                  const SizedBox(width: 32),
                                  SizedBox(width: 232, child: dial),
                                ],
                              );
                            },
                          ),
                        ),
                        if (expressive)
                          const SizedBox(height: 6)
                        else
                          const Divider(height: 28),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            alignment: WrapAlignment.start,
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              TextButton.icon(
                                onPressed: acting
                                    ? null
                                    : () => act('refresh', null),
                                icon: const SvoiIcon(
                                  LucideIcons.refreshCw,
                                  size: 16,
                                ),
                                label: const Text('Обновить состояние'),
                              ),
                              TextButton.icon(
                                onPressed: () => open(
                                  context,
                                  'https://developers.cloudflare.com/warp-client/get-started/${Platform.isMacOS
                                      ? 'macos'
                                      : Platform.isLinux
                                      ? 'linux'
                                      : 'windows'}/',
                                ),
                                icon: const SvoiIcon(
                                  LucideIcons.arrowUpRight,
                                  size: 16,
                                ),
                                label: const Text('Помощь Cloudflare'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (installed && expressive)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: _ToolNote(
                        'WARP продолжит работать после выхода из SVOI. Для завершения сеанса отключите WARP.',
                      ),
                    )
                  else if (installed)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SvoiIcon(LucideIcons.info, size: 16, color: p.muted),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'После закрытия SVOI служба WARP продолжает работать. Отключите её перед выходом, если хотите завершить сеанс.',
                              style: TextStyle(
                                fontSize: 12,
                                color: p.muted,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    ],
  );
}
