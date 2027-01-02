class EnergyReading {
  const EnergyReading({
    required this.serial,
    required this.inverterAcWatts,
    this.deviceName,
    this.firmwareVersion,
    this.solarWatts,
    this.gridWatts,
    this.homeWatts,
    this.batteryWatts,
    this.batteryCharge,
    this.batteryCapacityAh,
    this.batteryCount,
    this.details = const {},
  });

  final String serial;
  final String? deviceName;
  final String? firmwareVersion;

  /// An EMMA site may report downstream readings without aggregate AC.
  final double? inverterAcWatts;
  final double? solarWatts;

  /// Positive for grid import and negative for export.
  final double? gridWatts;

  /// Household load minus external generation as reported by the inverter.
  final double? homeWatts;

  /// Positive for discharge and negative for charge.
  final double? batteryWatts;

  final double? batteryCharge;
  final double? batteryCapacityAh;
  final int? batteryCount;
  final Map<String, num> details;

  bool get atDischargeLimit {
    final limit = details['batteryCutoffPercent'];
    final charge = batteryCharge;
    return batteryWatts == 0 &&
        charge != null &&
        limit != null &&
        limit > 0 &&
        limit <= 20 &&
        charge <= limit / 100;
  }

  Map<String, Object?> toJson() => {
    'serial': serial,
    'deviceName': deviceName,
    'firmwareVersion': firmwareVersion,
    'inverter': inverterAcWatts,
    'solar': solarWatts,
    'grid': gridWatts,
    'home': homeWatts,
    'battery': batteryWatts,
    'charge': batteryCharge,
    'capacity': batteryCapacityAh,
    'batteryCount': batteryCount,
    'details': details,
  };

  factory EnergyReading.fromJson(Map<String, Object?> json) {
    double? number(String key) {
      final value = json[key];
      if (value == null) return null;
      if (value is! num || !value.isFinite) {
        throw FormatException('Ungültiger Messwert: $key');
      }
      return value.toDouble();
    }

    String? text(String key) {
      final value = json[key];
      if (value == null) return null;
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Ungültiger Gerätetext: $key');
      }
      return value;
    }

    final serial = json['serial'];
    final inverter = number('inverter');
    final details = json['details'];
    if (serial is! String ||
        serial.isEmpty ||
        details is! Map<String, dynamic> ||
        (inverter == null &&
            (!json.containsKey('inverter') ||
                json['deviceName'] != 'Huawei EMMA' ||
                details.isEmpty))) {
      throw const FormatException('Unvollständige Messung.');
    }
    if (details.values.any((value) => value is! num || !value.isFinite)) {
      throw const FormatException('Ungültige Detailmessung.');
    }
    final charge = number('charge');
    if (charge != null && (charge < 0 || charge > 1)) {
      throw const FormatException('Ungültiger Ladezustand.');
    }
    return EnergyReading(
      serial: serial,
      deviceName: text('deviceName'),
      firmwareVersion: text('firmwareVersion'),
      inverterAcWatts: inverter,
      solarWatts: number('solar'),
      gridWatts: number('grid'),
      homeWatts: number('home'),
      batteryWatts: number('battery'),
      batteryCharge: charge,
      batteryCapacityAh: number('capacity'),
      batteryCount: number('batteryCount')?.toInt(),
      details: Map.unmodifiable(details.cast<String, num>()),
    );
  }
}

typedef EnergySample = ({EnergyReading energy, DateTime time});
