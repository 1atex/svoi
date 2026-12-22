import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svoi_flutter/controller.dart';
import 'package:svoi_flutter/main.dart';

import 'network_tools_test.dart' show NetworkBackend;

void main() {
  testWidgets('resizing tools preserves the active check and the input', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = SvoiController(NetworkBackend());
    await controller.initialize();
    await tester.pumpWidget(
      MaterialApp(
        theme: svoiTheme(),
        home: Scaffold(body: NetworkToolsPage(c: controller)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Проверить сайт'));
    await tester.pumpAndSettle();
    final input = find.byKey(const ValueKey('site-url'));
    await tester.enterText(input, 'https://example.com');
    for (final size in [const Size(800, 600), const Size(1100, 740)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(input.hitTestable(), findsOneWidget);
      expect(
        tester.widget<TextField>(input).controller!.text,
        'https://example.com',
      );
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await controller.close();
  }, skip: !Platform.isWindows);

  testWidgets('settings open scenarios and DNS directly at minimum size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = SvoiController(NetworkBackend());
    await controller.initialize();
    await tester.pumpWidget(
      MaterialApp(
        theme: svoiTheme(),
        home: Scaffold(body: PreferencesPage(c: controller)),
      ),
    );
    await tester.pumpAndSettle();
    for (final entry in {
      'Сценарии': 'Сохранить текущие настройки',
      'Сетевые инструменты': 'Сравнить DNS',
    }.entries) {
      final tile = find.byKey(ValueKey('settings-section-${entry.key}'));
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      expect(find.text(entry.value).hitTestable(), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('settings-back')));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsDetailPage), findsNothing);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await controller.close();
  }, skip: !Platform.isWindows);
}
