import 'energy_archive.dart';
import 'energy_reading.dart';
import 'energy_series.dart';

extension CounterHistory on EnergySeries {
  CumulativeCounter? get cumulativeCounter => switch (this) {
    EnergySeries.homeTotal => CumulativeCounter.home,
    EnergySeries.gridImportTotal => CumulativeCounter.gridImport,
    EnergySeries.gridExportTotal => CumulativeCounter.gridExport,
    EnergySeries.solarTotal => CumulativeCounter.solar,
    EnergySeries.siteInverterTotal => CumulativeCounter.siteInverter,
    EnergySeries.inverterTotal => CumulativeCounter.inverter,
    EnergySeries.batteryCharged => CumulativeCounter.batteryCharged,
    EnergySeries.batteryDischarged => CumulativeCounter.batteryDischarged,
    _ => null,
  };

  bool hasHistoryGap(EnergySample previous, EnergySample next) =>
      cumulativeCounter?.interval(previous, next).hasGap ??
      EnergyArchive.hasGap(previous, next);

  Iterable<({DateTime after, DateTime before})> historyGaps(
    List<EnergySample> samples,
  ) {
    final counter = cumulativeCounter;
    if (counter == null) return EnergyArchive.missingIntervals(samples);
    return counter
        .intervals(samples)
        .where((i) => i.hasGap)
        .map((i) => (after: i.after, before: i.before));
  }
}

/// A cadence gap breaks a chart line even if both endpoints establish a
/// whole-span delta. Never attribute that delta to individual missing days.
/// Null energy means the endpoints cannot be compared; zero is measured.
typedef CounterInterval = ({
  DateTime after,
  DateTime before,
  num? wattHours,
  bool hasGap,
});

enum CumulativeCounter {
  home('homeTotalWh'),
  gridImport('gridImportTotalWh'),
  gridExport('gridExportTotalWh'),
  solar('solarTotalWh'),
  siteInverter('siteInverterTotalWh'),
  inverter('inverterTotalWh'),
  batteryCharged('batteryChargedWh'),
  batteryDischarged('batteryDischargedWh');

  const CumulativeCounter(this._key);
  final String _key;

  num? reading(EnergySample sample, {int? inverterUnit}) {
    final key = this == inverter && inverterUnit != null
        ? 'emmaInverter${inverterUnit}TotalWh'
        : _key;
    final value = sample.energy.details[key];
    return value != null && value.isFinite && value >= 0 ? value : null;
  }

  String? _source(EnergyReading reading, int? unit) {
    if (this != inverter) return reading.counterSource;
    if (unit == null) return reading.serial;
    return reading.inverterSerials['$unit'];
  }

  CounterInterval interval(
    EnergySample previous,
    EnergySample next, {
    int? inverterUnit,
  }) {
    final start = reading(previous, inverterUnit: inverterUnit);
    final end = reading(next, inverterUnit: inverterUnit);
    final source = _source(previous.energy, inverterUnit);
    final comparable =
        source != null &&
        source == _source(next.energy, inverterUnit) &&
        next.time.isAfter(previous.time);
    final delta = comparable && start != null && end != null && end >= start
        ? end - start
        : null;
    return (
      after: previous.time,
      before: next.time,
      wattHours: delta,
      hasGap: delta == null || EnergyArchive.hasGap(previous, next),
    );
  }

  /// Input is in archive order. Replayed samples must not rewind the baseline.
  Iterable<CounterInterval> intervals(
    Iterable<EnergySample> samples, {
    int? inverterUnit,
  }) sync* {
    EnergySample? previous;
    for (final sample in samples) {
      if (previous != null) {
        if (!sample.time.isAfter(previous.time)) continue;
        yield interval(previous, sample, inverterUnit: inverterUnit);
      }
      previous = sample;
    }
  }
}
