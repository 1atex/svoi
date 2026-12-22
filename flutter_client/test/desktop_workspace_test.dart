import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svoi_flutter/controller.dart';
import 'package:svoi_flutter/main.dart';

import 'connection_ui_test.dart' show ConnectionBackend;

void main() {
  testWidgets('keyboard search and filters survive a layout change', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = SvoiController(ConnectionBackend());
    await c.initialize();
    await tester.pumpWidget(
      MaterialApp(
        theme: svoiTheme(),
        home: SvoiShell(controller: c),
      ),
    );
    await tester.pumpAndSettle();
    final shortcut = Platform.isMacOS
        ? LogicalKeyboardKey.metaLeft
        : LogicalKeyboardKey.controlLeft;
    await tester.sendKeyDownEvent(shortcut);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(shortcut);
    await tester.pumpAndSettle();
    final search = find.byKey(const ValueKey('desktop-server-search'));
    final field = find.descendant(
      of: search,
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
    await tester.enterText(search, '1000');
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(800, 600);
    await tester.pumpAndSettle();
    expect(find.text('1 из 1000 серверов'), findsOneWidget);
    expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('1000 серверов'), findsOneWidget);
    await tester.tap(find.text('По задержке'));
    await tester.pumpAndSettle();
    final list = find.byKey(const PageStorageKey('desktop-library'));
    final scroll = find
        .descendant(of: list, matching: find.byType(Scrollable))
        .first;
    final position = tester.state<ScrollableState>(scroll).position;
    position.jumpTo(500);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1080, 760);
    await tester.pumpAndSettle();
    expect(tester.state<ScrollableState>(scroll).position.pixels, 500);
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'По задержке'))
          .selected,
      isTrue,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await c.close();
  });

  testWidgets(
    'large dial connects, disconnects after failed check and locks while stopping',
    (tester) async {
      tester.view.physicalSize = const Size(900, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final backend = ConnectionBackend();
      final c = SvoiController(backend);
      await c.initialize();
      c.mode.value = 'tun';
      await tester.pumpWidget(
        MaterialApp(
          theme: svoiTheme(),
          home: SvoiShell(controller: c),
        ),
      );
      await tester.pumpAndSettle();
      final power = find.byKey(const ValueKey('connection-power'));
      expect(tester.getSize(power).width, greaterThanOrEqualTo(120));
      expect(find.byType(CorePicker).hitTestable(), findsNothing);
      await tester.tap(find.text('Параметры подключения'));
      await tester.pumpAndSettle();
      expect(find.byType(CorePicker), findsOneWidget);
      await tester.tap(power);
      await tester.pumpAndSettle();
      expect(backend.state['state'], 'running');
      c.connection.value = {...c.connection.value, 'error': 'timeout'};
      await tester.pumpAndSettle();
      expect(tester.widget<TextButton>(power).onPressed, isNotNull);
      await tester.tap(power);
      await tester.pumpAndSettle();
      expect(backend.state['state'], 'stopped');
      c.connection.value = {'available': true, 'state': 'stopping'};
      await tester.pump();
      expect(tester.widget<TextButton>(power).onPressed, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await c.close();
    },
  );

  testWidgets(
    'compact connection switches on selection and keeps disconnect available',
    (tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final backend = ConnectionBackend();
      final c = SvoiController(backend);
      await c.initialize();
      c.mode.value = 'tun';
      await c.toggleConnection();
      await tester.pumpWidget(
        MaterialApp(
          theme: svoiTheme(),
          home: SvoiShell(controller: c),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('desktop-server-search')),
        '1000',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('select-server-999')));
      await tester.pumpAndSettle();
      expect(backend.state['serverId'], '999');
      expect(find.text('Переключиться'), findsNothing);
      await tester.tap(find.text('Отключить VPN'));
      await tester.pumpAndSettle();
      expect(backend.state['state'], 'stopped');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await c.close();
    },
  );

  testWidgets('subscription collapse and search preserve access to results', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = SvoiController(ConnectionBackend());
    await c.initialize();
    await tester.pumpWidget(
      MaterialApp(
        theme: svoiTheme(),
        home: SvoiShell(controller: c),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Демонстрационная подписка'));
    await tester.pumpAndSettle();
    expect(find.byType(DesktopServerRow), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('desktop-server-search')),
      '1000',
    );
    await tester.pumpAndSettle();
    expect(find.byType(DesktopServerRow), findsOneWidget);
    expect(find.text('1 из 1000 серверов'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('connection-power')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await c.close();
  });

  testWidgets('large text and connection errors keep actions reachable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = SvoiController(ConnectionBackend());
    await c.initialize();
    c.connection.value = {
      'available': true,
      'state': 'running',
      'serverId': c.selected.value,
      'error': 'timeout',
    };
    c.mode.value = 'tun';
    await tester.pumpWidget(
      MaterialApp(
        theme: svoiTheme(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: SvoiShell(controller: c),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Отключить VPN').hitTestable(), findsOneWidget);
    expect(find.text('Что делать').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Что делать'));
    await tester.pumpAndSettle();
    expect(find.textContaining('VPN остаётся включён'), findsOneWidget);
    await tester.tap(find.text('Закрыть').last);
    await tester.pumpAndSettle();
    expect(find.text('Добавить подписку').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await c.close();
  });
}
