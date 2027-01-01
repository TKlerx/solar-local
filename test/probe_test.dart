import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:rct_monitor/energy_reading.dart';
import 'package:rct_monitor/energy_series.dart';
import 'package:rct_monitor/rct_client.dart';

List<int> hex(String value) => [
  for (var index = 0; index < value.length; index += 2)
    int.parse(value.substring(index, index + 2), radix: 16),
];

void main() {
  test('reads split RCT frames and rejects an invalid checksum', checkProbe);
  test('reads device-reported energy, signed power, and diagnostics', () async {
    final reading = await _energyFixture(missingSolarB: false);
    expect(reading.solarWatts, 4820);
    expect(reading.gridWatts, -1200);
    expect(reading.homeWatts, 1420);
    expect(reading.batteryWatts, -2200);
    expect(reading.batteryCharge, closeTo(.78, .0001));
    expect(reading.batteryCapacityAh, 50);
    expect(reading.details['solarInputATodayWh'], 2400);
    expect(reading.details['solarInputBTodayWh'], 0);
    expect(reading.details['solarTodayWh'], 2400);
    expect(reading.details['inverterTodayWh'], 2345);
    expect(reading.details['solarInputAVoltage'], 284);
    expect(reading.details.containsKey('solarInputBVoltage'), isFalse);
    expect(reading.details['gridFrequency'], 50);
    expect(reading.details['inverterTemperature'], -5);
    expect(reading.deviceName, isNull);
    expect(reading.firmwareVersion, 'TEST-FW');
    final restored = EnergyReading.fromJson(reading.toJson());
    expect(restored.firmwareVersion, 'TEST-FW');
    expect(restored.details['inverterTodayWh'], 2345);
  });
  // Risk: inverters report feed-in with a negative sign, which used to drop
  // the counters and with them the self-consumption estimate.
  for (final (sign, today, total) in [
    ('negative', 'c4960000', 'c5b54000'),
    ('positive', '44960000', '45b54000'),
  ]) {
    test('reads $sign feed-in counters as positive energy', () async {
      final reading = await _energyFixture(
        counters: {'3c87c4f5': today, '44d4c533': total},
      );
      expect(reading.details['gridExportTodayWh'], 1200);
      expect(reading.details['gridExportTotalWh'], 5800);
      final restored = EnergyReading.fromJson(reading.toJson());
      expect(EnergySeries.gridExportToday.value(restored), 1.2);
      expect(EnergySeries.selfConsumption.value(restored), 50);
    });
  }
  test('keeps zero feed-in and rejects other negative counters', () async {
    final reading = await _energyFixture(
      counters: {
        '3c87c4f5': '00000000',
        '44d4c533': '7fc00000', // NaN
        '2f3c1d7d': 'c5bea000',
        '867def7d': 'c3e10000',
        'eff4b537': 'c63b8000',
        '62fbe7dc': 'c5dde000',
        '2ae703f2': 'c5160000',
      },
    );
    expect(reading.details['gridExportTodayWh'], 0);
    for (final name in [
      'gridExportTotalWh',
      'homeTodayWh',
      'gridImportTodayWh',
      'homeTotalWh',
      'gridImportTotalWh',
      'solarInputATodayWh',
      'solarTodayWh',
    ]) {
      expect(reading.details.containsKey(name), isFalse, reason: name);
    }
  });
  test('reads import and charging alongside PV without netting them', () async {
    final reading = await _energyFixture(initial: _importCharging);
    expect(reading.solarWatts, 4820);
    expect(reading.gridWatts, 1200);
    expect(reading.batteryWatts, -2200);
    expect(reading.batteryCharge, closeTo(.78, .0001));
  });
  test('retains export and discharge signs in watts', () async {
    final reading = await _energyFixture(
      initial: (grid: _export, battery: _discharge),
    );
    expect(reading.gridWatts, -1200);
    expect(reading.batteryWatts, 2200);
  });
  test(
    'a change after grid READ can pair import with later charging',
    () async {
      const before = (grid: _import, battery: _idle);
      const after = (grid: _export, battery: _charge);
      final a = await _energyFixture(initial: before);
      final b = await _energyFixture(initial: after);
      expect((a.gridWatts, a.batteryWatts), (1200, 0));
      expect((b.gridWatts, b.batteryWatts), (-1200, -2200));
      final reading = await _energyFixture(initial: before, afterGrid: after);
      // Neither state contains this pair.
      expect(reading.gridWatts, 1200);
      expect(reading.batteryWatts, -2200);
    },
  );
  test(
    'keeps zero and later readings when an optional object times out',
    () async {
      final reading = await _energyFixture(missingSolarB: true);
      expect(reading.solarWatts, isNull);
      expect(reading.details['solarInputAWatts'], 3000);
      expect(reading.details.containsKey('solarInputBWatts'), isFalse);
      expect(reading.gridWatts, 0);
      expect(reading.homeWatts, 1420);
      expect(reading.batteryCount, 0);
      expect(reading.batteryCharge, isNull);
    },
  );
}

// Fixed big-endian Float32 payloads; only the transport checksum is computed.
const _import = '44960000';
const _export = 'c4960000';
const _charge = 'c5098000';
const _discharge = '45098000';
const _idle = '00000000';
typedef _Power = ({String grid, String battery});
const _importCharging = (grid: _import, battery: _charge);

List<int> _powerReply(String oid, String payload) {
  final body = hex('0508$oid$payload');
  var crc = 0xffff;
  for (final byte in body) {
    crc ^= byte << 8;
    for (var bit = 0; bit < 8; bit++) {
      crc = ((crc << 1) ^ (crc >= 0x8000 ? 0x1021 : 0)) & 0xffff;
    }
  }
  return [
    0x2b,
    for (final byte in [...body, crc >> 8, crc & 0xff]) ...[
      if (byte == 0x2b || byte == 0x2d) 0x2d,
      byte,
    ],
  ];
}

Future<EnergyReading> _energyFixture({
  bool missingSolarB = false,
  _Power? initial,
  _Power? afterGrid,
  Map<String, String> counters = const {},
}) async {
  const solarBResponse = '2b05080cb5d21b44e380001117';
  final exchanges = [
    ('2b01047924abd9b262', '2b050d7924abd95243542d2d64656d6f001e5e'),
    ('2b01044e49aec53ad4', '2b05084e49aec5441bc000e498'),
    ('2b0104db11855b0f0a', '2b0508db11855b453b8000f71f'),
    ('2b01040cb5d21b4894', missingSolarB ? '' : solarBResponse),
    (
      '2b010491617c58480f',
      missingSolarB
          ? '${solarBResponse}2b050891617c5800000000df4b'
          : '2b050891617c58c49600006c87',
    ),
    ('2b01041ac87aa06c94', '2b05081ac87aa044b18000dc06'),
    (
      '2b0104663f1452e069',
      missingSolarB ? '2b0505663f1452005a31' : '2b0505663f1452016900',
    ),
    if (!missingSolarB) ...[
      ('2b0104400f015b58b4', '2b0508400f015bc5098000400a'),
      ('2b0104959930bf0d65', '2b0508959930bf3f47ae145dc6'),
      ('2b0104b57b59bd658a', '2b0508b57b59bd4248000036d1'),
      // Synthetic replies encoded using python-rctclient's make_frame.
      ('2b01042f3c1d7d4bc7', '2b05082f3c1d7d45bea000e198'),
      ('2b0104867def7d0df8', '2b0508867def7d43e100000911'),
      ('2b01043c87c4f57a8d', '2b05083c87c4f5449600002504'),
      ('2b0104eff4b5370a6c', '2b0508eff4b537463b8000f94d'),
      ('2b010462fbe7dce67b', '2b050862fbe7dc45dde0007601'),
      ('2b010444d4c533301e', '2b050844d4c53345b54000a6b4'),
      ('2b0104f79d41d95217', '2b0508f79d41d9c0a0000048bd'),
      ('2b01042ae703f222fc', '2b05082ae703f245160000772a'),
      ('2b0104fbf3ce973fe3', '2b0508fbf3ce97000000001943'),
      ('2b010421961b584da1', '2b050821961b58c08000004d6d'),
      ('2b0104902afafbe750', '2b0508902afafb41c00000adf3'),
      ('2b010465eed11b195d', '2b050865eed11b435c00003285'),
      ('2b01045570401b7d56', '2b05085570401b46bb8000d32d2b'),
      ('2b0104a90338809f53', '2b0508a9033880463b80006a03'),
      ('2b01045f33284ed9d3', '2b05055f33284e01d09c'),
      ('2b0104bd55905f0c2e', '2b0508bd55905f451290002d2de1'),
      ('2b0104b1ef67ce63ec', '2b0508b1ef67ce4684d000b4c3'),
      ('2b0104fc724a9e24d1', '2b0508fc724a9e4782dc008dff'),
      ('2b010468eefd3d27f4', '2b050868eefd3d474b200095df'),
      ('2b0104b298395d3bc2', '2b0508b298395d438e0000b75f'),
      ('2b01045bb8075a9ce4', '2b05085bb8075abf800000f31c'),
      ('2b01041c4a665f46d9', '2b05081c4a665f424800009ddd'),
      ('2b0104ebc6273715d1', '2b0506ebc62737ff004bab'),
      ('2b0104ddd1c2d0badc', '2b050cddd1c2d0544553542d2d465700bb34'),
    ],
  ];
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final fixture = server.first.then((socket) async {
    final requests = StreamIterator(socket.expand((chunk) => chunk));
    try {
      var power = initial;
      for (final (request, response) in exchanges) {
        for (final byte in hex(request)) {
          if (!await requests.moveNext() || requests.current != byte) {
            throw StateError('Expected READ frame $request');
          }
        }
        if (power != null && request == '2b010491617c58480f') {
          socket.add(_powerReply('91617c58', power.grid));
          power = afterGrid ?? power;
        } else if (power != null && request == '2b0104400f015b58b4') {
          socket.add(_powerReply('400f015b', power.battery));
        } else if (counters[request.substring(6, 14)] case final payload?) {
          socket.add(_powerReply(request.substring(6, 14), payload));
        } else {
          socket.add(hex(response));
        }
        await socket.flush();
      }
    } finally {
      socket.destroy();
      await requests.cancel();
    }
  });
  try {
    final (reading, _) = await (
      readEnergyFlow('127.0.0.1', port: server.port),
      fixture,
    ).wait.timeout(const Duration(seconds: 8));
    return reading;
  } finally {
    await server.close();
  }
}

Future<void> checkProbe() async {
  final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final fixture = server.first.then((socket) async {
    final requests = StreamIterator(socket.expand((chunk) => chunk));
    Future<void> expectRequest(String reference) async {
      for (final byte in hex(reference)) {
        if (!await requests.moveNext() || requests.current != byte) {
          throw StateError('Expected READ frame $reference');
        }
      }
    }

    try {
      // Wire vectors generated with python-rctclient. Send a bad CRC before
      // the good response, and split the good response on an escape byte.
      await expectRequest('2b01047924abd9b262');
      socket.add(hex('2b05097924abd9422d2b2d2d5a0057db'));
      socket.add(hex('2b05097924abd9412d'));
      await socket.flush();
      socket.add(hex('2b2d2d5a0057db'));
      await expectRequest('2b01044e49aec53ad4');
      socket.add(hex('2b05084e49aec54402d0003a19'));
      await socket.flush();
    } finally {
      socket.destroy();
      await requests.cancel();
    }
  });

  try {
    await Future.wait([
      fixture,
      readInverter('127.0.0.1', port: server.port).then((result) {
        if (result.serial != 'A+-Z' || result.inverterAcWatts != 523.25) {
          throw StateError('Unexpected inverter reading: $result');
        }
      }),
    ], eagerError: true).timeout(const Duration(seconds: 5));
    stdout.writeln('RCT probe test passed');
  } finally {
    await server.close();
  }
}
