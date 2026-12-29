import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svoi_flutter/backend.dart';
import 'package:svoi_flutter/controller.dart';
import 'package:svoi_flutter/demo.dart';
import 'package:svoi_flutter/main.dart';

class LibraryBackend extends DemoBackend {
  final probed = <String>[];
  bool resolve = false;
  @override
  Future<Map<String, dynamic>> request(
    String path, {
    String method = 'GET',
    Object? body,
    RequestCancellation? cancellation,
  }) async {
    if (path.startsWith('library/infra')) {
      final entries = <Map<String, dynamic>>[
        for (var i = 0; i < 8; i++)
          {
            'core': ['xray', 'sing-box', 'mihomo'][i % 3],
            'host': [
              'ams.example.com',
              'hel.example.com',
              '192.0.2.78',
              'ber.example.com',
            ][i % 4],
            'port': i < 6 ? 443 : 8443,
            'protocol': i < 4
                ? 'vless'
                : i < 6
                ? 'hysteria2'
                : 'trojan',
            'network': i < 4
                ? 'tcp'
                : i < 6
                ? 'quic'
                : 'ws',
            'security': i < 4 ? 'reality' : 'tls',
            if (i < 4) 'sni': 'edge.example.com',
            'count': 1,
          },
      ];
      return {
        'current': entries,
        'previous': entries.skip(1).toList(),
        'stale': [],
      };
    }
    if (path.startsWith('library/xray')) {
      return {
        'revision': 'abc',
        'links': ['Finland'],
        'nodes': [
          for (final n in ['Finland', 'Germany'])
            {
              'id': n,
              'name': n,
              'protocol': 'vless',
              'address': 'example.com',
              'port': 443,
            },
        ],
      };
    }
    if (path.startsWith('library/probe')) {
      final node = Uri.parse(path).queryParameters['node']!;
      probed.add(node);
      if (node == 'Germany') throw ApiException('offline', 502);
      return {'latency': 42};
    }
    if (path.startsWith('library/history')) {
      if (method == 'PUT') {
        resolve = (body as Map)['resolve'] as bool;
      }
      return {
        'resolve': resolve,
        'entries': [
          {
            'ip': '192.0.2.1',
            'host': 'example.com',
            'first': '2026-01-01T10:00:00Z',
            'last': '2026-01-02T10:00:00Z',
            'seen': 2,
          },
        ],
      };
    }
    return super.request(
      path,
      method: method,
      body: body,
      cancellation: cancellation,
    );
  }
}

void main() {
  testWidgets('import options apply to links and JSON', (tester) async {
    Map<String, String>? result;
    await tester.pumpWidget(
      MaterialApp(
        theme: svoiTheme(),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showDialog<Map<String, String>>(
                  context: context,
                  builder: (_) => const SubscriptionImportDialog(),
                );
              },
              child: const Text('Open import'),
            ),
          ),
        ),
      ),
    );
    for (final input in [
      'vless://test@example.org:443',
      'https://example.org/demo',
      '{"outbounds":[]}',
    ]) {
      await tester.tap(find.text('Open import'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('import-input-0')),
        input,
      );
      await tester.pumpAndSettle();
      for (final name in [
        'Параметры импорта',
        'Только узлы Xray',
        'Сохранить названия узлов Xray',
        'Данные провайдера',
        'VLESS',
        'Добавить',
      ]) {
        await tester.ensureVisible(find.text(name));
        await tester.pumpAndSettle();
        await tester.tap(find.text(name));
        await tester.pumpAndSettle();
      }
      expect(result?['content'], input);
      expect(result?['options'], contains('"protocols":["vless"]'));
      expect(result?['options'], contains('"omitNames":true'));
      expect(result?['options'], contains('"omitMetadata":true'));
      expect(tester.takeException(), isNull);
    }
  });

  for (final width in [400.0, 980.0]) {
    testWidgets('infra filters and export at $width', (tester) async {
      tester.view.physicalSize = Size(width, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final c = SvoiController(LibraryBackend());
      c.preferences.value = {'devMode': true};
      await tester.pumpWidget(
        MaterialApp(
          theme: svoiTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => editSource(context, c, {
                  'id': 'one',
                  'name': 'Example',
                  'remote': true,
                }, inspect: true),
                child: const Text('Inspect'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Inspect'));
      await tester.pumpAndSettle();
      expect(find.text('Строк · 8'), findsOneWidget);
      await tester.ensureVisible(find.text('Изменения · 1'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Изменения · 1'));
      await tester.pumpAndSettle();
      expect(find.text('Строк · 1'), findsOneWidget);
      await tester.ensureVisible(find.text('Xray Connect'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xray Connect'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Экспорт'));
      await tester.pumpAndSettle();
      expect(find.text('Сохранить · 2'), findsOneWidget);
      await tester.tap(find.text('Ссылки'));
      await tester.pumpAndSettle();
      expect(find.text('Сохранить · 1'), findsOneWidget);
      expect(find.textContaining('Только в JSON'), findsOneWidget);
      await tester.ensureVisible(find.text('Выбрать узлы'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Выбрать узлы'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Снять выбор'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Снять выбор'));
      await tester.pumpAndSettle();
      expect(find.text('Сохранить · 0'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await c.close();
    });
    testWidgets('subscription tools check the entire snapshot at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = LibraryBackend();
      final c = SvoiController(api);
      await tester.pumpWidget(
        MaterialApp(
          theme: svoiTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => editSource(context, c, {
                  'id': 'one',
                  'name': 'Example',
                  'remote': true,
                }),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xray Connect'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).hitTestable().first,
        'Finland',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Проверить все'));
      await tester.pumpAndSettle();
      expect(api.probed, ['Finland', 'Germany', 'Germany']);
      expect(find.text('42 мс'), findsOneWidget);
      expect(find.text('Ответили 1 / 2'), findsOneWidget);
      await tester.enterText(find.byType(TextField).hitTestable().first, '');
      await tester.pumpAndSettle();
      expect(find.text('Germany'), findsOneWidget);
      await tester.tap(find.byTooltip('Только с ответом'));
      await tester.pumpAndSettle();
      expect(find.text('Germany'), findsNothing);
      expect(find.text('Finland'), findsOneWidget);
      await tester.tap(find.byTooltip('Показать все узлы'));
      await tester.pumpAndSettle();
      expect(find.text('Germany'), findsOneWidget);
      await tester.ensureVisible(find.text('История IP'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('История IP'));
      await tester.pumpAndSettle();
      expect(find.text('192.0.2.1'), findsOneWidget);
      await tester.tap(find.text('Сохранять IP доменных имён'));
      await tester.pumpAndSettle();
      expect(api.resolve, isTrue);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await c.close();
    });
  }
}
