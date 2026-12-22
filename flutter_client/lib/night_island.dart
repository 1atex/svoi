part of 'main.dart';

class NightIslandPanel extends StatefulWidget {
  const NightIslandPanel({super.key, required this.c});
  final SvoiController c;
  @override
  State<NightIslandPanel> createState() => _NightIslandPanelState();
}

class _NightIslandPanelState extends State<NightIslandPanel> {
  Map<String, dynamic> data = {};
  String error = '';
  bool busy = false;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    widget.c.foreground.addListener(refresh);
    unawaited(refresh());
  }

  Future<void> refresh() async {
    timer?.cancel();
    if (!mounted || !widget.c.visible || busy) return;
    try {
      final next = await widget.c.api.request('night-island');
      if (mounted && jsonEncode(data) != jsonEncode(next)) {
        setState(() => data = next);
      }
    } catch (_) {}
    if (mounted && widget.c.visible) {
      timer = Timer(const Duration(seconds: 2), refresh);
    }
  }

  Future<void> permit(bool enabled) async {
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await widget.c.api.request(
        'night-island',
        method: 'PUT',
        body: {'enabled': enabled, 'candidate': data['candidate'] ?? ''},
      );
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) {
        setState(() => busy = false);
        await refresh();
      }
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    widget.c.foreground.removeListener(refresh);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SwitchListTile(
        key: const ValueKey('night-island-permission'),
        secondary: isExpressive(context)
            ? const SurfaceIcon(LucideIcons.network)
            : null,
        contentPadding: EdgeInsets.zero,
        title: const Text('Разрешить управление из Night Island'),
        subtitle: const Text(
          'Night Island увидит статус VPN и сможет переключать избранные серверы.',
        ),
        value: data['enabled'] == true,
        onChanged: busy ? null : permit,
      ),
      if (busy) const LinearProgressIndicator(minHeight: 2),
      const SizedBox(height: 12),
      Container(
        width: double.infinity,
        decoration: isExpressive(context)
            ? BoxDecoration(
                color: appColors(context).canvas,
                borderRadius: BorderRadius.circular(16),
              )
            : null,
        padding: EdgeInsets.all(isExpressive(context) ? 16 : 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (data['clientChanged'] == true)
              const Text(
                'Сборка Night Island изменилась. Выключите разрешение и включите его снова для новой сборки.',
              )
            else if (data['enabled'] != true &&
                (data['candidate'] ?? '').toString().isEmpty)
              const Text(
                'В Night Island откройте «Настройки → Интеграции → VPN» и выберите SVOI. Затем включите разрешение здесь.',
              )
            else if (data['enabled'] != true)
              const Text(
                'Night Island обнаружен. Проверьте путь к приложению перед включением доступа.',
              ),
            if ((data['clientPath'] ?? '').toString().isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: SelectableText(
                  data['clientPath'].toString(),
                  style: TextStyle(
                    color: appColors(context).ink,
                    fontFamily: 'Consolas',
                    fontSize: 13,
                  ),
                ),
              ),
            Text(
              'Разрешение действует только для этой сборки на этом ПК. Отключите переключатель, чтобы отозвать доступ.',
              style: TextStyle(
                color: appColors(context).muted,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
      if (error.isNotEmpty)
        Text(error, style: TextStyle(color: appColors(context).accent)),
    ],
  );
}
