class EnergyReading {
  const EnergyReading({
    required this.serial,
    required this.inverterAcWatts,
    this.siteSerial,
    this.inverterSerials = const {},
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

  /// Automatic EMMA only: the gateway, distinct from the profile inverter.
  final String? siteSerial;
  final Map<String, String> inverterSerials;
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

  // Older automatic samples have only site or separated inverter details.
  bool get isEmmaSite =>
      deviceName == 'Huawei EMMA' ||
      siteSerial != null ||
      details['emmaIdentified'] == 1 ||
      details.containsKey('emmaReportedHomeTotalWh') ||
      details.containsKey('siteInverterWatts') ||
      details.containsKey('siteInverterTodayWh') ||
      details.containsKey('siteInverterTotalWh') ||
      details.containsKey('inverterSolarWatts') ||
      details.containsKey('inverterBatteryWatts') ||
      details.containsKey('inverterBatteryCharge') ||
      details.containsKey('solarTotalWh');

  /// Local comparison key for site counters, never a diagnostic label.
  String? get counterSource {
    if (isEmmaSite) {
      final gateway = deviceName == 'Huawei EMMA' ? serial : siteSerial;
      return gateway == null || gateway.trim().isEmpty ? null : 'emma:$gateway';
    }
    // A SUN2000 alone does not establish a household or battery counter.
    if (deviceName?.startsWith('SUN2000') == true) return null;
    return 'rct:$serial';
  }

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
    'siteSerial': ?siteSerial,
    if (inverterSerials.isNotEmpty) 'inverterSerials': inverterSerials,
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
    final units = json['inverterSerials'] ?? const <String, String>{};
    if (units is! Map<String, dynamic> ||
        units.values.any((id) => id is! String || id.trim().isEmpty)) {
      throw const FormatException('Ungültige Gerätekennung.');
    }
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
      siteSerial: text('siteSerial'),
      inverterSerials: Map<String, String>.unmodifiable(units),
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
