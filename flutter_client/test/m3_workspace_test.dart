import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svoi_flutter/controller.dart';
import 'package:svoi_flutter/main.dart';

import 'expressive_polish_test.dart' show workspace;

void main() {
  testWidgets('filter matches protocols in a profile and clears on refresh', (
    tester,
  ) async {
    final c = await workspace(tester);
    final selected = c.selected.value;
    final first = c.servers.value.first;
    final single = ServerEntry({...c.servers.value[1].json, 'protocol': 'hy2'});
    final group = ServerEntry({
      ...c.servers.value[2].json,
      'fullProfile': true,
      'protocols': ['VLESS', 'hysteria2', 'hy2'],
      'nodeCount': 3,
    });
    c.servers.value = [first, single, group];
    await tester.pumpAndSettle();
    final picker = find.byKey(const ValueKey('protocol-picker'));
    await tester.tap(picker);
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<String>, 'Hysteria2'),
    );
    await tester.pumpAndSettle();
    for (final s in [single, group]) {
      expect(find.byKey(ValueKey('select-server-${s.id}')), findsOneWidget);
    }
    expect(find.byKey(ValueKey('select-server-${first.id}')), findsNothing);
    expect(c.selected.value, selected);
    await tester.tap(find.widgetWithText(FilterChip, 'Избранные'));
    await tester.pumpAndSettle();
    expect(find.text('Серверы не найдены'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Избранные'));
    await tester.pumpAndSettle();
    c.servers.value = [first];
    await tester.pumpAndSettle();
    expect(picker, findsNothing);
    expect(find.byKey(ValueKey('select-server-${first.id}')), findsOneWidget);
    expect(c.connection.value['state'], 'stopped');
    await tester.pumpWidget(const SizedBox.shrink());
    await c.close();
  });

  testWidgets('clipboard shortcut reads once on request and waits for review', (
    tester,
  ) async {
    final c = await workspace(tester);
    final messenger = tester.binding.defaultBinaryMessenger;
    var reads = 0;
    const url = 'https://example.test/preview';
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        reads++;
        return {'text': url};
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.tap(find.byKey(const ValueKey('import-shortcuts')));
    await tester.pumpAndSettle();
    expect(reads, 0);
    await tester.tap(find.text('Вставить из буфера'));
    await tester.pumpAndSettle();
    expect(reads, 1);
    expect(find.byType(SubscriptionImportDialog), findsOneWidget);
    expect(find.text(url), findsOneWidget);
    expect(c.subscriptions.value, hasLength(1));
    expect(c.servers.value, hasLength(1000));
    await tester.pumpWidget(const SizedBox.shrink());
    await c.close();
  });

  testWidgets('large type and compact tools still allow changing protocol', (
    tester,
  ) async {
    final c = await workspace(tester, size: const Size(800, 600), scale: 1.5);
    c.servers.value = [
      c.servers.value.first,
      ServerEntry({...c.servers.value[1].json, 'protocol': 'ss'}),
    ];
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('protocol-picker')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(CheckedPopupMenuItem<String>, 'Shadowsocks'),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('select-server-0')), findsNothing);
    expect(find.byKey(const ValueKey('select-server-1')), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await c.close();
  });

  test('expressive controls keep contrast in each palette', () {
    double contrast(Color a, Color b) {
      final v = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (v.last + .05) / (v.first + .05);
    }

    for (final p in [
      SvoiColors.expressiveDark,
      ...AppAppearance.values.map(SvoiColors.forAppearance),
    ]) {
      for (final (fg, bg) in [
        (p.muted, p.surface),
        (p.ink, p.raised),
        (p.secondaryAccent, p.secondaryContainer),
        (p.onAccent, p.secondaryAccent),
        (p.accent, p.tonalSurface),
        (p.muted, Color.lerp(p.canvas, p.surface, .65)!),
      ]) {
        expect(
          contrast(fg, bg),
          greaterThanOrEqualTo(4.5),
          reason: '$fg on $bg',
        );
      }
    }
  });

  testWidgets(
    'subscription details stay accessible without expanding the server list',
    (tester) async {
      var opens = 0, toggles = 0;
      final store = AppearanceStore();
      await store.selectExpressive(true);
      addTearDown(store.dispose);
      await tester.pumpWidget(
        AppearanceScope(
          store: store,
          child: MaterialApp(
            theme: svoiTheme(expressive: true),
            home: Scaffold(
              body: SubscriptionHeader(
                name: 'Длинное имя подписки для проверки свёрнутого списка',
                source: const {
                  'id': 'example',
                  'metadata': {
                    'announcement': 'Плановые работы',
                    'updateHours': 3,
                    'download': 1024,
                    'total': 0,
                    'expire': 0,
                  },
                },
                count: 5,
                collapsed: true,
                onToggle: () => toggles++,
                onDetails: () => opens++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1.0 КиБ / ∞'), findsOneWidget);
      expect(find.text('Без даты окончания'), findsOneWidget);
      expect(find.text('Плановые работы'), findsNothing);
      await tester.tap(find.byTooltip('Сообщение провайдера: Плановые работы'));
      await tester.pumpAndSettle();
      expect(opens, 1);
      expect(toggles, 0);
      expect(tester.takeException(), isNull);
    },
  );
}
