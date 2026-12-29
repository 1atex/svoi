import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:svoi_flutter/backend.dart';
import 'package:svoi_flutter/controller.dart';
import 'package:svoi_flutter/demo.dart';

class ProbeBackend extends DemoBackend {
  int active = 0, peak = 0, completed = 0;
  @override
  Future<Map<String, dynamic>> request(
    String path, {
    String method = 'GET',
    Object? body,
    RequestCancellation? cancellation,
  }) async {
    if (path.endsWith('/probe')) {
      active++;
      if (active > peak) peak = active;
      await Future<void>.delayed(const Duration(milliseconds: 10));
      active--;
      completed++;
      if (cancellation?.cancelled == true) throw ApiException('cancelled');
      return {'latency': 42};
    }
    if (path == 'connection') return {'available': true, 'state': 'stopped'};
    return super.request(
      path,
      method: method,
      body: body,
      cancellation: cancellation,
    );
  }
}

class BusySlotBackend extends ProbeBackend {
  int tcpAttempts = 0;
  bool reset = false;
  @override
  Future<Map<String, dynamic>> request(
    String path, {
    String method = 'GET',
    Object? body,
    RequestCancellation? cancellation,
  }) async {
    if (path.endsWith('/probe') && !reset) {
      reset = true;
      throw LocalTransportException();
    }
    if (path.endsWith('/tcp')) {
      if (++tcpAttempts == 1) throw ApiException('busy', 429);
      return {'latency': 80};
    }
    return super.request(
      path,
      method: method,
      body: body,
      cancellation: cancellation,
    );
  }
}

class StalledProbeBackend extends ProbeBackend {
  final stalled = <Completer<Map<String, dynamic>>>[];
  final cancellations = <RequestCancellation>[];

  @override
  Future<Map<String, dynamic>> request(
    String path, {
    String method = 'GET',
    Object? body,
    RequestCancellation? cancellation,
  }) {
    if (path.endsWith('/probe') && int.parse(path.split('/')[1]) < 4) {
      final response = Completer<Map<String, dynamic>>();
      stalled.add(response);
      cancellations.add(cancellation!);
      return response.future;
    }
    return super.request(
      path,
      method: method,
      body: body,
      cancellation: cancellation,
    );
  }
}

class DelayedConnectionBackend extends DemoBackend {
  final started = Completer<void>(), checked = Completer<void>();
  Map<String, dynamic> state = {'state': 'stopped', 'available': true};
  @override
  Future<Map<String, dynamic>> request(
    String path, {
    String method = 'GET',
    Object? body,
    RequestCancellation? cancellation,
  }) async {
    if (path == 'connection/start') {
      await started.future;
      state = {
        'state': 'running',
        'available': true,
        ...Map<String, dynamic>.from(body as Map),
      };
    }
    if (path == 'connection/check') {
      await checked.future;
      state = {
        ...state,
        'checked': false,
        'error': 'timeout',
        'checkedAt': DateTime.now().toIso8601String(),
      };
      throw ApiException('timeout', 502);
    }
    if (path == 'connection') return state;
    if (path == 'connection/start') return state;
    return super.request(
      path,
      method: method,
      body: body,
      cancellation: cancellation,
    );
  }
}

class RetryPassBackend extends ProbeBackend {
  final ids = <String>[];
  @override
  Future<Map<String, dynamic>> request(
    String path, {
    String method = 'GET',
    Object? body,
    RequestCancellation? cancellation,
  }) async {
    if (path.endsWith('/probe')) {
      final id = path.split('/')[1];
      final first = !ids.contains(id);
      ids.add(id);
      if (id == '1' && first) throw ApiException('timeout', 504);
      if (id == '2') throw ApiException('unsupported', 422);
      if (id == '3') throw ApiException('not ready', 503);
      if (id == '4') throw ApiException('network', 502);
      if (id == '5' && first) throw ApiException('startup timeout', 408);
      return {
        'latency': 54,
        'firstLatency': 380,
        'secondLatency': 54,
        'connectLatency': 279,
        'reused': true,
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
  test(
    'only network failures get a second pass and each node counts once',
    () async {
      final backend = RetryPassBackend();
      final c = SvoiController(backend);
      await c.initialize();
      await c.probe(c.servers.value.take(6).toList());
      expect(backend.ids.take(6), ['0', '1', '2', '3', '4', '5']);
      expect(backend.ids.skip(6), unorderedEquals(['1', '4', '5']));
      expect(c.probeCounts.value, (6, 6));
      expect(c.probeProgress.value, contains('Ответили 3 из 6'));
      expect(c.probeProgress.value, contains('со второй попытки 2'));
      expect(c.probeProgress.value, contains('ошибка ядра 2'));
      expect(c.probeProgress.value, contains('ошибка GET 1'));
      expect(c.probeProgress.value, isNot(contains('тайм-аут')));
      final recovered = ProbeState.fromJson(c.probes['1']!.value.toJson());
      expect(recovered.retried, true);
      expect(recovered.reused, true);
      expect(recovered.connectLatency, 279);
      expect(recovered.timingDetails.join(' '), contains('380 мс'));
      expect(recovered.latency, 54);
      expect(c.probes['3']!.value.failureKind, 'setup');
      expect(c.probes['4']!.value.error, isNotNull);
      expect(c.probes['0']!.value.retried, false);
      expect(ProbeState.fromJson({'latency': 100}).timingDetails, isEmpty);
      await c.close();
    },
  );
  test('stopping a retry does not schedule another node', () async {
    var running = true;
    final seen = <int>[];
    await runProbeBatch<int>(
      items: [1, 2, 3],
      parallel: 1,
      active: () => running,
      check: (item, retry) async {
        seen.add(item);
        if (retry) running = false;
        return true;
      },
      progress: (_, _, _) {},
    );
    expect(seen, [1, 2, 3, 1]);
  });

  test('startup ends before the independent internet check', () async {
    final api = DelayedConnectionBackend();
    final controller = SvoiController(api);
    await controller.initialize();
    final pending = controller.toggleConnection();
    expect(controller.connectionPhase.value, 'starting');
    api.started.complete();
    await Future<void>.delayed(Duration.zero);
    expect(controller.connectionPhase.value, isEmpty);
    expect(controller.busy.value, false);
    expect(controller.checking.value, true);
    expect(controller.lastUsed.value, controller.selected.value);
    api.checked.complete();
    await pending;
    await Future<void>.delayed(Duration.zero);
    expect(controller.connectionPhase.value, isEmpty);
    expect(controller.connectionIssue.value, 'timeout');
    expect(controller.connection.value['checked'], false);
    expect(controller.busy.value, false);
    await controller.close();
  });

  test(
    'latency beats unmeasured favorites and default order survives restart',
    () async {
      final dir = await Directory.systemTemp.createTemp('svoi-library-test-');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/session.json');
      final c = SvoiController(ProbeBackend(), sessionFile: file);
      await c.initialize();
      await c.toggleFavorite('3');
      c.probes['0']!.value = ProbeState(latency: 70, checkedAt: DateTime.now());
      c.probes['1']!.value = ProbeState(latency: 20, checkedAt: DateTime.now());
      c.probes['2']!.value = ProbeState(
        error: 'timeout',
        checkedAt: DateTime.now(),
      );
      expect(
        c
            .orderedServers(c.servers.value.take(4), latency: true)
            .map((s) => s.id),
        ['1', '0', '3', '2'],
      );
      await c.close();
      final restored = SvoiController(ProbeBackend(), sessionFile: file);
      await restored.initialize();
      expect(restored.favorites.value, {'3'});
      expect(restored.orderedServers(restored.servers.value).first.id, '3');
      await restored.close();
    },
  );

  test(
    'active routing changes require applying, independent of map key order',
    () async {
      final c = SvoiController(ProbeBackend());
      await c.initialize();
      await c.setMode('tun');
      c.connection.value = {
        'state': 'running',
        'mode': 'tun',
        'serverId': c.selected.value,
        'routing': {
          'mode': 'include',
          'processes': ['Chrome.exe'],
        },
      };
      c.preferences.value = {
        'routing': {
          'processes': ['chrome.exe'],
          'mode': 'include',
        },
      };
      expect(c.pendingConnectionChoice, false);
      c.preferences.value = {
        'routing': {'mode': 'all', 'processes': []},
      };
      expect(c.pendingConnectionChoice, true);
      await c.close();
    },
  );
  test('TCP waits for released slots and skips UDP, ranking measurements by method', () async {
    final backend = BusySlotBackend();
    final c = SvoiController(backend);
    await c.initialize();
    final rows = c.servers.value.take(3).toList();
    rows[1] = ServerEntry({...rows[1].json, 'protocol': 'wireguard'});
    rows[2] = ServerEntry({...rows[2].json, 'protocol': 'hysteria2'});
    c.servers.value = rows;
    await c.probe([rows[1]]);
    await c.probe(rows, tcp: true);
    expect(backend.tcpAttempts, 2);
    expect(c.probes[rows[0].id]!.value.tcp, isTrue);
    expect(c.probes[rows[0].id]!.value.latency, 80);
    expect(c.probes[rows[1].id]!.value.tcp, isFalse);
    expect(c.probes[rows[1].id]!.value.latency, 42);
    expect(c.probes[rows[2].id]!.value.checkedAt, isNull);
    expect(c.probeProgress.value, contains('Ответили 1 из 1'));
    expect(c.orderedServers(rows, latency: true).first.id, rows[0].id);
    await c.probe([rows[1]]);
    expect(c.orderedServers(rows, latency: true).first.id, rows[1].id);
    await c.close();
  });
  test('probes use four slots and cancellation stops scheduling', () async {
    final backend = ProbeBackend();
    final controller = SvoiController(backend);
    await controller.initialize();
    await controller.probe(controller.servers.value.take(12).toList());
    expect(backend.peak, 4);
    expect(backend.completed, 12);
    expect(controller.probes['0']!.value.latency, 42);
    final pending = controller.probe(controller.servers.value);
    controller.cancelProbes();
    await pending;
    expect(backend.completed, 16);
    expect(controller.probing.value, false);
    expect(controller.probes.values.any((p) => p.value.busy), false);
    await controller.close();
  });
  testWidgets(
    'stalled probes are cancelled and release the queue after startup allowance and six seconds',
    (tester) async {
      final backend = StalledProbeBackend();
      final c = SvoiController(backend);
      await c.initialize();
      final pending = c.probe(c.servers.value.take(5).toList());
      expect(backend.stalled.length, 4);
      await tester.pump(const Duration(seconds: 11));
      expect(backend.cancellations.every((request) => request.cancelled), true);
      await tester.pump(const Duration(milliseconds: 20));
      await pending;
      expect(c.probing.value, false);
      expect(c.probes['0']!.value.error, contains('Локальный сервис'));
      expect(c.probes['4']!.value.latency, 42);
      for (final response in backend.stalled) {
        response.complete({'latency': 999});
      }
      await tester.pump();
      expect(c.probes['0']!.value.latency, isNull);
      await c.close();
    },
  );
  test('unchanged status does not notify widgets', () async {
    final c = SvoiController(ProbeBackend());
    await c.initialize();
    var notifications = 0;
    c.connection.addListener(() => notifications++);
    await c.poll();
    await c.poll();
    expect(notifications, 0);
    await c.close();
  });
}
