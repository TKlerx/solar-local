import 'package:flutter_test/flutter_test.dart';
import 'package:rct_monitor/huawei_client.dart';
import 'package:rct_monitor/inverter_connection.dart';
import 'package:rct_monitor/energy_reading.dart';

import 'support/emma_gateway.dart';

void main() {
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
