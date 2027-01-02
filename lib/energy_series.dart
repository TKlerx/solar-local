import 'dart:math' as math;

import 'energy_reading.dart';

enum EnergySeries {
  solar('Solar', 'W', 'watts'),
  home('Haus', 'W', 'watts'),
  grid('Netz', 'W', 'watts'),
  gridImport('Netzbezug', 'W', 'watts'),
  gridExport('Einspeisung', 'W', 'watts'),
  battery('Batterieleistung', 'W', 'watts'),
  batteryCharging('Ladeleistung', 'W', 'watts'),
  batteryDischarging('Entladeleistung', 'W', 'watts'),
  charge('Ladezustand', '%', 'percent'),
  capacity('Batteriekapazität', 'Ah', 'amp_hours', decimals: 1),
  voltage('Batteriespannung', 'V', 'volts', decimals: 1),
  current('Batteriestrom', 'A', 'amps', decimals: 1),
  temperature('Batterietemperatur', '°C', 'celsius', decimals: 1),
  batteryCharged(
    'Batterie geladen gesamt',
    'kWh',
    'kilowatt_hours',
    decimals: 2,
  ),
  batteryDischarged(
    'Batterie entladen gesamt',
    'kWh',
    'kilowatt_hours',
    decimals: 2,
  ),
  solarToday('PV-Erzeugung heute', 'kWh', 'kilowatt_hours', decimals: 2),
  homeToday('Stromverbrauch heute', 'kWh', 'kilowatt_hours', decimals: 2),
  gridImportToday('Netzbezug heute', 'kWh', 'kilowatt_hours', decimals: 2),
  gridExportToday('Einspeisung heute', 'kWh', 'kilowatt_hours', decimals: 2),
  homeTotal('Haus gesamt', 'kWh', 'kilowatt_hours', decimals: 2),
  gridImportTotal('Netzbezug gesamt', 'kWh', 'kilowatt_hours', decimals: 2),
  gridExportTotal('Einspeisung gesamt', 'kWh', 'kilowatt_hours', decimals: 2),
  solarTotal('PV-Erzeugung gesamt', 'kWh', 'kilowatt_hours', decimals: 2),
  siteInverterTotal(
    'AC-Ertrag der Anlage gesamt',
    'kWh',
    'kilowatt_hours',
    decimals: 2,
  ),
  inverterTotal(
    'Wechselrichter-Abgabe gesamt',
    'kWh',
    'kilowatt_hours',
    decimals: 2,
  ),
  selfSufficiency('Autarkie (Schätzung)', '%', 'percent', decimals: 1),
  selfConsumption('Eigenverbrauch (Schätzung)', '%', 'percent', decimals: 1);

  const EnergySeries(this.label, this.unit, this.csvUnit, {this.decimals = 0});

  final String label;
  final String unit;
  final String csvUnit;
  final int decimals;

  static const batterySeries = [
    charge,
    battery,
    batteryCharging,
    batteryDischarging,
    capacity,
    voltage,
    current,
    temperature,
    batteryCharged,
    batteryDischarged,
  ];

  static const dailySeries = [
    solarToday,
    homeToday,
    gridImportToday,
    gridExportToday,
  ];

  double? value(EnergyReading reading) {
    final details = reading.details;
    final stateOfCharge = reading.batteryCharge;
    return switch (this) {
      solar => reading.solarWatts,
      home => reading.homeWatts,
      grid => reading.gridWatts,
      gridImport => _positive(reading.gridWatts),
      gridExport => _positive(reading.gridWatts, reverse: true),
      battery => reading.batteryWatts,
      batteryCharging => _positive(reading.batteryWatts, reverse: true),
      batteryDischarging => _positive(reading.batteryWatts),
      charge => stateOfCharge == null ? null : stateOfCharge * 100,
      capacity => reading.batteryCapacityAh,
      voltage => details['batteryVoltage']?.toDouble(),
      current => details['batteryCurrent']?.toDouble(),
      temperature => details['batteryTemperature']?.toDouble(),
      batteryCharged => _kwh(details['batteryChargedWh']),
      batteryDischarged => _kwh(details['batteryDischargedWh']),
      solarToday => _kwh(details['solarTodayWh']),
      homeToday => _kwh(details['homeTodayWh']),
      gridImportToday => _kwh(details['gridImportTodayWh']),
      gridExportToday => _kwh(details['gridExportTodayWh']),
      homeTotal => _kwh(details['homeTotalWh']),
      gridImportTotal => _kwh(details['gridImportTotalWh']),
      gridExportTotal => _kwh(details['gridExportTotalWh']),
      solarTotal => _kwh(details['solarTotalWh']),
      siteInverterTotal => _kwh(details['siteInverterTotalWh']),
      inverterTotal => _kwh(details['inverterTotalWh']),
      selfSufficiency => _ratio(
        details['homeTodayWh'],
        details['gridImportTodayWh'],
      ),
      selfConsumption => _ratio(
        _generationEstimate(reading),
        details['gridExportTodayWh'],
      ),
    };
  }

  static double? _kwh(num? value) =>
      value == null || !value.isFinite || value < 0 ? null : value / 1000;

  static double? _positive(double? watts, {bool reverse = false}) =>
      watts == null ? null : math.max(0, reverse ? -watts : watts);

  static num? _generationEstimate(EnergyReading reading) {
    final details = reading.details;
    final charged = details['batteryChargedTodayWh'];
    final discharged = details['batteryDischargedTodayWh'];
    // A full day-to-date zero pair is evidence about flows, not installation.
    final noStorageFlow =
        charged == 0 && discharged == 0 ||
        reading.batteryCount == 0 && charged == null && discharged == null;
    if (noStorageFlow && details.containsKey('siteInverterTodayWh')) {
      return details['siteInverterTodayWh'];
    }
    // Legacy PV-based estimate, never substitute an individual AC counter.
    return details['solarTodayWh'];
  }

  // Daily storage and grid totals do not establish simultaneous flows.
  // These are estimates, not evidence of where stored energy came from.
  static double? _ratio(num? total, num? external) =>
      total == null ||
          !total.isFinite ||
          total <= 0 ||
          external == null ||
          !external.isFinite ||
          external < 0 ||
          external > total
      ? null
      : (1 - external / total) * 100;
}
