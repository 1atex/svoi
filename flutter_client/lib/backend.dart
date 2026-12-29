import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

Map<String, dynamic> _decodeResponse(List<int> bytes) =>
    jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;

class ApiException implements Exception {
  ApiException(this.message, [this.status = 0]);
  final String message;
  final int status;
  @override
  String toString() => message;
}

class LocalTransportException extends ApiException {
  LocalTransportException() : super('Нет ответа от локального сервиса.');
}

class RequestCancellation {
  bool cancelled = false;
  HttpClientRequest? request;
  void cancel() {
    cancelled = true;
    request?.abort();
  }
}

abstract class Backend {
  String token = '';
  Future<Map<String, dynamic>> request(
    String path, {
    String method = 'GET',
    Object? body,
    RequestCancellation? cancellation,
  });
  Future<void> close();
}

class NativeBackend extends Backend {
  NativeBackend._(
    this._process,
    this.address,
    this.key,
    this._output,
    this._errors,
  );
  final Process? _process;
  Process get process => _process!;
  bool get hosted => _process == null;
  final Uri address;
  final String key;
  final StreamSubscription<String>? _output;
  final StreamSubscription<String>? _errors;
  final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 5);
  bool _closed = false;

  factory NativeBackend._fromReady(
    Map<String, dynamic> result, [
    Process? process,
    StreamSubscription<String>? output,
    StreamSubscription<String>? errors,
  ]) {
    final address = Uri.parse(result['address'] as String);
    if (address.scheme != 'http' ||
        address.host != '127.0.0.1' ||
        (result['key'] as String).isEmpty) {
      throw ApiException('Некорректный адрес локального сервиса.');
    }
    return NativeBackend._(
      process,
      address,
      result['key'] as String,
      output,
      errors,
    );
  }

  static Future<NativeBackend> attach(
    Directory data,
    Future<String?> Function(String) connect,
  ) async {
    await data.create(recursive: true);
    final elapsed = Stopwatch()..start();
    do {
      final line = await connect(data.absolute.path);
      if (line != null && line.isNotEmpty) {
        return NativeBackend._fromReady(
          jsonDecode(line) as Map<String, dynamic>,
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    } while (elapsed.elapsed < const Duration(seconds: 20));
    throw ApiException('Локальный сервис не ответил за 20 секунд.');
  }

  static Future<NativeBackend> launch(
    Directory data, {
    bool startup = false,
  }) async {
    await data.create(recursive: true);
    final directory = File(Platform.resolvedExecutable).parent.path;
    final binary =
        Platform.environment['SVOI_BACKEND'] ??
        '$directory/backend/svoi-backend${Platform.isWindows ? '.exe' : ''}';
    if (!await File(binary).exists()) {
      throw ApiException(
        'Не найден локальный сервис SVOI. Переустановите приложение или распакуйте весь архив.',
      );
    }
    final process = await Process.start(binary, [
      '-native-backend',
      '-desktop-exe',
      Platform.resolvedExecutable,
      if (startup) '-startup',
      '-listen',
      '127.0.0.1:0',
      '-data',
      '${data.path}/groups.json',
    ], workingDirectory: File(binary).parent.path);
    final ready = Completer<Map<String, dynamic>>();
    final output = process.stdout
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen((line) {
          if (ready.isCompleted) return;
          try {
            ready.complete(jsonDecode(line) as Map<String, dynamic>);
          } catch (_) {
            ready.completeError(
              ApiException('Неверный ответ локального сервиса.'),
            );
          }
        });

    final errors = process.stderr.transform(utf8.decoder).listen((_) {});
    unawaited(
      process.exitCode.then((code) {
        if (!ready.isCompleted) {
          ready.completeError(
            ApiException('Локальный сервис завершился при запуске ($code).'),
          );
        }
      }),
    );
    try {
      final result = await ready.future.timeout(const Duration(seconds: 20));
      return NativeBackend._fromReady(result, process, output, errors);
    } catch (_) {
      await process.stdin.close();
      try {
        await process.exitCode.timeout(const Duration(seconds: 5));
      } catch (_) {
        process.kill();
      }
      await output.cancel();
      await errors.cancel();
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> request(
    String path, {
    String method = 'GET',
    Object? body,
    RequestCancellation? cancellation,
  }) async {
    final requestToken = token;
    if (_closed) {
      throw ApiException('Локальный сервис остановлен. Перезапустите SVOI.');
    }
    if (cancellation?.cancelled == true) {
      throw ApiException('Запрос отменён.');
    }
    HttpClientRequest? request;
    try {
      request = await _client.openUrl(method, address.resolve('/api/$path'));
      cancellation?.request = request;
      if (cancellation?.cancelled == true) {
        request.abort();
        throw ApiException('Запрос отменён.');
      }
      request.headers.set('X-SVOI-Backend', key);
      request.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer $requestToken',
      );
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body));
      }
      final response = await request.close().timeout(
        const Duration(seconds: 40),
      );
      final bytes = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 15))) {
        if (bytes.length + chunk.length > 16 * 1024 * 1024) {
          throw ApiException('Ответ сервиса слишком большой.');
        }
        bytes.addAll(chunk);
      }
      final Map<String, dynamic> json =
          response.headers.contentType?.mimeType == 'application/json'
          ? bytes.length > 128 * 1024
                ? await compute(_decodeResponse, bytes)
                : _decodeResponse(bytes)
          : {'text': utf8.decode(bytes)};
      if (response.statusCode >= 400) {
        throw ApiException(
          json['error']?.toString() ?? 'Ошибка сервиса',
          response.statusCode,
        );
      }
      return json;
    } on ApiException {
      rethrow;
    } catch (error) {
      request?.abort();
      if (cancellation?.cancelled != true &&
          (error is SocketException || error is HttpException)) {
        throw LocalTransportException();
      }
      throw ApiException(
        cancellation?.cancelled == true
            ? 'Запрос отменён.'
            : 'Нет ответа от локального сервиса.',
      );
    } finally {
      cancellation?.request = null;
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _client.close(force: true);
    if (hosted) return;
    await process.stdin.close();
    try {
      await process.exitCode.timeout(const Duration(seconds: 10));
    } catch (_) {
      process.kill();
    }
    await _output?.cancel();
    await _errors?.cancel();
  }
}
