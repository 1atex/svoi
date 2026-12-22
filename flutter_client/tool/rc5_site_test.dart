import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svoi_flutter/controller.dart';
import 'package:svoi_flutter/main.dart';

import '../test/connection_ui_test.dart' show ConnectionBackend;

void main() {
  testWidgets('render desktop gallery for the site and README', (tester) async {
    await tester.runAsync(() async {
      final fonts = '${Platform.environment['WINDIR'] ?? 'C:/Windows'}/Fonts';
      for (final family in ['Segoe UI', 'Roboto', 'Ahem']) {
        await (FontLoader(family)..addFont(
              File('$fonts/segoeui.ttf')
                  .readAsBytes()
                  .then(ByteData.sublistView),
            ))
            .load();
      }
      for (final entry in {
        'packages/lucide_icons_flutter/Lucide':
            'packages/lucide_icons_flutter/assets/lucide.ttf',
        'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
      }.entries) {
        await (FontLoader(
          entry.key,
        )..addFont(rootBundle.load(entry.value))).load();
      }
      await Directory('../.ui-preview/rc5-site').create(recursive: true);
    });
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final backend = ConnectionBackend();
    backend.group['servers'] = (backend.group['servers'] as List)
        .take(12)
        .toList();
    backend.group['subscriptions'][0]['name'] = 'Личная подписка';
    backend.group['subscriptions'][0]['count'] = 12;
    backend.group['subscriptions'][0]['remote'] = true;
    backend.group['subscriptions'][0]['metadata'] = {
      'total': 107374182400,
      'download': 38225208934,
    };
    const names = [
      'FI Финляндия',
      'NL Нидерланды',
      'DE Германия',
      'FR Франция',
      'AT Австрия',
      'SE Швеция',
      'CH Швейцария',
      'UK Великобритания',
      'ES Испания',
      'IT Италия',
      'PL Польша',
      'NO Норвегия',
    ];
    for (var i = 0; i < names.length; i++) {
      backend.group['servers'][i]['name'] = names[i];
    }
    final c = SvoiController(backend);
    await c.initialize();
    c.connection.value = {...c.connection.value, 'elevated': true};
    final store = AppearanceStore();
    await store.selectExpressive(true);
    c.mode.value = 'tun';
    final key = GlobalKey();
    Widget app() => RepaintBoundary(
      key: key,
      child: AppearanceScope(
        store: store,
        child: ValueListenableBuilder(
          valueListenable: store,
          builder: (context, value, _) => MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: svoiTheme(
              expressive: true,
              palette: SvoiColors.forAppearance(value),
            ),
            home: SvoiShell(controller: c),
          ),
        ),
      ),
    );
    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final picture =
            await (key.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        final data = await picture.toByteData(format: ui.ImageByteFormat.png);
        await File('../.ui-preview/rc5-site/$name.png')
            .writeAsBytes(data!.buffer.asUint8List());
        picture.dispose();
      });
    }

    tester.view.physicalSize = const Size(1200, 820);
    await tester.pumpWidget(app());
    await tester.runAsync(
      () => precacheImage(
        const AssetImage('assets/svoi-mark.png'),
        key.currentContext!,
      ),
    );
    await tester.runAsync(
      () => precacheImage(
        ResizeImage.resizeIfNeeded(
          384,
          384,
          const AssetImage('assets/themes/pumpkin-power.png'),
        ),
        key.currentContext!,
      ),
    );
    for (final choice in [
      AppAppearance.dark,
      AppAppearance.light,
      AppAppearance.ocean,
      AppAppearance.emerald,
      AppAppearance.rose,
      AppAppearance.mono,
      AppAppearance.halloween,
    ]) {
      await store.select(choice);
      await capture('${choice.name}-connection');
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await c.close();
    store.dispose();
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
