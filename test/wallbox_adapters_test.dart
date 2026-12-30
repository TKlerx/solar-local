import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:rct_monitor/wallbox_adapters.dart';
import 'package:rct_monitor/wallbox_monitor.dart';
import 'package:rct_monitor/wallbox_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/modbus_server.dart';

void main() {
  test(
    'go-e v2 reads only energy and preserves zero and missing phases',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final values = <num?>[
        229,
        230,
        null,
        0,
        16.2,
        0,
        null,
        0,
        0,
        0,
        0,
        3680,
        0,
        0,
        0,
        0,
      ];
      server.listen((request) async {
        expect(request.method, 'GET');
        expect(request.uri.toString(), '/api/status?filter=nrg');
        request.response.write(jsonEncode({'nrg': values}));
        await request.response.close();
      });
      Future<WallboxReading> read() => readGoe('127.0.0.1', port: server.port);
      final reading = await read();
      expect(reading.watts, 3680);
      expect(reading.volts, [229, 230, null]);
      expect(reading.amps, [16.2, 0, null]);
      values[11] = 0;
      expect((await read()).watts, 0);
      values[11] = -1;
      await expectLater(read(), throwsFormatException);
      values.removeLast();
      await expectLater(read(), throwsFormatException);
    },
  );
  test(
    'P30 reads individual FC03 values on unit 255 and converts mW and mA',
    () async {
      final server = await ModbusServer.start((address, count) {
        expect(count, 2);
        final data = {
          1020: 7350000,
          1040: 230,
          1042: 231,
          1008: 15950,
          1010: 16000,
          1012: 0,
        };
        return data[address] == null ? [] : u32(data[address]!);
      });
      addTearDown(server.close);
      final reading = await readKeba('127.0.0.1', port: server.port);
      expect(reading.watts, 7350);
      expect(reading.volts, [230, 231, null]);
      expect(reading.amps, [15.95, 16, 0]);
      expect(server.requests, hasLength(7));
      expect(server.requests.every((r) => r[6] == 255 && r[7] == 3), isTrue);
    },
  );
  test('legacy profiles stay Huawei and unsupported models are rejected', () {
    final old = {'address': '192.168.10.4', 'port': 502, 'unitId': 255};
    expect(WallboxConnection.fromJson(old).model, WallboxModel.huawei);
    for (final model in WallboxModel.values) {
      final config = WallboxConnection(
        model: model,
        address: '192.168.10.4',
        port: model.port,
        unitId: model.unit,
      );
      expect(WallboxConnection.fromJson(config.toJson()).model, model);
    }
    expect(
      () => WallboxConnection.fromJson({...old, 'model': 'other'}),
      throwsFormatException,
    );
  });
  test(
    'a failed replacement keeps the working profile and its live state',
    () async {
      SharedPreferences.setMockInitialValues({});
      final monitor = WallboxMonitor(
        read: (host, {port = 502, unitId = 0}) async {
          if (host.endsWith('.2')) throw const SocketException('offline');
          return const WallboxReading(
            watts: 0,
            volts: [null, null, null],
            amps: [0, 0, 0],
          );
        },
      );
      addTearDown(monitor.dispose);
      expect(
        await monitor.connect(const WallboxConnection(address: '192.168.1.1')),
        isTrue,
      );
      expect(
        await monitor.connect(const WallboxConnection(address: '192.168.1.2')),
        isFalse,
      );
      expect(monitor.connection?.address, '192.168.1.1');
      expect(monitor.reading?.watts, 0);
      expect(monitor.error, isNull);
      expect(monitor.setupError, isNotNull);
    },
  );
}
