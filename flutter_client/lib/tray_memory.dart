part of 'main.dart';

class TrayMemory {
  TrayMemory(this.trim, this.suspend);
  final Future<void> Function() trim;
  final Future<bool> Function() suspend;
  Timer? _light, _deep;
  int _revision = 0;

  void hide({required bool economy}) {
    cancel();
    final revision = _revision;
    _light = Timer(const Duration(seconds: 4), () async {
      try {
        await trim();
      } catch (_) {}
    });
    if (economy) {
      _deep = Timer(const Duration(seconds: 30), () => _attempt(revision));
    }
  }

  Future<void> _attempt(int revision) async {
    try {
      if (await suspend()) return;
    } catch (_) {}
    if (revision == _revision) {
      _deep = Timer(const Duration(seconds: 10), () => _attempt(revision));
    }
  }

  void cancel() {
    _revision++;
    _light?.cancel();
    _deep?.cancel();
  }
}

class TrayEconomySwitch extends StatelessWidget {
  const TrayEconomySwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final store = AppearanceScope.of(context)!;
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: const Text('Экономичный режим в трее'),
      subtitle: const Text(
        'Через 30 секунд выгружать интерфейс. VPN продолжит работать, а окно откроется чуть медленнее.',
      ),
      value: store.trayEconomy,
      onChanged: store.setTrayEconomy,
    );
  }
}
