import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svoi_flutter/controller.dart';
import 'package:svoi_flutter/main.dart';

import 'connection_ui_test.dart' show ConnectionBackend;
import 'expressive_polish_test.dart' show workspace;
import 'features_test.dart' show FeatureBackend;

void main() {
  test(
    'panel fill survives restarts and older settings default to mint',
    () async {
      final dir = await Directory.systemTemp.createTemp('svoi-fill-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/appearance.json');
      await file.writeAsString('{"theme":"ocean","expressive":true}');
      final store = AppearanceStore();
      await store.load(file);
      expect(store.panelFill, PanelFill.mint);
      for (final fill in PanelFill.values) {
        await store.selectPanelFill(fill);
        final loaded = AppearanceStore();
        await loaded.load(file);
        expect(loaded.panelFill, fill);
        expect(loaded.value, AppAppearance.ocean);
        expect(loaded.expressive, isTrue);
        loaded.dispose();
      }
      await file.writeAsString('{"panelFill":"unknown"}');
      await store.load(file);
      expect(store.panelFill, PanelFill.mint);
      store.dispose();
    },
  );

  test('tinted panel captions stay readable across themes', () {
    for (final p in [
      SvoiColors.expressiveDark,
      ...AppAppearance.values.map(SvoiColors.forAppearance),
    ]) {
      for (final fill in [PanelFill.mint, PanelFill.theme]) {
        for (final active in [true, false]) {
          final fg = fill.caption(p, active: active).computeLuminance();
          final bg = fill.surface(p, active: active).computeLuminance();
          final ratio = (fg + .05) / (bg + .05);
          expect(ratio > 1 ? ratio : 1 / ratio, greaterThanOrEqualTo(4.5));
        }
      }
    }
  });

  testWidgets(
    'the active host and dial share a tint independently of the HTTPS check',
    (tester) async {
      final c = await workspace(tester);
      final context = tester.element(find.byType(SvoiShell));
      final store = AppearanceScope.of(context)!;
      final p = appColors(context);
      final server = c.selected.value;
      final other = c.servers.value.firstWhere((s) => s.id != server).id;
      Color? rowColor(String id) => tester
          .widget<Material>(
            find
                .ancestor(
                  of: find.byKey(ValueKey('select-server-$id')).first,
                  matching: find.byType(Material),
                )
                .first,
          )
          .color;
      void expectPanels(PanelFill fill, {bool active = true}) {
        for (final key in ['vpn-dial-panel', 'vpn-server-panel']) {
          final material = tester.widget<Material>(find.byKey(ValueKey(key)));
          expect(material.color, fill.surface(p, active: active), reason: key);
        }
        final dial = tester.widget<ConnectionDial>(find.byType(ConnectionDial));
        expect(dial.activeTone, active ? fill.tone(p) : p.accent);
        if (active && fill != PanelFill.none) {
          expect(rowColor(server), fill.surface(p));
        }
      }

      expectPanels(PanelFill.mint, active: false);
      expect(rowColor(server), isNot(PanelFill.mint.surface(p)));
      final running = {
        ...c.connection.value,
        'state': 'running',
        'checked': false,
        'serverId': server,
        'mode': c.mode.value,
        'routing': c.preferences.value['routing'],
        'directDomains': c.preferences.value['directDomains'],
        'startedAt': DateTime.now().toIso8601String(),
      };
      c.connection.value = running;
      c.checking.value = true;
      await tester.pumpAndSettle();
      expectPanels(PanelFill.mint);
      expect(find.text('Проверяем интернет…'), findsOneWidget);
      c.checking.value = false;
      c.connection.value = {...running, 'error': 'timeout'};
      await tester.pumpAndSettle();
      expectPanels(PanelFill.mint);
      expect(find.text('VPN включён'), findsOneWidget);
      expect(find.text('Подключён'), findsNothing);
      expect(find.text('Интернет не подтверждён'), findsOneWidget);
      (c.api as ConnectionBackend).state = Map.from(running);
      await tester.tap(find.byKey(const ValueKey('vpn-retry-check')));
      await tester.pumpAndSettle();
      expectPanels(PanelFill.mint);
      expect(find.text('Подключён'), findsOneWidget);
      expect(find.text('Интернет не подтверждён'), findsNothing);
      c.connectionIssue.value = 'timeout';
      await tester.pumpAndSettle();
      expectPanels(PanelFill.mint);
      expect(find.text('Интернет не подтверждён'), findsOneWidget);
      c.connectionIssue.value = 'Ошибка профиля';
      c.selected.value = other;
      await tester.pumpAndSettle();
      expectPanels(PanelFill.mint, active: false);
      expect(rowColor(server), PanelFill.mint.surface(p));
      expect(rowColor(other), isNot(PanelFill.mint.surface(p)));
      expect(
        find.textContaining('Новый профиль не запустился'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('vpn-retry-check')), findsNothing);
      c.connectionIssue.value = '';
      c.selected.value = server;
      for (final fill in PanelFill.values) {
        await store.selectPanelFill(fill);
        await tester.pumpAndSettle();
        expectPanels(fill);
      }
      c.connection.value = {...running, 'state': 'error'};
      await tester.pumpAndSettle();
      expectPanels(PanelFill.none, active: false);
      await store.selectPanelFill(PanelFill.mint);
      await tester.pumpAndSettle();
      expectPanels(PanelFill.mint, active: false);
      expect(rowColor(server), isNot(PanelFill.mint.surface(p)));
      await tester.pumpWidget(const SizedBox.shrink());
      await c.close();
    },
  );

  testWidgets(
    'the sweep stops on completion, in the background and with reduced motion',
    (tester) async {
      final store = AppearanceStore();
      await store.selectExpressive(true);
      Future<void> show({
        bool busy = true,
        bool visible = true,
        bool reduced = false,
      }) => tester.pumpWidget(
        AppearanceScope(
          store: store,
          child: MaterialApp(
            theme: svoiTheme(expressive: true),
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: Scaffold(
                body: ConnectionDial(
                  busy: busy,
                  running: !busy,
                  verified: !busy,
                  foreground: visible,
                  busyLabel: 'Подключаемся…',
                  hint: 'VPN',
                  onPressed: busy ? null : () {},
                ),
              ),
            ),
          ),
        ),
      );
      final sweep = find.byKey(const ValueKey('vpn-connection-sweep'));
      double turns() => tester.widget<RotationTransition>(sweep).turns.value;
      await show();
      expect(find.text('Подключаемся…'), findsOneWidget);
      final first = turns();
      await tester.pump(const Duration(milliseconds: 220));
      expect(turns(), isNot(first));
      await show(visible: false);
      final paused = turns();
      await tester.pump(const Duration(milliseconds: 220));
      expect(turns(), paused);
      await show(reduced: true);
      await tester.pumpAndSettle();
      expect(turns(), paused);
      await show();
      await tester.pump(const Duration(milliseconds: 220));
      expect(turns(), isNot(paused));
      await show(busy: false);
      await tester.pumpAndSettle();
      expect(sweep, findsNothing);
      expect(find.text('Подключён'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      store.dispose();
    },
  );

  testWidgets('zapret cards align and strategy follows service state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final c = SvoiController(FeatureBackend());
    await c.initialize();
    final store = AppearanceStore();
    await store.selectExpressive(true);
    await tester.pumpWidget(
      AppearanceScope(
        store: store,
        child: MaterialApp(
          theme: svoiTheme(expressive: true),
          home: Scaffold(body: ZapretPage(c: c)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final p = appColors(tester.element(find.byType(ZapretPage)));
    Finder surface(String label) => find
        .ancestor(of: find.text(label), matching: find.byType(Material))
        .first;
    void expectCards(bool running, PanelFill fill) {
      final strategy = surface(
        running ? 'Активная стратегия' : 'Стратегия обхода',
      );
      final updates = surface('Установка и обновления');
      expect(
        tester.widget<Material>(strategy).color,
        fill.surface(p, active: running),
      );
      expect(tester.getSize(strategy).height, tester.getSize(updates).height);
    }

    expectCards(false, PanelFill.mint);
    await tester.tap(find.byKey(const ValueKey('zapret-power')));
    await tester.pumpAndSettle();
    expectCards(true, PanelFill.mint);
    await store.selectPanelFill(PanelFill.none);
    await tester.pumpAndSettle();
    expectCards(true, PanelFill.none);
    await tester.pumpWidget(const SizedBox.shrink());
    await c.close();
    store.dispose();
  });
}
