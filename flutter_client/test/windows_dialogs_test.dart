import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svoi_flutter/main.dart';

import 'expressive_polish_test.dart' show workspace;

void main() {
  for (final scale in [1.0, 1.2]) {
    testWidgets('split import surfaces align at $scale', (tester) async {
      final c = await workspace(tester, scale: scale);
      for (final disabled in [false, true]) {
        c.busy.value = disabled;
        await tester.pumpAndSettle();
        Rect surface(String key, Type type) => tester.getRect(
          find
              .descendant(
                of: find.byKey(ValueKey(key)),
                matching: find.byType(type),
              )
              .first,
        );
        final main = surface('import-main', Material);
        final dropdown = surface('import-shortcuts', Ink);
        expect(main.height, 46);
        expect(main.top, dropdown.top);
        expect(main.bottom, dropdown.bottom);
        expect(dropdown.left - main.right, 3);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await c.close();
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
  }

  testWidgets(
    'subscription overview keeps its actions visible while scrolling',
    (tester) async {
      final c = await workspace(tester, size: const Size(800, 600), scale: 1.5);
      c.preferences.value = {...c.preferences.value, 'devMode': true};
      final context = tester.element(find.byType(SvoiShell));
      final source = {
        ...c.subscriptions.value.first,
        'name': 'Домашняя сеть',
        'remote': true,
        'host': 'example.com',
        'metadata': {
          'title': 'Домашняя сеть',
          'total': 1024,
          'download': 512,
          'expire': 0,
          'updateHours': 1,
          'announcement': List.filled(30, 'Информация').join(' '),
          'hints': {'ping-type': 'proxy'},
        },
        'report': {
          'warnings': ['Проверьте обновление'],
        },
      };
      editSource(context, c, source);
      await tester.pumpAndSettle();
      expect(find.text('Домашняя сеть'), findsOneWidget);
      expect(find.text('Каждый час'), findsOneWidget);
      expect(find.text('Осталось 512 Б'), findsOneWidget);
      final edit = find.text('Изменить');
      final initial = tester.getRect(edit);
      await tester.scrollUntilVisible(
        find.text('Проверьте обновление'),
        160,
        scrollable: find
            .descendant(
              of: find.descendant(
                of: find.byType(Dialog),
                matching: find.byType(ListView),
              ),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Проверьте обновление').hitTestable(), findsOneWidget);
      expect(tester.getRect(edit), initial);
      expect(edit.hitTestable(), findsOneWidget);
      expect(find.text('Сохранить оригинал').hitTestable(), findsOneWidget);
      expect(find.text('Удалить').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      c.group.value = {...c.group.value, 'owner': false};
      editSource(context, c, source);
      await tester.pumpAndSettle();
      expect(edit, findsNothing);
      expect(find.text('Удалить'), findsNothing);
      expect(find.text('Сохранить оригинал'), findsNothing);
      expect(find.text('Xray Connect'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await c.close();
    },
  );
}
