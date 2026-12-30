import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rct_monitor/wallbox_adapters.dart';
import 'package:rct_monitor/wallbox_monitor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/modbus_server.dart';

const _host = '127.0.0.1';
const _energy = '{"nrg":[230,231,232,0,10,0,0,0,0,0,0,2300,0,0,0,0]}';

Future<int> _http(void Function(HttpRequest) respond) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(() => server.close(force: true));
  server.listen(respond);
  return server.port;
}

// Profiles require private IPv4 addresses. Route both HTTP and Modbus sockets
// to the synthetic servers without changing profile validation or dispatch.
final class _Loopback extends IOOverrides {
  @override
  Future<Socket> socketConnect(
    host,
    int port, {
    sourceAddress,
    int sourcePort = 0,
    Duration? timeout,
  }) => super.socketConnect(_host, port, timeout: timeout);

  @override
  Future<ConnectionTask<Socket>> socketStartConnect(
    host,
    int port, {
    sourceAddress,
    int sourcePort = 0,
  }) => super.socketStartConnect(_host, port);
}

WallboxConnection _profile(WallboxModel model, int port) => WallboxConnection(
  address: '192.168.1.23',
  model: model,
  port: port,
  unitId: model.unit,
);

WallboxMonitor _monitor() {
  final monitor = WallboxMonitor();
  addTearDown(monitor.dispose);
  return monitor;
}

Future<WallboxMonitor> _restart(WallboxConnection expected) async {
  final restored = _monitor();
  await restored.restore();
  expect(restored.connection?.toJson(), expected.toJson());
  expect(restored.reading, isNull);
  expect(restored.lastSuccess, isNull);
  expect(restored.error, isNull);
  return restored;
}

void main() {
  test('go-e rejects a valid reading with HTTP 503', () async {
    final port = await _http((request) {
      request.response
        ..statusCode = HttpStatus.serviceUnavailable
        ..write(_energy)
        ..close();
    });
    await expectLater(readGoe(_host, port: port), throwsFormatException);
  });

  test('go-e refuses redirects without contacting the destination', () async {
    final paths = <String>[];
    final port = await _http((request) {
      paths.add(request.uri.path);
      if (request.uri.path == '/api/status') {
        request.response.statusCode = HttpStatus.found;
        request.response.headers.set(HttpHeaders.locationHeader, '/other');
      }
      request.response
        ..write(_energy)
        ..close();
    });
    await expectLater(readGoe(_host, port: port), throwsFormatException);
    expect(paths, ['/api/status']);
  });

  test(
    'go-e accepts 8192 bytes but rejects one extra byte of valid JSON',
    () async {
      var size = 8192;
      final port = await _http((request) {
        request.response
          ..write(_energy.padRight(size))
          ..close();
      });
      expect((await readGoe(_host, port: port)).watts, 2300);
      size++;
      await expectLater(readGoe(_host, port: port), throwsFormatException);
    },
  );

  test('go-e times out when a response body never finishes', () async {
    var started = false;
    final port = await _http((request) async {
      request.response.write('{"nrg":[');
      await request.response.flush();
      started = true;
    });
    await expectLater(
      readGoe(_host, port: port),
      throwsA(isA<TimeoutException>()),
    );
    expect(started, isTrue);
  });

  test(
    'KEBA loses the whole reading on disconnect during a phase read',
    () async {
      final addresses = <int>[];
      late final ModbusServer server;
      server = await ModbusServer.start((address, count) {
        addresses.add(address);
        if (address == 1042) {
          server.sockets.single.close();
          return null;
        }
        return u32(address == 1020 ? 2300000 : 230);
      });
      addTearDown(server.close);
      await expectLater(
        readKeba(_host, port: server.port),
        throwsFormatException,
      );
      expect(addresses, [1020, 1040, 1042]);
    },
  );

  group('saved profiles', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test(
      'KEBA restart reads past a missing phase and preserves zero',
      () async {
        final server = await ModbusServer.start(
          (address, count) => switch (address) {
            1020 => u32(2300000),
            1040 => u32(230),
            1042 => [], // Illegal data address, not a transport failure.
            1044 => u32(232),
            1008 => u32(10000),
            1010 || 1012 => u32(0),
            _ => throw StateError('Unexpected register $address'),
          },
        );
        addTearDown(server.close);
        final profile = _profile(WallboxModel.keba, server.port);
        await IOOverrides.runWithIOOverrides(() async {
          expect(await _monitor().connect(profile), isTrue);
          final restored = await _restart(profile);
          await restored.refresh();
          expect(restored.error, isNull);
          expect(restored.reading?.watts, 2300);
          expect(restored.reading?.volts, [230, null, 232]);
          expect(restored.reading?.amps, [10, 0, 0]);
        }, _Loopback());
      },
    );

    test(
      'failed KEBA replacement preserves the live and saved go-e profile',
      () async {
        final port = await _http((request) {
          request.response
            ..write(_energy)
            ..close();
        });
        final server = await ModbusServer.start((address, count) => []);
        addTearDown(server.close);
        final profile = _profile(WallboxModel.goe, port);
        final monitor = _monitor();
        await IOOverrides.runWithIOOverrides(() async {
          expect(await monitor.connect(profile), isTrue);
          final success = monitor.lastSuccess;
          expect(success, isNotNull);
          expect(
            await monitor.connect(_profile(WallboxModel.keba, server.port)),
            isFalse,
          );
          expect(server.requests, hasLength(1));
          expect(monitor.setupError, isNotNull);
          expect(monitor.error, isNull);
          expect(monitor.connection?.toJson(), profile.toJson());
          expect(monitor.reading?.watts, 2300);
          expect(monitor.lastSuccess, success);
          await _restart(profile);
        }, _Loopback());
      },
    );

    test(
      'go-e restart marks the last reading stale on refresh failure',
      () async {
        var status = HttpStatus.ok;
        final port = await _http((request) {
          request.response
            ..statusCode = status
            ..write(_energy)
            ..close();
        });
        final profile = _profile(WallboxModel.goe, port);
        await IOOverrides.runWithIOOverrides(() async {
          expect(await _monitor().connect(profile), isTrue);
          final restored = await _restart(profile);
          await restored.refresh();
          expect(restored.error, isNull);
          expect(restored.reading?.watts, 2300);
          final success = restored.lastSuccess;
          expect(success, isNotNull);
          status = HttpStatus.serviceUnavailable;
          await restored.refresh();
          expect(restored.error, isNotNull);
          expect(restored.setupError, isNull);
          expect(restored.busy, isFalse);
          expect(restored.reading?.watts, 2300);
          expect(restored.lastSuccess, success);
        }, _Loopback());
      },
    );
  });
}
