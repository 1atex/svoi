import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svoi_flutter/backend.dart';
import 'package:svoi_flutter/controller.dart';
import 'package:svoi_flutter/demo.dart';
import 'package:svoi_flutter/main.dart';
import 'package:svoi_flutter/release_notice.dart';

class UpgradeNotice extends ReleaseNoticeStore {
  UpgradeNotice([this.version = '0.7.1-rc.5']) : super(File('unused')) {
    loaded = true;
    onboardingPending = true;
  }
  final String version;
  @override
  String get installedVersion => version;
  @override
  Future<void> completeOnboarding({bool reviewedRelease = false}) async {
    onboardingPending = !reviewedRelease;
    notifyListeners();
  }
}

void main() {
  test('RC4 sees the RC5 release only once', () async {
    final folder = await Directory.systemTemp.createTemp('svoi-rc5-');
    addTearDown(() => folder.delete(recursive: true));
    final file = File('${folder.path}/notice.json');
    final notices = ReleaseNoticeStore(file);
    await notices.load('0.7.1-rc.4');
    await notices.completeOnboarding(reviewedRelease: true);
    await notices.load('0.7.1-rc.5');
    expect(notices.onboardingFirstInstall, isFalse);
    expect(notices.onboardingPending, isTrue);
    await notices.completeOnboarding(reviewedRelease: true);
    final next = ReleaseNoticeStore(file);
    await next.load('0.7.1-rc.5');
    expect(next.onboardingPending, isFalse);
    expect(next.pendingVersion, isNull);
  });

  testWidgets('RC5 upgrade shows the Windows RC6 changes at large text size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = SvoiController(DemoBackend());
    final notices = UpgradeNotice('0.7.1-rc.6');
    await tester.pumpWidget(
      AppearanceScope(
        store: AppearanceStore(),
        child: MaterialApp(
          theme: svoiTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: OnboardingHost(
            store: notices,
            controller: c,
            child: const Scaffold(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('SVOI 0.7.1 RC6  ·  Windows'), findsOneWidget);
    expect(find.text('Точнее измеряем задержку'), findsOneWidget);
    expect(find.text('До 5 000 серверов в подписке'), findsOneWidget);
    expect(find.text('AnyTLS и WireGuard'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    expect(notices.onboardingPending, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
    await c.close();
    notices.dispose();
  });

  testWidgets('tray cleanup, retry and fast restore use one timer each', (
    tester,
  ) async {
    var trimmed = 0, suspended = 0;
    final policy = TrayMemory(() async {
      trimmed++;
    }, () async => ++suspended == 2);
    policy.hide(economy: false);
    await tester.pump(const Duration(seconds: 60));
    expect((trimmed, suspended), (1, 0));
    policy.hide(economy: true);
    await tester.pump(const Duration(seconds: 2));
    policy.cancel();
    await tester.pump(const Duration(seconds: 60));
    expect((trimmed, suspended), (1, 0));
    policy.hide(economy: true);
    policy.hide(economy: true);
    await tester.pump(const Duration(seconds: 29));
    expect((trimmed, suspended), (2, 0));
    await tester.pump(const Duration(seconds: 1));
    expect(suspended, 1);
    await tester.pump(const Duration(seconds: 10));
    expect(suspended, 2);
    await tester.pump(const Duration(seconds: 60));
    expect(suspended, 2);
    policy.cancel();
  });

  test('running VPN can sleep but unfinished operations cannot', () async {
    final c = SvoiController(DemoBackend());
    c.connection.value = {'state': 'running'};
    expect(c.canSuspend, isFalse);
    c.visibility(false);
    expect(c.canSuspend, isTrue);
    c.busy.value = true;
    expect(c.canSuspend, isFalse);
    c.busy.value = false;
    c.connectionPhase.value = 'switching';
    expect(c.canSuspend, isFalse);
    c.connectionPhase.value = '';
    c.checking.value = true;
    expect(c.canSuspend, isFalse);
    c.checking.value = false;
    expect(c.canSuspend, isTrue);
    await c.close();
    expect(c.canSuspend, isFalse);
  });

  test('local preference is opt in and survives theme changes', () async {
    final tmp = await Directory.systemTemp.createTemp('svoi-tray');
    addTearDown(() => tmp.delete(recursive: true));
    final file = File('${tmp.path}/appearance.json');
    final store = AppearanceStore();
    await store.load(file);
    expect(store.trayEconomy, isFalse);
    await store.setTrayEconomy(true);
    await store.select(AppAppearance.light);
    final after = AppearanceStore();
    await after.load(file);
    expect(after.trayEconomy, isTrue);
    expect(after.value, AppAppearance.light);
    await after.setTrayEconomy(false);
    await store.load(file);
    expect(store.trayEconomy, isFalse);
  });

  test(
    'hosted service accepts only a local handshake and detaches safely',
    () async {
      final tmp = await Directory.systemTemp.createTemp('svoi-host');
      addTearDown(() => tmp.delete(recursive: true));
      await expectLater(
        NativeBackend.attach(
          tmp,
          (_) async => '{"address":"http://example.org","key":"test"}',
        ),
        throwsA(isA<ApiException>()),
      );
      var count = 0;
      final api = await NativeBackend.attach(
        tmp,
        (_) async => ++count < 2
            ? ''
            : '{"address":"http://127.0.0.1:12345","key":"test"}',
      );
      expect(api.hosted, isTrue);
      await api.close();
      await api.close();
    },
  );

  testWidgets('upgrade from RC4 shows the release once and lets users opt in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    final store = AppearanceStore();
    final c = SvoiController(DemoBackend());
    final notices = UpgradeNotice();
    await tester.pumpWidget(
      AppearanceScope(
        store: store,
        child: MaterialApp(
          theme: svoiTheme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: OnboardingHost(
            store: notices,
            controller: c,
            child: const Scaffold(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Что нового'), findsOneWidget);
    expect(find.text('Экономичный режим в трее'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(store.trayEconomy, isTrue);
    await tester.tap(find.text('Готово'));
    await tester.pumpAndSettle();
    expect(notices.onboardingPending, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
    await c.close();
    notices.dispose();
  });

  testWidgets(
    'subscription highlight is targeted, finite and respects reduced motion',
    (tester) async {
      final motion = ValueNotifier<({Set<String> ids, bool added})?>(null);
      Widget view(bool disabled) => MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: disabled),
          child: SubscriptionMotion(
            sourceId: 'target',
            motion: motion,
            refreshing: false,
            collapsed: false,
            child: const SizedBox(width: 250, height: 70),
          ),
        ),
      );
      final highlight = find.byKey(const ValueKey('subscription-highlight'));
      await tester.pumpWidget(view(false));
      motion.value = (ids: {'other'}, added: true);
      await tester.pump();
      expect(highlight, findsNothing);
      for (final added in [true, false]) {
        motion.value = (ids: {'target'}, added: added);
        await tester.pump();
        expect(highlight, findsOneWidget);
        await tester.pump(const Duration(seconds: 1));
        expect(highlight, findsNothing);
      }
      await tester.pumpWidget(view(true));
      motion.value = (ids: {'target'}, added: true);
      await tester.pump();
      expect(highlight, findsNothing);
    },
  );
}
