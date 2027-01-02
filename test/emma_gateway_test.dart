import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rct_monitor/huawei_client.dart';
import 'package:rct_monitor/inverter_connection.dart';
import 'package:rct_monitor/energy_reading.dart';

import 'support/emma_gateway.dart';
import 'support/modbus_server.dart';

void main() {
  test('automatic EMMA tracks a gateway swap on one inverter', () async {
    final replies = <int, List<int>? Function()>{};
    final server = await startTestEmmaGateway(siteReplies: replies);
    addTearDown(server.close);
    Future<EnergyReading> poll() =>
        readHuaweiEnergyFlow('127.0.0.1', port: server.port, unitId: 3);
    final first = await poll();
    replies[30015] = () => [3, 20, ...textRegisters('SITE-SECOND', 10)];
    final second = await poll();
    expect(first.serial, 'INVERTER-TEST');
    expect(second.serial, first.serial);
    expect(first.toJson()['siteSerial'], 'SITE-TEST');
    expect(second.toJson()['siteSerial'], 'SITE-SECOND');
    final restored = EnergyReading.fromJson(jsonDecode(jsonEncode(first)));
    expect(restored.siteSerial, 'SITE-TEST');
    expect(restored.isEmmaSite, isTrue);
    expect(restored.counterSource, isNotNull);
    expect(restored.counterSource, first.counterSource);
    expect(second.counterSource, isNotNull);
    expect(second.counterSource, isNot(first.counterSource));
    final explicit = await readHuaweiEnergyFlow(
      '127.0.0.1',
      port: server.port,
      mode: HuaweiConnectionMode.emma,
    );
    expect(explicit.counterSource, second.counterSource);
    final rct = EnergyReading(serial: explicit.serial, inverterAcWatts: 0);
    expect(rct.isEmmaSite, isFalse);
    expect(rct.counterSource, isNotNull);
    expect(rct.counterSource, isNot(explicit.counterSource));
  });

  test('legacy automatic site markers never identify a gateway serial', () {
    for (final key in [
      'emmaIdentified',
      'emmaReportedHomeTotalWh',
      'siteInverterWatts',
      'siteInverterTodayWh',
      'siteInverterTotalWh',
      'inverterSolarWatts',
    ]) {
      final legacy = EnergyReading.fromJson({
        'serial': 'INVERTER-TEST',
        'inverter': 800,
        'details': {key: 1},
      });
      expect(legacy.isEmmaSite, isTrue, reason: key);
      expect(legacy.counterSource, isNull, reason: key);
    }
  });

  for (final failure in ['rejected', 'invalid', 'timeout']) {
    test('automatic EMMA keeps readings on serial $failure', () async {
      final server = await startTestEmmaGateway(
        siteReplies: {
          30015: () => switch (failure) {
            'rejected' => [0x83, 4],
            'invalid' => [3, 20, ...textRegisters(' ', 10)],
            _ => null,
          },
        },
      );
      addTearDown(server.close);
      final reading = await readHuaweiEnergyFlow(
        '127.0.0.1',
        port: server.port,
        unitId: 3,
        timeout: const Duration(seconds: 1),
      );
      expect(server.requests.last.sublist(6), [0, 3, ...u16(30015), 0, 10]);
      expect(reading.toJson()['siteSerial'], isNull);
      expect(reading.isEmmaSite, isTrue);
      expect(reading.counterSource, isNull);
      expect(reading.serial, 'INVERTER-TEST');
      expect(reading.inverterAcWatts, 800);
      expect(reading.solarWatts, 1200);
      expect(reading.details['siteInverterWatts'], 1400);
      expect(reading.details['wallboxWatts'], 11000);
    });
  }

  for (final (scenario, firstWh) in [
    ('supported', 4000000),
    ('zero', 0),
    ('unsupported', null),
    ('gateway', null),
    ('sentinel', null),
    ('short', null),
    ('timeout', null),
  ]) {
    test('explicit EMMA keeps SUN2000 totals separate: $scenario', () async {
      final server = await startTestEmmaGateway(
        idleSoc: 800,
        inverterSoc: 80,
        cutoff: 80,
        siteReplies: {
          30344: () => [3, 4, ...u32(1000000)],
        },
        inverterTotalReply: (unit) {
          if (unit == 3) return [3, 4, ...u32(600000)];
          return switch (scenario) {
            'supported' => [3, 4, ...u32(400000)],
            'zero' => [3, 4, ...u32(0)],
            'unsupported' => [0x83, 2],
            'gateway' => [0x83, 11],
            'sentinel' => [3, 4, ...u32(0xffffffff)],
            'short' => [3, 2, 0, 1],
            _ => null,
          };
        },
      );
      addTearDown(server.close);
      final reading = await readHuaweiEnergyFlow(
        '127.0.0.1',
        port: server.port,
        mode: HuaweiConnectionMode.emma,
        timeout: const Duration(seconds: 1),
      );
      expect(
        [
          for (final request in server.requests)
            if (request[7] == 3 && request[8] == 0x7d && request[9] == 0x6a)
              request.sublist(6),
        ],
        [
          [2, 3, 0x7d, 0x6a, 0, 2],
          if (scenario != 'timeout') [3, 3, 0x7d, 0x6a, 0, 2],
        ],
      );
      final restored = EnergyReading.fromJson(jsonDecode(jsonEncode(reading)));
      expect(restored.details['emmaInverter2TotalWh'], firstWh);
      if (scenario == 'supported') {
        // Unit 2 has no identity register; unit 3 has a verified serial.
        expect(restored.toJson()['inverterSerials'], {'3': 'INVERTER-TEST'});
      }
      expect(
        restored.details['emmaInverter3TotalWh'],
        scenario == 'timeout' ? null : 6000000,
      );
      expect(restored.details['siteInverterTotalWh'], 10000000);
      expect(restored.details['emmaInverter3TodayWh'], 400);
      expect(restored.details['wallboxWatts'], 11000);
      expect(restored.inverterAcWatts, 1400);
      expect(restored.atDischargeLimit, isTrue);
    });
  }

  for (final (address, code) in [(30000, 11), (30000, null), (30354, 11)]) {
    test('automatic EMMA keeps site scope on $address error $code', () async {
      final replies = <int, List<int>? Function()>{};
      final server = await startTestEmmaGateway(
        siteReplies: replies,
        inverterSoc: 650,
      );
      addTearDown(server.close);
      Future<EnergyReading> poll() => readHuaweiEnergyFlow(
        '127.0.0.1',
        port: server.port,
        unitId: 3,
        timeout: const Duration(seconds: 1),
      );
      expect((await poll()).solarWatts, 1200);
      var requested = false;
      replies[address] = () {
        requested = true;
        return code == null ? null : [0x83, code];
      };
      final reading = await poll();
      expect(requested, isTrue);
      if (address == 30000) expect(reading.counterSource, isNull);
      expect(reading.solarWatts, isNull);
      expect(reading.batteryWatts, isNull);
      expect(reading.homeWatts, isNull);
      expect(reading.batteryCharge, address == 30354 ? .7 : isNull);
      expect(reading.gridWatts, address == 30354 ? 2000 : isNull);
      expect(reading.details['inverterSolarWatts'], 700);
      expect(reading.details['inverterBatteryWatts'], 300);
      expect(reading.details['inverterBatteryCharge'], 65);
      expect(reading.inverterAcWatts, 800);
    });
  }

  test('explicit EMMA rejects an empty sample on power timeout', () async {
    final server = await startTestEmmaGateway(siteReplies: {30354: () => null});
    addTearDown(server.close);
    await expectLater(
      readHuaweiEnergyFlow(
        '127.0.0.1',
        port: server.port,
        mode: HuaweiConnectionMode.emma,
        timeout: const Duration(seconds: 1),
      ),
      throwsFormatException,
    );
  });

  for (final failure in ['sentinel', 'missing', 'timeout', 'gateway']) {
    test('explicit EMMA archives downstream data on AC $failure', () async {
      var requests = 0;
      final server = await startTestEmmaGateway(
        siteReplies: {
          30364: () {
            requests++;
            return switch (failure) {
              'sentinel' => [3, 4, ...u32(0x7fffffff)],
              'missing' => [0x83, 2],
              'timeout' => null,
              _ => [0x83, 0x0b],
            };
          },
        },
      );
      addTearDown(server.close);
      final reading = await readHuaweiEnergyFlow(
        '127.0.0.1',
        port: server.port,
        mode: HuaweiConnectionMode.emma,
        timeout: const Duration(seconds: 1),
      );
      expect(requests, 1);
      expect(reading.inverterAcWatts, isNull);
      expect(reading.toJson(), containsPair('inverter', null));
      final restored = EnergyReading.fromJson(jsonDecode(jsonEncode(reading)));
      expect(restored.inverterAcWatts, isNull);
      expect(restored.details, isNot(contains('siteInverterWatts')));
      expect(restored.solarWatts, 1200);
      expect(restored.details['emmaInverter2AcWatts'], 600);
      expect(restored.details['emmaInverter3AcWatts'], 800);
      expect(restored.details['wallboxWatts'], 11000);
    });
  }

  for (final failure in ['gateway exception', 'timeout']) {
    test('EMMA keeps charger and site readings on cutoff $failure', () async {
      var requested = false;
      final server = await startTestEmmaGateway(
        idleSoc: 800,
        inverterSoc: 80,
        cutoffReply: () {
          requested = true;
          return failure == 'timeout' ? null : [0x83, 0x0b];
        },
      );
      addTearDown(server.close);
      final reading = await readHuaweiEnergyFlow(
        '127.0.0.1',
        port: server.port,
        mode: HuaweiConnectionMode.emma,
        timeout: const Duration(seconds: 1),
      );
      expect(requested, isTrue);
      expect(reading.batteryCharge, .08);
      expect(reading.atDischargeLimit, isFalse);
      expect(reading.details.containsKey('batteryCutoffPercent'), isFalse);
      expect(reading.details['siteInverterTodayWh'], 1400);
      expect(reading.details['solarTodayWh'], 2400);
      expect(reading.details['homeTodayWh'], 3400);
      expect(reading.details['wallboxPresent'], 1);
      expect(reading.details['wallboxWatts'], 11000);
    });
  }

  test(
    'idle EMMA reserve requires a matching SOC and a confirmed cutoff',
    () async {
      for (final (soc, cutoff, other, reserve) in [
        (80, 80, 0, true),
        (80, 70, 0, false),
        (80, null, 0, false),
        (80, 65535, 0, false),
        (70, 80, 0, false),
        (80, 80, 2, false),
      ]) {
        final server = await startTestEmmaGateway(
          idleSoc: 800,
          inverterSoc: soc,
          cutoff: cutoff,
          otherStatus: other,
        );
        addTearDown(server.close);
        final reading = await readHuaweiEnergyFlow(
          '127.0.0.1',
          port: server.port,
          mode: HuaweiConnectionMode.emma,
        );
        expect(reading.batteryCharge, .08);
        expect(reading.atDischargeLimit, reserve);
        expect(reading.details['siteInverterTodayWh'], 1400);
        expect(reading.details['solarTodayWh'], 2400);
        expect(reading.details['homeTodayWh'], 3400);
        expect(reading.details['wallboxPresent'], 1);
      }
    },
  );

  test('discovery identifies EMMA and a directly addressed SUN2000', () async {
    final server = await startTestEmmaGateway();
    addTearDown(server.close);
    const timeout = Duration(seconds: 1);
    final gateway = await readHuaweiIdentity(
      '127.0.0.1',
      port: server.port,
      unitId: 0,
      timeout: timeout,
    );
    final inverter = await readHuaweiIdentity(
      '127.0.0.1',
      port: server.port,
      unitId: 3,
      timeout: timeout,
    );
    expect(gateway.mode, HuaweiConnectionMode.emma);
    expect(gateway.serial, 'SITE-TEST');
    expect(inverter.mode, HuaweiConnectionMode.direct);
    expect(inverter.serial, 'INVERTER-TEST');
    expect(server.requests, hasLength(4));
  });

  // Risk: full load above the nominal 22 kW must not look like missing data.
  // Registers hold 0.1 kW steps, so 22,080 W arrives as 221.
  for (final (raw, watts) in [(221, 22100), (242, 24200), (243, null)]) {
    test('EMMA charger power $raw reads as $watts W', () async {
      final server = await startTestEmmaGateway(wallboxPower: raw);
      addTearDown(server.close);
      final reading = await readHuaweiEnergyFlow(
        '127.0.0.1',
        port: server.port,
        mode: HuaweiConnectionMode.emma,
      );
      expect(reading.details['wallboxWatts'], watts);
      expect(reading.details['wallboxVolts1'], 230);
    });
  }

  // This guards against mixing the selected inverter with total site output
  // and against reading the wallbox's output from the enclosure's unit.
  test(
    'EMMA-only reads the site, both inverters, and the charger connector',
    () async {
      final server = await startTestEmmaGateway();
      addTearDown(server.close);
      final reading = await readHuaweiEnergyFlow(
        '127.0.0.1',
        port: server.port,
        mode: HuaweiConnectionMode.emma,
      );
      expect(reading.serial, 'SITE-TEST');
      expect(reading.inverterAcWatts, 1400);
      expect(reading.solarWatts, 1200);
      expect(reading.homeWatts, 3400);
      expect(reading.gridWatts, 2000);
      expect(reading.batteryWatts, 200);
      expect(reading.batteryCharge, .7);
      expect(reading.details['emmaInverter2SolarWatts'], 500);
      expect(reading.details['emmaInverter3SolarWatts'], 700);
      expect(reading.details['solarTodayWh'], 2400);
      expect(reading.details['homeTotalWh'], isNull);
      expect(reading.details['emmaReportedHomeTotalWh'], 200);
      expect(reading.details['wallboxStatus'], 3);
      expect(reading.details['wallboxWatts'], 11000);
      expect(reading.details['wallboxVolts1'], 230);
      expect(reading.details['wallboxSupplyVolts1'], 228);
      expect(reading.details['wallboxAmps1'], 16);
      expect(reading.details['wallboxTotalWh'], 2000);
      expect(EnergyReading.fromJson(reading.toJson()).details, reading.details);
    },
  );

  test('missing EMMA power stays unknown despite live inverter data', () async {
    final server = await startTestEmmaGateway(
      missingSitePower: true,
      inverterSoc: 650,
    );
    addTearDown(server.close);
    final site = await readHuaweiEnergyFlow(
      '127.0.0.1',
      port: server.port,
      unitId: 3,
    );
    expect(site.details['inverterSolarWatts'], 700);
    expect(site.details['inverterBatteryWatts'], 300);
    expect(site.details['inverterBatteryCharge'], 65);
    expect(site.details['siteInverterTodayWh'], 1400);
    expect(site.gridWatts, 2000);
    expect(site.solarWatts, isNull);
    expect(site.batteryWatts, isNull);
    expect(site.batteryCharge, isNull);
    expect(site.homeWatts, isNull);
  });

  test(
    'auto upgrades existing inverter profiles to site values while direct stays on its unit',
    () async {
      final automatic = await startTestEmmaGateway();
      addTearDown(automatic.close);
      final site = await readHuaweiEnergyFlow(
        '127.0.0.1',
        port: automatic.port,
        unitId: 3,
      );
      expect(site.serial, 'INVERTER-TEST');
      expect(site.inverterAcWatts, 800);
      expect(site.solarWatts, 1200);
      expect(site.details['inverterSolarWatts'], 700);
      expect(site.details['wallboxWatts'], 11000);

      final direct = await startTestEmmaGateway();
      addTearDown(direct.close);
      final inverter = await readHuaweiEnergyFlow(
        '127.0.0.1',
        port: direct.port,
        unitId: 3,
        mode: HuaweiConnectionMode.direct,
      );
      expect(inverter.solarWatts, 700);
      expect(inverter.gridWatts, isNull);
      expect(direct.requests.every((request) => request[6] == 3), isTrue);
    },
  );

  test(
    'Huawei profile mode round-trips and older settings default to auto',
    () {
      final stored = const InverterConnection.huawei(
        huaweiMode: HuaweiConnectionMode.emma,
        unitId: 0,
      ).toJson();
      expect(
        InverterConnection.fromJson(stored).huaweiMode,
        HuaweiConnectionMode.emma,
      );
      stored.remove('huaweiMode');
      expect(
        InverterConnection.fromJson(stored).huaweiMode,
        HuaweiConnectionMode.automatic,
      );
    },
  );
}
