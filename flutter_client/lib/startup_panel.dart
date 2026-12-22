part of 'main.dart';

class StartupPanel extends StatefulWidget {
  const StartupPanel({super.key, required this.c, this.telegramOnly = false});
  final SvoiController c;
  final bool telegramOnly;
  @override
  State<StartupPanel> createState() => _StartupPanelState();
}

class _StartupPanelState extends State<StartupPanel> {
  Map<String, dynamic>? state;
  bool busy = false;
  String error = '';
  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load() async {
    try {
      final result = await widget.c.api.request('startup');
      if (mounted) {
        setState(() {
          state = result;
          error = '';
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> change({
    required bool enabled,
    required bool zapret,
    bool? telegram,
  }) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final result = await widget.c.api.request(
        'startup',
        method: 'POST',
        body: {
          'enabled': enabled,
          'zapret': zapret,
          'telegramProxy':
              enabled && (telegram ?? state?['telegramProxy'] == true),
        },
      );
      if (mounted) setState(() => state = result);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (!widget.telegramOnly) ...[
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: isExpressive(context)
              ? const SurfaceIcon(LucideIcons.monitor)
              : null,
          title: const Text('Запускать SVOI при входе в Windows'),
          subtitle: const Text(
            'SVOI откроется в трее. VPN можно подключить вручную.',
          ),
          value: state?['enabled'] == true,
          onChanged: state == null || busy
              ? null
              : (value) => change(
                  enabled: value,
                  zapret: value && state?['zapret'] == true,
                ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          secondary: isExpressive(context)
              ? const SurfaceIcon(LucideIcons.shield)
              : null,
          title: const Text('Запускать zapret вместе с Windows'),
          subtitle: Text(
            state?['strategy']?.toString().isNotEmpty == true
                ? 'Стратегия: ${state!['strategy']}. Включает автозапуск SVOI.'
                : 'Сначала выберите стратегию во вкладке zapret.',
          ),
          value: state?['enabled'] == true && state?['zapret'] == true,
          onChanged: state == null || busy
              ? null
              : (value) => change(
                  enabled: value || state?['enabled'] == true,
                  zapret: value,
                ),
        ),
      ],
      SwitchListTile(
        key: const ValueKey('telegram-startup'),
        contentPadding: EdgeInsets.zero,
        secondary: isExpressive(context)
            ? const SurfaceIcon(Icons.telegram)
            : null,
        title: const Text('Запускать Telegram-прокси вместе с Windows'),
        subtitle: const Text(
          'Включает автозапуск SVOI. Первое подключение подтвердите в Telegram.',
        ),
        value: state?['enabled'] == true && state?['telegramProxy'] == true,
        onChanged: state == null || busy
            ? null
            : (value) => change(
                enabled: value || state?['enabled'] == true,
                zapret: state?['zapret'] == true,
                telegram: value,
              ),
      ),
      if (busy || (state == null && error.isEmpty))
        const LinearProgressIndicator(minHeight: 2),
      if (state?['elevated'] == false)
        Text(
          'Для изменения автозапуска откройте SVOI от имени администратора.',
          style: TextStyle(color: appColors(context).muted, fontSize: 12),
        ),
      if (error.isNotEmpty)
        Text(error, style: TextStyle(color: appColors(context).error)),
      if (state == null && error.isNotEmpty)
        TextButton(onPressed: load, child: const Text('Повторить')),
    ],
  );
}
