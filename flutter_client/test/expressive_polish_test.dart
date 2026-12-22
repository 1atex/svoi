import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svoi_flutter/controller.dart';
import 'package:svoi_flutter/main.dart';

import 'connection_ui_test.dart' show ConnectionBackend;

Future<SvoiController> workspace(
  WidgetTester tester, {
  Size size = const Size(1080, 760),
  double scale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final c = SvoiController(ConnectionBackend());
  await c.initialize();
  c.mode.value = 'tun';
  final store = AppearanceStore();
  await store.selectExpressive(true);
  await tester.pumpWidget(
    AppearanceScope(
      store: store,
      child: MaterialApp(
        theme: svoiTheme(expressive: true),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: SvoiShell(controller: c),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return c;
}

void main() {
  test('Russian server totals handle teens and compound numbers', () {
    expect(serverCount(0), '0 серверов');
    expect(serverCount(11), '11 серверов');
    expect(serverCount(21), '21 сервер');
    expect(serverCount(102), '102 сервера');
    expect(serverCount(114), '114 серверов');
  });

  testWidgets(
    'favorites do not change the selection or the manual fold state',
    (tester) async {
      final c = await workspace(tester);
      final selected = c.selected.value;
      final favorite = find.byKey(const ValueKey('favorite-1'));
      await tester.tap(favorite);
      await tester.pumpAndSettle();
      expect(c.favorites.value, contains('1'));
      expect(c.selected.value, selected);
      expect(c.connection.value['state'], 'stopped');
      await tester.tap(find.text('Демонстрационная подписка'));
      await tester.pumpAndSettle();
      expect(favorite, findsNothing);
      await tester.tap(find.widgetWithText(FilterChip, 'Избранные'));
      await tester.pumpAndSettle();
      expect(favorite, findsOneWidget);
      await tester.tap(favorite);
      await tester.pumpAndSettle();
      expect(c.favorites.value, isEmpty);
      await tester.tap(find.text('Сбросить фильтры'));
      await tester.pumpAndSettle();
      expect(favorite, findsNothing);
      await tester.tap(find.text('Демонстрационная подписка'));
      await tester.pumpAndSettle();
      expect(favorite, findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await c.close();
    },
  );

  testWidgets(
    'diagnostics switch from the selected profile to the active one',
    (tester) async {
      final c = await workspace(tester);
      await tester.tap(find.text('Диагностика'));
      await tester.pumpAndSettle();
      expect(find.text('Выбранный сервер'), findsOneWidget);
      expect(find.text('Все приложения'), findsOneWidget);
      expect(find.text('Повторить проверку'), findsNothing);
      c.connection.value = {
        'state': 'running',
        'available': true,
        'mode': 'system',
        'core': 'mihomo',
        'serverName': 'Активный узел',
        'socksPort': 1080,
      };
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Системный прокси'), findsOneWidget);
      expect(find.text('Активный узел'), findsOneWidget);
      expect(find.text('127.0.0.1:1080'), findsOneWidget);
      expect(find.textContaining('127.0.0.1:null'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await c.close();
    },
  );

  testWidgets(
    'settings search understands aliases and escape clears the query',
    (tester) async {
      final c = await workspace(tester);
      await tester.tap(find.byKey(const ValueKey('desktop-tab-5')));
      await tester.pumpAndSettle();
      final input = find.byKey(const ValueKey('settings-search'));
      await tester.enterText(input, 'пинг');
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('settings-section-Проверка задержки')),
        findsOneWidget,
      );
      final appearance = find.byKey(
        const ValueKey('settings-section-Оформление'),
      );
      expect(appearance, findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(appearance, findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await c.close();
    },
  );

  testWidgets('scroll and expansion survive leaving the connection tab', (
    tester,
  ) async {
    final c = await workspace(tester, size: const Size(920, 640));
    await tester.tap(find.text('Параметры подключения'));
    await tester.pumpAndSettle();
    final pane = find.byKey(const PageStorageKey('connection-preview-pane'));
    await tester.drag(pane, const Offset(0, -270));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('desktop-tab-5')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-section-Оформление')));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('desktop-tab-0')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(CorePicker), findsOneWidget);
    expect(
      tester.widget<SingleChildScrollView>(pane).controller!.offset,
      greaterThan(0),
    );
    await tester.ensureVisible(find.text('Параметры подключения'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Параметры подключения'));
    await tester.pumpAndSettle();
    expect(find.byType(CorePicker), findsNothing);
    expect(tester.widget<SingleChildScrollView>(pane).controller!.offset, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    await c.close();
  });

  testWidgets('editing request fields keeps invalid addresses in the dialog', (
    tester,
  ) async {
    Map<String, String>? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: svoiTheme(expressive: true),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await editFields(context, 'Профиль', {
                  'url': 'URL',
                  'familyIp': 'IP',
                }, {});
              },
              child: const Text('Открыть'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Открыть'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, 'https://');
    await tester.enterText(fields.last, '192.0.2.1:8080');
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.text('Введите HTTPS-ссылку на подписку'), findsOneWidget);
    expect(find.text('Введите IPv4 или IPv6 без порта'), findsOneWidget);
    await tester.enterText(fields.first, '  https://example.com/feed  ');
    await tester.enterText(fields.last, '2001:db8::1');
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(result, {
      'url': 'https://example.com/feed',
      'familyIp': '2001:db8::1',
    });
  });
  testWidgets(
    'JSON highlighting preserves punctuation, escaping and indentation',
    (tester) async {
      const data = '{\n  "title": "a\\"b",\n  "tags": [1, 2]\n}';
      final c = SvoiController(ConnectionBackend());
      await tester.pumpWidget(
        MaterialApp(
          theme: svoiTheme(expressive: true),
          home: Scaffold(
            body: ConfigPane(c: c, name: 'profile.json', text: data),
          ),
        ),
      );
      final text = tester.widget<SelectableText>(find.byType(SelectableText));
      expect(text.textSpan?.toPlainText(), data);
      await tester.pumpWidget(const SizedBox.shrink());
      await c.close();
    },
  );

  for (final scale in [1.5, 2.0]) {
    testWidgets('compact library and settings at text scale $scale', (
      tester,
    ) async {
      final c = await workspace(
        tester,
        size: const Size(800, 600),
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const ValueKey('desktop-tab-5')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await c.close();
    });
  }
}
