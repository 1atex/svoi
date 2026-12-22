part of 'main.dart';

class LinuxPreferences extends StatelessWidget {
  const LinuxPreferences({super.key, required this.c});
  final SvoiController c;
  @override
  Widget build(BuildContext context) => SettingsBody(
    children: [
      const AppearancePanel(),
      if (c.group.value['owner'] != false)
        Section('Dev Mode', children: [DevModeSwitch(c: c)]),
      ProbeSettingsPanel(c: c),
      Section(
        'Подписки',
        children: [
          ValueListenableBuilder(
            valueListenable: c.preferences,
            builder: (context, preferences, _) => SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Обновлять подписки при запуске'),
              subtitle: const Text('Загрузка выполняется в фоне.'),
              value: preferences['autoRefresh'] == true,
              onChanged: (value) => c.settings({'autoRefresh': value}),
            ),
          ),
          OutlinedButton.icon(
            onPressed: c.refreshSubscriptions,
            icon: const SvoiIcon(Icons.refresh),
            label: const Text('Обновить подписки'),
          ),
        ],
      ),
      Section(
        'Linux Preview',
        children: [
          const Text('Версия $clientVersion · x86_64'),
          const SizedBox(height: 12),
          const Text(
            'TUN использует сетевые права ядра Xray. Пакет .deb настраивает их при установке; приложение работает без sudo. Для переносимого архива инструкция находится в LINUX.md.',
          ),
          const SizedBox(height: 12),
          const Text(
            'DNS управляется вашей системой. Настройки системного прокси и выбор приложений пока доступны только в Windows. В Linux можно использовать TUN, ручной прокси и исключения сайтов.',
          ),
          const SizedBox(height: 12),
          const _LinuxUpdateCheck(),
          TextButton.icon(
            onPressed: () => showLogs(context, c),
            icon: const SvoiIcon(Icons.article_outlined),
            label: const Text('Журнал Xray'),
          ),
        ],
      ),
    ],
  );
}

String linuxReleaseVersion(String body, DateTime now) {
  final feed = jsonDecode(body) as Map<String, dynamic>;
  final age = now.difference(DateTime.parse(feed['generatedAt'] as String));
  final version = feed['linux']['version'] as String;
  if (feed['schema'] != 1 ||
      feed['repository'] != '1atex/svoi' ||
      age > const Duration(hours: 2) ||
      age < const Duration(minutes: -10) ||
      !RegExp(r'^\d+\.\d+\.\d+(?:-(?:rc|beta|prebeta)\.\d+)?$')
          .hasMatch(version)) {
    throw const FormatException();
  }
  return version;
}

class _LinuxUpdateCheck extends StatefulWidget {
  const _LinuxUpdateCheck();
  @override
  State<_LinuxUpdateCheck> createState() => _LinuxUpdateCheckState();
}

class _LinuxUpdateCheckState extends State<_LinuxUpdateCheck> {
  HttpClient? client;
  String? result;
  @override
  void dispose() {
    client?.close(force: true);
    super.dispose();
  }

  Future<String> readVersion(HttpClient http) async {
    final req = await http.getUrl(Uri.https('svoi.space', '/updates.json'));
    req.followRedirects = false;
    final response = await req.close();
    if (response.statusCode != 200) throw const FormatException();
    final bytes = BytesBuilder(copy: false);
    await for (final part in response) {
      if (bytes.length + part.length > 131072) throw const FormatException();
      bytes.add(part);
    }
    return linuxReleaseVersion(utf8.decode(bytes.takeBytes()), DateTime.now());
  }

  Future<void> check() async {
    if (client != null) return;
    final http = HttpClient();
    setState(() {
      client = http;
      result = null;
    });
    try {
      final version = await readVersion(http)
          .timeout(const Duration(seconds: 8));
      result = isNewerRelease(version, clientVersion)
          ? 'Доступна версия $version'
          : 'Установлена актуальная версия';
    } catch (_) {
      result = 'Не удалось проверить версию. Откройте список выпусков.';
    } finally {
      http.close(force: true);
      if (mounted) setState(() => client = null);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (result != null) Text(result!),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          OutlinedButton.icon(
            onPressed: client == null ? check : null,
            icon: const SvoiIcon(Icons.refresh),
            label: Text(client == null ? 'Проверить обновления' : 'Проверяем…'),
          ),
          TextButton.icon(
            onPressed: () => windowChannel.invokeMethod(
              'openExternal',
              'https://github.com/1atex/svoi/releases?q=linux',
            ),
            icon: const SvoiIcon(Icons.download),
            label: const Text('Сборки Linux на GitHub'),
          ),
        ],
      ),
    ],
  );
}
