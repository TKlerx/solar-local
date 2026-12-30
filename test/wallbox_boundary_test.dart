import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rct_monitor/wallbox_adapters.dart';

import 'support/modbus_server.dart';

Future<double?> _goe(Object? watts, {int volts = 232}) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(() => server.close(force: true));
  server.listen((request) async {
    final nrg = List<Object?>.filled(16, 0)
      ..fillRange(0, 3, volts)
      ..fillRange(4, 7, 32)
      ..[11] = watts;
    request.response.write(jsonEncode({'nrg': nrg}));
    await request.response.close();
  });
  return (await readGoe('127.0.0.1', port: server.port)).watts;
}

Future<double?> _keba(int milliwatts, {int volts = 232}) async {
  final server = await ModbusServer.start((address, count) {
    return u32(switch (address) {
      1020 => milliwatts,
      1040 || 1042 || 1044 => volts,
      1008 || 1010 || 1012 => 32000,
      _ => throw StateError('Unexpected register $address'),
    });
  });
  addTearDown(server.close);
  return (await readKeba('127.0.0.1', port: server.port)).watts;
}

void main() {
  for (final (watts, volts) in [(22000, 232), (22272, 232), (24288, 253)]) {
    test('go-e preserves $watts W', () async {
      expect(await _goe(watts, volts: volts), watts);
    });
    test('P30 converts mW to $watts W', () async {
      expect(await _keba(watts * 1000, volts: volts), watts);
    });
  }

  test(
    'go-e rejects invalid W rather than clamping or reporting zero',
    () async {
      for (final value in [-1, null, '22272', 24289, 22272000]) {
        await expectLater(_goe(value), throwsFormatException, reason: '$value');
      }
    },
  );
  test('P30 rejects excessive mW before rounding to whole watts', () async {
    for (final value in [24288001, 0xffffffff]) {
      await expectLater(_keba(value), throwsFormatException, reason: '$value');
    }
  });
}
