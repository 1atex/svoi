import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/services.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:country_flags/country_flags.dart';

import 'countries.dart';
import 'ui_icons.dart';
export 'ui_icons.dart';

import 'backend.dart';
import 'controller.dart';
import 'user_failure.dart';
import 'demo.dart';
import 'data_directory.dart';
import 'release_notice.dart';
import 'release_notice_banner.dart';
part 'features.dart';
part 'settings_sections.dart';
part 'night_island.dart';
part 'core_picker.dart';
part 'update_banner.dart';
part 'design.dart';
part 'dialogs.dart';
part 'expressive.dart';
part 'overview.dart';
part 'desktop_workspace.dart';
part 'connection_preview.dart';
part 'toast.dart';
part 'desktop_titlebar.dart';
part 'community.dart';
part 'linux_preferences.dart';
part 'appearance.dart';
part 'power_control.dart';
part 'connection_dial.dart';
part 'connection_view.dart';
part 'connection_card.dart';
part 'servers.dart';
part 'zapret_page.dart';
part 'tg_proxy_panel.dart';
part 'warp_page.dart';
part 'tray.dart';
part 'tray_memory.dart';
part 'startup_panel.dart';
part 'network_tools.dart';
part 'speed_tools.dart';
part 'portable_tools.dart';
part 'speed_chart.dart';
part 'subscription_details.dart';
part 'subscription_tools.dart';
part 'subscription_infra.dart';
part 'subscription_export.dart';
part 'subscription_import.dart';
part 'activity_motion.dart';
part 'subscription_order.dart';
part 'probe_settings.dart';
part 'public_ip.dart';
part 'scenario_widgets.dart';
part 'traffic_rules.dart';
part 'site_tools.dart';
part 'onboarding.dart';

const windowChannel = MethodChannel('dev.svoi/window');
const canvas = Color(0xff101013),
    surface = Color(0xff19191e),
    edge = Color(0xff303037),
    muted = Color(0xffaaa8a3),
    accent = Color(0xffe7b96a),
    raised = Color(0xff232329),
    ink = Color(0xfff4f2ed),
    success = Color(0xff91d9b5);
void main(List<String> args) {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    Bootstrap(
      demo: args.contains('--demo'),
      startup: args.contains('--startup'),
    ),
  );
}

class Bootstrap extends StatefulWidget {
  const Bootstrap({
    super.key,
    this.demo = false,
    this.startup = false,
    this.backend,
  });
  final bool demo;
  final bool startup;
  final Backend? backend;
  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> with WidgetsBindingObserver {
  final _appearance = AppearanceStore();
  late final _memory = TrayMemory(_trim, _suspend);
  late final ValueNotifier<bool> _onboardingVisible;
  ReleaseNoticeStore? _releaseNotice;
  SvoiController? _controller;
  String? _error;
  bool _ready = false, _closing = false;
  late final Future<void> _launch;
  final _shellKey = GlobalKey<_SvoiShellState>();
  @override
  void initState() {
    super.initState();
    _onboardingVisible = ValueNotifier(!widget.startup);
    WidgetsBinding.instance.addObserver(this);
    windowChannel.setMethodCallHandler((call) async {
      if (call.method == 'windowState') {
        windowMaximized.value = call.arguments == true;
      }
      if (call.method == 'captionHover') {
        windowMaxHovered.value = call.arguments == true;
      }
      if (call.method == 'requestClose') await _close();
      if (call.method == 'visibility') {
        _onboardingVisible.value = call.arguments == true;
        if (_ready) _controller?.visibility(call.arguments == true);
        if (Platform.isWindows) {
          if (call.arguments == true) {
            _memory.cancel();
          } else if (_ready) {
            _memory.hide(economy: _appearance.trayEconomy);
          }
        }
      }
      if (call.method == 'trayAction' && call.arguments is String) {
        await _shellKey.currentState?._tray.handle(call.arguments as String);
      }
    });
    unawaited(windowChannel.invokeMethod('ready'));
    _launch = _start();
  }

  Future<void> _trim() async {
    if (_closing || !mounted || _onboardingVisible.value) return;
    PaintingBinding.instance.imageCache.clear();
    await windowChannel.invokeMethod<void>('trim');
  }

  Future<bool> _suspend() async {
    final c = _controller;
    bool safe() {
      final shell = _shellKey.currentContext;
      return mounted &&
          !_closing &&
          _appearance.trayEconomy &&
          !_onboardingVisible.value &&
          shell != null &&
          ModalRoute.of(shell)?.isCurrent == true &&
          c != null &&
          c.canSuspend;
    }

    if (c == null ||
        c.api is! NativeBackend ||
        !(c.api as NativeBackend).hosted) {
      return true;
    }
    if (!safe()) return false;
    await c.saveSession();
    await _appearance.flush();
    if (!safe()) return false;
    return await windowChannel.invokeMethod<bool>('suspend') == true;
  }

  Future<void> _start() async {
    try {
      final data = widget.demo
          ? Directory.systemTemp
          : await prepareDataDirectory();
      if (!widget.demo) {
        await _appearance.load(File('${data.path}/appearance.json'));
        final notices = ReleaseNoticeStore(
          File('${data.path}/release-notice.json'),
        );
        try {
          final previous = Platform.isWindows
              ? await installerPreviousVersion(
                  File(
                    '${File(Platform.resolvedExecutable).parent.path}/launch.ini',
                  ),
                  clientVersion,
                )
              : null;
          await notices.load(clientVersion, previousInstall: previous);
          _releaseNotice = notices;
        } catch (_) {
          notices.dispose();
        }
      }
      final hosted =
          Platform.isWindows && !widget.demo && widget.backend == null;
      final resume =
          hosted && await windowChannel.invokeMethod<bool>('resuming') == true;
      final api =
          widget.backend ??
          (widget.demo
              ? DemoBackend(interactive: true)
              : hosted
              ? await NativeBackend.attach(
                  data,
                  (path) => windowChannel.invokeMethod<String>(
                    'desktopBackend',
                    path,
                  ),
                )
              : await NativeBackend.launch(data, startup: widget.startup));
      _controller = SvoiController(
        api,
        sessionFile: widget.demo ? null : File('${data.path}/session.json'),
      );
      await _controller!.initialize(resume: resume);
      if (Platform.isWindows && mounted && !_closing) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _closing) return;
          unawaited(windowChannel.invokeMethod('interfaceReady'));
          if (!_onboardingVisible.value) {
            _controller?.visibility(false);
            _memory.hide(economy: _appearance.trayEconomy);
          }
        });
      }
      if (mounted) setState(() => _ready = true);
    } catch (e) {
      await _controller?.close();
      if (mounted) {
        setState(() {
          _ready = false;
          _error = e.toString();
        });
      }
      if (widget.startup) await windowChannel.invokeMethod('show');
      return;
    }
    if (widget.startup && mounted && !_closing) {
      try {
        final api = _controller!.api;
        final zapret = await api.request('zapret');
        if (zapret['error']?.toString().isNotEmpty == true) {
          _controller!.message.value = zapret['error'].toString();
          await windowChannel.invokeMethod('show');
        } else {
          await windowChannel.invokeMethod('tray');
        }
      } catch (e) {
        _controller!.message.value = 'Не удалось завершить запуск в трее: $e';
        try {
          await windowChannel.invokeMethod('show');
        } catch (_) {}
      }
    }
  }

  Future<void> _close() async {
    if (_closing) return;
    _memory.cancel();
    // Linux destroys its GL view after asynchronous backend cleanup. Keep the
    // existing scene until then instead of rebuilding the entire tree at exit.
    if (Platform.isLinux) {
      _closing = true;
    } else {
      setState(() => _closing = true);
    }
    if (_controller == null) await _launch;
    await _controller?.close();
    await _appearance.flush().catchError((Object _) {});
    await windowChannel.invokeMethod('close');
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_ready || _closing) return;
    _controller?.visibility(
      _onboardingVisible.value &&
          (state == AppLifecycleState.resumed ||
              state == AppLifecycleState.inactive),
    );
  }

  @override
  void didChangeAccessibilityFeatures() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _memory.cancel();
    _appearance.dispose();
    _onboardingVisible.dispose();
    _releaseNotice?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppearanceScope(
    store: _appearance,
    child: ValueListenableBuilder(
      valueListenable: _appearance,
      builder: (context, appearance, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'SVOI',
        theme: svoiTheme(
          expressive: _appearance.expressive,
          palette: appearance == AppAppearance.system
              ? SvoiColors.light
              : SvoiColors.forAppearance(appearance),
        ),
        darkTheme: svoiTheme(expressive: _appearance.expressive),
        themeMode: appearance == AppAppearance.system
            ? ThemeMode.system
            : ThemeMode.light,
        themeAnimationDuration:
            WidgetsBinding
                .instance
                .platformDispatcher
                .accessibilityFeatures
                .disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 180),
        builder: (context, child) => _controller == null
            ? child!
            : ValueListenableBuilder(
                valueListenable: _controller!.foreground,
                child: child,
                builder: (context, visible, child) => TickerMode(
                  enabled: visible,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      child!,
                      Positioned(
                        bottom: 16,
                        right: 16,
                        child: SizedBox(
                          width: MediaQuery.sizeOf(context).width < 420
                              ? MediaQuery.sizeOf(context).width - 32
                              : 360,
                          child: SvoiToastHost(c: _controller!),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        home: Builder(
          builder: (context) => _closing && !Platform.isLinux
              ? const DesktopStartup(
                  child: Center(child: Text('Завершаем соединение…')),
                )
              : _ready
              ? SvoiShell(
                  key: _shellKey,
                  controller: _controller!,
                  hostToasts: false,
                  demo: widget.demo,
                  releaseNotice: _releaseNotice,
                  onboardingVisible: _onboardingVisible,
                )
              : DesktopStartup(
                  child: Center(
                    child: SizedBox(
                      width: 520,
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SvoiIcon(
                              Icons.shield_outlined,
                              size: 44,
                              color: appColors(context).accent,
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'SVOI',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 20),
                            if (_error == null)
                              const LinearProgressIndicator()
                            else
                              SelectableText(
                                _error!,
                                style: TextStyle(
                                  color: appColors(context).error,
                                ),
                              ),
                            const SizedBox(height: 16),
                            Text(
                              _error == null
                                  ? 'Запускаем локальный сервис…'
                                  : 'Закройте окно и запустите SVOI повторно.',
                              style: TextStyle(color: appColors(context).muted),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
    ),
  );
}

class SvoiShell extends StatefulWidget {
  const SvoiShell({
    super.key,
    required this.controller,
    this.demo = false,
    this.hostToasts = true,
    this.releaseNotice,
    this.onboardingVisible,
  });
  final SvoiController controller;
  final bool demo;
  final bool hostToasts;
  final ReleaseNoticeStore? releaseNotice;
  final ValueListenable<bool>? onboardingVisible;
  @override
  State<SvoiShell> createState() => _SvoiShellState();
}

class _SvoiShellState extends State<SvoiShell> {
  int page = 0;
  final _serverSearch = FocusNode(debugLabel: 'server-search');
  late final TrayBridge _tray;
  bool _trayDialogOpen = false;
  @override
  void initState() {
    super.initState();
    _tray = TrayBridge(widget.controller, open: _openTrayAction)..attach();
    widget.controller.approveZapretPause = () async {
      await windowChannel.invokeMethod('show');
      if (!mounted) return 'cancel';
      return await showDialog<String>(
            context: context,
            builder: (context) => _SvoiDialog(
              scrollable: true,
              title: const SheetTitle(
                'Приостановить zapret?',
                LucideIcons.shield,
              ),
              content: const Text(
                'Для подключения TUN SVOI остановит свою стратегию zapret и вернёт её после отключения VPN. Если VPN не запустится, zapret тоже будет восстановлен.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, 'cancel'),
                  child: const Text('Отмена'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, 'always'),
                  child: const Text('Всегда переключать'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, 'once'),
                  child: const Text('Продолжить'),
                ),
              ],
            ),
          ) ??
          'cancel';
    };
  }

  Future<void> _openTrayAction(String action) async {
    if (!mounted) return;
    await windowChannel.invokeMethod('show');
    if (!mounted) return;
    if (action == 'servers' || action == 'settings' || action == 'connection') {
      setState(() => page = action == 'settings' ? 5 : 0);
      return;
    }
    if (_trayDialogOpen) return;
    _trayDialogOpen = true;
    try {
      if (action == 'import') await importDialog(context, widget.controller);
      if (action == 'scenarios' && mounted) {
        await showDesktopSheet(
          context,
          'Сценарии',
          ScenarioManager(c: widget.controller),
        );
      }
      if (action == 'logs' && mounted) {
        await showLogs(context, widget.controller);
      }
    } finally {
      _trayDialogOpen = false;
    }
  }

  @override
  void dispose() {
    _serverSearch.dispose();
    _tray.dispose();
    widget.controller.approveZapretPause = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return CallbackShortcuts(
      bindings: {
        if (page == 0)
          SingleActivator(
            LogicalKeyboardKey.keyF,
            control: !Platform.isMacOS,
            meta: Platform.isMacOS,
          ): () {
            if (_serverSearch.context != null) _serverSearch.requestFocus();
          },
      },
      child: Focus(autofocus: true, skipTraversal: true, child: _workspace(c)),
    );
  }

  Widget _workspace(SvoiController c) => OnboardingHost(
    store: widget.releaseNotice,
    controller: c,
    visible: widget.onboardingVisible,
    platform: Platform.isLinux ? 'linux' : 'windows',
    child: Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(child: SeasonalBackdrop()),
          Column(
            children: [
              DesktopTitlebar(
                page: page,
                onPage: (value) => setState(() => page = value),
                onProfiles: () => showDesktopSheet(
                  context,
                  'Профили и перенос',
                  ProfilePage(c: c),
                ),
              ),
              const Divider(height: 1),
              if (Platform.isWindows && !widget.demo)
                AvailableUpdateBanner(
                  c: c,
                  open: () => setState(() => page = 5),
                ),
              if (widget.releaseNotice != null)
                ReleaseNoticeBanner(
                  store: widget.releaseNotice!,
                  platform: Platform.isLinux ? 'linux' : 'windows',
                  open: (uri) => windowChannel.invokeMethod<void>(
                    'openExternal',
                    uri.toString(),
                  ),
                ),
              ValueListenableBuilder(
                valueListenable: c.message,
                builder: (context, message, _) => message.isEmpty
                    ? const SizedBox.shrink()
                    : Material(
                        color: appColors(context).errorSurface,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 6, 12, 6),
                          child: Row(
                            children: [
                              SvoiIcon(
                                LucideIcons.info,
                                size: 18,
                                color: appColors(context).error,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  message,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              IconButton(
                                tooltip: 'Закрыть сообщение',
                                onPressed: () => c.message.value = '',
                                icon: const SvoiIcon(LucideIcons.x, size: 18),
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
              Expanded(
                child: _PageEntrance(
                  page: page,
                  child: switch (page) {
                    4 => ZapretPage(c: c),
                    7 => WarpPage(c: c),
                    5 => PreferencesPage(c: c),
                    6 => NetworkToolsPage(c: c),
                    _ => DesktopWorkspace(c: c, searchFocus: _serverSearch),
                  },
                ),
              ),
            ],
          ),
          if (widget.hostToasts)
            Positioned(
              bottom: 16,
              right: 16,
              child: SizedBox(
                width: MediaQuery.sizeOf(context).width < 420
                    ? MediaQuery.sizeOf(context).width - 32
                    : 360,
                child: SvoiToastHost(c: c),
              ),
            ),
        ],
      ),
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: appColors(context).surface,
    shape: RoundedRectangleBorder(
      side: isExpressive(context)
          ? BorderSide.none
          : BorderSide(color: appColors(context).edge),
      borderRadius: BorderRadius.circular(isExpressive(context) ? 24 : 14),
    ),
    child: Padding(padding: const EdgeInsets.all(18), child: child),
  );
}

Future<void> importDialog(
  BuildContext context,
  SvoiController c, {
  ImportSource source = ImportSource.text,
}) async {
  final result = await showDialog<Map<String, String>>(
    context: context,
    builder: (_) => SubscriptionImportDialog(source: source),
  );
  if (result != null && context.mounted) {
    final value = result['content']!;
    if (value.trim().startsWith('SVOI1.')) {
      await receivePreview(context, c, value.trim());
    } else {
      await c.importText(
        value,
        responseFormat: result['responseFormat'] ?? 'auto',
        options: result['options'] == null
            ? null
            : jsonDecode(result['options']!) as Map<String, dynamic>,
      );
    }
  }
}

Future<void> showConfig(
  BuildContext context,
  SvoiController c,
  ServerEntry server,
) async {
  final parentContext = context;
  final future = c.config(server);
  if (!context.mounted) return;
  await showDialog(
    context: context,
    builder: (context) => _SvoiDialog(
      title: Row(
        children: [
          CountryMark(country: server.country),
          const SizedBox(width: 12),
          Expanded(
            child: Tooltip(
              message: server.country.title,
              excludeFromSemantics: true,
              child: Text(
                server.country.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 760,
        height: 420,
        child: FutureBuilder(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return SelectableText(snapshot.error.toString());
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final data = snapshot.data!;
            return DefaultTabController(
              length: 2,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        SvoiIcon(
                          LucideIcons.lock,
                          size: 15,
                          color: appColors(context).muted,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'JSON содержит ключи доступа',
                            style: TextStyle(
                              color: appColors(context).muted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        if (MediaQuery.sizeOf(context).width > 660 &&
                            (data['rules'] != null ||
                                data['balancers'] != null))
                          Text(
                            'Правил: ${data['rules'] ?? 0}   ·   Балансировщиков: ${data['balancers'] ?? 0}',
                            style: TextStyle(
                              color: appColors(context).muted,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const _WindowTabs([
                    (LucideIcons.fileCode, 'Для подключения'),
                    (LucideIcons.layers, 'Исходная'),
                  ]),
                  Expanded(
                    child: TabBarView(
                      children: [
                        for (final key in ['effective', 'original'])
                          ConfigPane(
                            c: c,
                            name: 'svoi-$key.json',
                            text: const JsonEncoder.withIndent('  ')
                                .convert(data[key]),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
      actions: [
        if (server.json['fullProfile'] == true &&
            server.json['sourceProfileCore'] == null)
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              showProfileNodes(parentContext, c, server);
            },
            child: const Text('Создать отдельные узлы'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Закрыть'),
        ),
      ],
    ),
  );
}

Future<void> showProfileNodes(
  BuildContext context,
  SvoiController c,
  ServerEntry server,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => _SvoiDialog(
      scrollable: true,
      title: const SheetTitle('Отдельные узлы из профиля', LucideIcons.layers),
      content: const SizedBox(
        width: 460,
        child: Text(
          'Полный профиль использует правила Xray. Можно создать отдельную подписку с его узлами для проверки и подключения через другое ядро.\n\n'
          'В копиях не будет правил, балансировки, резервных маршрутов и DNS исходного профиля. Исходный профиль сохранится. Копии не обновляются вместе с подпиской.',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Отмена'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Создать копии узлов'),
        ),
      ],
    ),
  );
  if (confirmed == true) await c.extractProfileNodes(server);
}

Future<void> showLogs(BuildContext context, SvoiController c) async {
  final future = c.logs();
  if (!context.mounted) return;
  await showDialog(
    context: context,
    builder: (context) => _SvoiDialog(
      title: const SheetTitle('Журнал ядра', LucideIcons.scrollText),
      content: SizedBox(
        width: 760,
        height: 420,
        child: FutureBuilder(
          future: future,
          builder: (context, snapshot) => snapshot.hasError
              ? Text(snapshot.error.toString())
              : !snapshot.hasData
              ? const Center(child: CircularProgressIndicator())
              : (snapshot.data!['logs'] as List? ?? []).isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SurfaceIcon(LucideIcons.scrollText),
                      const SizedBox(height: 12),
                      const Text(
                        'В журнале пока нет записей',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                )
              : _WindowTextPanel((snapshot.data!['logs'] as List).join('\n')),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Закрыть'),
        ),
      ],
    ),
  );
}
