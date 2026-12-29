part of 'main.dart';

String coreLabel(String? core) => switch (core) {
  'sing-box' => 'sing-box',
  'mihomo' => 'Mihomo',
  _ => 'Xray',
};

class CorePicker extends StatelessWidget {
  const CorePicker({super.key, required this.c, this.concise = false});
  final SvoiController c;
  final bool concise;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([c.connection, c.busy]),
    builder: (context, _) {
      final state = c.connection.value;
      final current = state['core'] as String? ?? 'xray';
      final cores =
          (state['capabilities']?['cores'] as List? ??
                  [
                    {'id': 'xray', 'available': state['available'] == true},
                    {'id': 'sing-box', 'available': false},
                    {'id': 'mihomo', 'available': false},
                  ])
              .cast<Map>();
      final locked =
          c.busy.value ||
          ['running', 'starting', 'stopping'].contains(state['state']);
      Future<void> select(String? value) async {
        if (locked) return;
        if (value == null || value == current) return;
        await c.action(() async {
          c.cancelProbes();
          final result = await c.api.request(
            'connection/core',
            method: 'POST',
            body: {'core': value},
          );
          c.connection.value = result;
          await c.clearProbeHistory();
          final modes =
              result['capabilities']?['supportedModes'] as List? ?? ['local'];
          if (!modes.contains(c.mode.value)) {
            await c.setMode(
              modes.contains('system') && Platform.isWindows
                  ? 'system'
                  : 'local',
            );
          }
        });
      }

      final p = appColors(context);
      final segments =
          concise &&
          isExpressive(context) &&
          cores.length <= 3 &&
          MediaQuery.textScalerOf(context).scale(14) <= 17;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (segments) ...[
            Text(
              'Ядро подключения',
              style: TextStyle(color: p.muted, fontSize: 12),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final (index, core) in cores.indexed) ...[
                  if (index > 0) const SizedBox(width: 3),
                  Expanded(
                    child: Tooltip(
                      message: core['available'] != true
                          ? 'Ядро не установлено'
                          : locked
                          ? 'Сначала отключите VPN'
                          : coreLabel(core['id'] as String),
                      child: Semantics(
                        selected: core['id'] == current,
                        child: TextButton(
                          key: ValueKey("choose-core-${core['id']}"),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            backgroundColor: core['id'] == current
                                ? p.selected
                                : p.raised,
                            disabledBackgroundColor: core['id'] == current
                                ? p.selected
                                : p.raised,
                            foregroundColor: core['id'] == current
                                ? p.accent
                                : p.ink,
                            disabledForegroundColor: core['id'] == current
                                ? p.accent
                                : p.muted.withValues(alpha: .62),
                            shape: segmentShape(
                              context,
                              index,
                              cores.length,
                              core['id'] == current,
                            ),
                          ),
                          onPressed: locked || core['available'] != true
                              ? null
                              : () => select(core['id'] as String),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              coreLabel(core['id'] as String),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ] else
            DropdownButtonFormField<String>(
              key: ValueKey('core-$current'),
              initialValue: current,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Ядро подключения'),
              items: [
                for (final core in cores)
                  DropdownMenuItem(
                    value: core['id'] as String,
                    enabled: core['available'] == true,
                    child: Text(
                      '${coreLabel(core['id'] as String)}${core['available'] == true ? '' : ' · недоступно'}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              borderRadius: BorderRadius.circular(
                isExpressive(context) ? 18 : 10,
              ),
              onChanged: locked ? null : select,
            ),
          if (!concise || locked) ...[
            const SizedBox(height: 8),
            Text(
              locked
                  ? 'Чтобы сменить ядро, сначала отключите VPN.'
                  : current == 'xray'
                  ? 'Профили Xray и ссылки. Для AnyTLS выберите sing-box или Mihomo.'
                  : 'Ссылки и профили ${coreLabel(current)}. ${Platform.isWindows ? 'Доступны TUN и прокси.' : 'TUN на этой платформе пока доступен с Xray.'}',
              style: TextStyle(
                fontSize: 12,
                color: appColors(context).muted,
                height: 1.5,
              ),
            ),
          ],
        ],
      );
    },
  );
}
