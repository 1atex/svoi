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
          ButtonStyle? actionStyle(int index) {
            if (!expressive) return null;
            return TextButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              backgroundColor: p.raised,
              foregroundColor: p.ink,
              shape: segmentShape(context, index, 2, false),
            );
          }

          final body = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (expressive)
                Row(
                  children: [
                    SvoiIcon(
                      LucideIcons.cloud,
                      color: state == 'connected'
                          ? p.secondaryAccent
                          : p.accent,
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Cloudflare WARP',
                        style: TextStyle(
                          color: state == 'connected'
                              ? p.secondaryAccent
                              : p.accent,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                )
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
                  fontSize: expressive ? 32 : 23,
                  height: expressive ? 1.15 : null,
                  letterSpacing: expressive ? -.85 : null,
                  fontWeight: expressive ? FontWeight.w700 : FontWeight.w600,
                  color: state == 'connected'
                      ? (expressive ? p.secondaryAccent : p.success)
                      : p.ink,
                ),
              ),
              SizedBox(height: expressive ? 14 : 8),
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
              verified: state == 'connected',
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
              constraints: BoxConstraints(maxWidth: expressive ? 880 : 840),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ToolSurface(
                    padding: const EdgeInsets.fromLTRB(26, 24, 26, 22),
                    shape: BorderRadius.vertical(
                      top: const Radius.circular(36),
                      bottom: Radius.circular(installed ? 12 : 36),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: expressive
                              ? EdgeInsets.zero
                              : const EdgeInsets.symmetric(
                                  vertical: 14,
                                  horizontal: 8,
                                ),
                          child: LayoutBuilder(
                            builder: (context, box) {
                              if (!installed || state == 'unregistered') {
                                return body;
                              }
                              final control = !expressive
                                  ? dial
                                  : AnimatedContainer(
                                      duration: connectionMotion(context),
                                      curve: Curves.easeOutCubic,
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: state == 'connected'
                                            ? p.secondaryContainer
                                            : p.selected,
                                        borderRadius: BorderRadius.only(
                                          topLeft: Radius.circular(
                                            state == 'connected' ? 34 : 118,
                                          ),
                                          topRight: const Radius.circular(28),
                                          bottomLeft: const Radius.circular(28),
                                          bottomRight: Radius.circular(
                                            state == 'connected' ? 118 : 34,
                                          ),
                                        ),
                                      ),
                                      child: dial,
                                    );
                              if (box.maxWidth < 590 ||
                                  MediaQuery.textScalerOf(context).scale(14) >
                                      19) {
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    control,
                                    const SizedBox(height: 20),
                                    body,
                                  ],
                                );
                              }
                              return Row(
                                children: [
                                  Expanded(child: body),
                                  const SizedBox(width: 32),
                                  SizedBox(
                                    width: expressive ? 256 : 232,
                                    child: control,
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        if (expressive)
                          const SizedBox(height: 20)
                        else
                          const Divider(height: 28),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            alignment: WrapAlignment.start,
                            spacing: expressive ? 3 : 10,
                            runSpacing: 8,
                            children: [
                              TextButton.icon(
                                style: actionStyle(0),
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
                                style: actionStyle(1),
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
                      padding: const EdgeInsets.only(top: 4),
                      child: _ToolSurface(
                        shape: const BorderRadius.vertical(
                          top: Radius.circular(12),
                          bottom: Radius.circular(28),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 26,
                          vertical: 18,
                        ),
                        color: Color.lerp(p.canvas, p.surface, .72),
                        child: Row(
                          children: [
                            SvoiIcon(
                              LucideIcons.info,
                              size: 17,
                              color: p.muted,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'После выхода из SVOI служба WARP остаётся активной. Отключите её перед выходом, если хотите завершить сеанс.',
                                style: TextStyle(
                                  color: p.muted,
                                  fontSize: 13,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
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
