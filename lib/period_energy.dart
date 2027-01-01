import 'energy_archive.dart';
import 'energy_reading.dart';

/// Energy meters whose readings can be added up over several days.
enum EnergyMeter {
  solar('PV-Erzeugung', 'solarTodayWh', 'solarTotalWh'),
  home('Stromverbrauch', 'homeTodayWh', 'homeTotalWh'),
  gridImport('Netzbezug', 'gridImportTodayWh', 'gridImportTotalWh'),
  gridExport('Einspeisung', 'gridExportTodayWh', 'gridExportTotalWh'),
  batteryCharged(
    'Batterie geladen',
    'batteryChargedTodayWh',
    'batteryChargedWh',
  ),
  batteryDischarged(
    'Batterie entladen',
    'batteryDischargedTodayWh',
    'batteryDischargedWh',
  );

  const EnergyMeter(this.label, this._todayKey, this._totalKey);

  final String label;
  final String _todayKey;
  final String _totalKey;

  double? _today(EnergyReading reading) => _valid(reading.details[_todayKey]);

  double? _total(EnergyReading reading) {
    final details = reading.details;
    final total = _valid(details[_totalKey]);
    if (total != null || this != solar) return total;
    // RCT inverters count both PV inputs separately.
    final a = _valid(details['solarInputATotalWh']);
    final b = _valid(details['solarInputBTotalWh']);
    return a == null || b == null ? null : a + b;
  }

  static double? _valid(num? value) =>
      value == null || !value.isFinite || value < 0 ? null : value.toDouble();
}

/// Energy between [from] and [until]. Without [complete], some energy in that
/// interval is known to be missing from [wattHours].
typedef PeriodEnergy = ({
  double wattHours,
  DateTime from,
  DateTime until,
  bool complete,
});

/// Adds up [samples], which must be ordered by time.
///
/// Every recorded day contributes its last daily counter. The lifetime counter
/// supplies the energy between two recorded days, for example while the phone
/// was away. Returns null when the device reports neither counter.
PeriodEnergy? periodEnergy(List<EnergySample> samples, EnergyMeter meter) {
  final days = <_Day>[];
  for (final sample in samples) {
    final today = meter._today(sample.energy);
    if (today == null) continue;
    final time = sample.time.toLocal();
    final start = DateTime(time.year, time.month, time.day);
    if (days.isEmpty || days.last.start != start) days.add(_Day(start));
    final total = meter._total(sample.energy);
    days.last
      ..last = time
      ..today = today;
    if (total != null) days.last.totalAtStart = total - today;
  }
  if (days.isEmpty) return _lifetimeDifference(samples, meter);

  var wattHours = days.first.today;
  var complete = true;
  for (var index = 1; index < days.length; index++) {
    final previous = days[index - 1];
    final day = days[index];
    wattHours += day.today;
    final before = previous.totalAtEnd;
    final after = day.totalAtEnd;
    if (before != null && after != null && after >= before) {
      // Negative if the device still reported the previous day's counter.
      wattHours += day.totalAtStart! - before;
    } else if (previous.end != day.start ||
        previous.end.difference(previous.last) > _dayEndTolerance) {
      complete = false;
    }
  }
  return (
    wattHours: wattHours,
    from: days.first.start,
    until: days.last.last,
    complete: complete,
  );
}

/// Background samples may be up to 20 minutes apart, see
/// [EnergyArchive.hasGap].
const _dayEndTolerance = Duration(minutes: 20);

class _Day {
  _Day(this.start);

  final DateTime start;
  late DateTime last;
  late double today;
  double? totalAtStart;

  DateTime get end => DateTime(start.year, start.month, start.day + 1);

  double? get totalAtEnd => totalAtStart == null ? null : totalAtStart! + today;
}

/// RCT inverters have no daily battery counters, so only the energy since the
/// first sample is known.
PeriodEnergy? _lifetimeDifference(
  List<EnergySample> samples,
  EnergyMeter meter,
) {
  DateTime? from;
  late DateTime until;
  late double previous;
  var wattHours = 0.0;
  var complete = true;
  for (final sample in samples) {
    final total = meter._total(sample.energy);
    if (total == null) continue;
    final time = sample.time.toLocal();
    if (from == null) {
      from = time;
    } else if (total >= previous) {
      wattHours += total - previous;
    } else {
      complete = false; // The counter was reset.
    }
    previous = total;
    until = time;
  }
  // A single reading is no measured period.
  return from == null || !until.isAfter(from)
      ? null
      : (wattHours: wattHours, from: from, until: until, complete: complete);
}
