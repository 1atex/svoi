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
    if (path.startsWith('library/xray')) {
      return {
        'revision': 'abc',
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
  for (final width in [400.0, 980.0]) {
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
      expect(api.probed, ['Finland', 'Germany']);
      expect(find.text('42 мс'), findsOneWidget);
      expect(find.text('Ответили 1 / 2'), findsOneWidget);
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
