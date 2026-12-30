import 'dart:convert';
import 'dart:io';

import 'modbus_tcp.dart';
import 'wallbox_client.dart';

enum WallboxModel {
  huawei('Huawei SCharger', 502, 0),
  goe('go-e Charger · API v2', 80, 0),
  keba('KEBA KeContact P30', 502, 255);

  const WallboxModel(this.label, this.port, this.unit);
  final String label;
  final int port;
  final int unit;
}

const _timeout = Duration(seconds: 3);

// 22 kW is nominal, not a meter limit. See docs/wallboxes.md.
const _maxPowerWatts = 3 * 253 * 32;

// API v2 uses V, A and W. The older /status API uses different scales.
Future<WallboxReading> readGoe(String host, {int port = 80}) async {
  final client = HttpClient()
    ..connectionTimeout = _timeout
    ..findProxy = (_) => 'DIRECT';
  Future<WallboxReading> fetch() async {
    final request = await client.getUrl(
      Uri.http('$host:$port', '/api/status', {'filter': 'nrg'}),
    );
    request.followRedirects = false;
    final response = await request.close();
    if (response.statusCode != 200) {
      throw const FormatException('go-e HTTP status');
    }
    final bytes = <int>[];
    await for (final part in response) {
      if (bytes.length + part.length > 8192) {
        throw const FormatException('Oversized go-e response');
      }
      bytes.addAll(part);
    }
    final data = jsonDecode(utf8.decode(bytes));
    if (data is! Map || data['nrg'] is! List) {
      throw const FormatException('Missing go-e energy data');
    }
    final values = data['nrg'] as List;
    if (values.length != 16) {
      throw const FormatException('Unexpected go-e energy format');
    }
    double? field(int index, int max) {
      final v = values[index];
      return v is num && v >= 0 && v <= max ? v.toDouble() : null;
    }

    final watts = field(11, _maxPowerWatts);
    if (watts == null) throw const FormatException('Invalid go-e power');
    return WallboxReading(
      watts: watts,
      volts: [for (var i = 0; i < 3; i++) field(i, 500)],
      amps: [for (var i = 4; i < 7; i++) field(i, 40)],
    );
  }

  try {
    return await fetch().timeout(_timeout);
  } finally {
    client.close(force: true);
  }
}

// P30 Modbus TCP V1.03 permits one UINT32 per FC03, >500 ms apart.
Future<WallboxReading> readKeba(String host, {int port = 502}) async {
  final socket = await Socket.connect(host, port, timeout: _timeout);
  final reader = ModbusTcpReader(socket, 255, _timeout);
  try {
    final raw = (await reader.read(1020, 2)).getUint32(0);
    if (raw > _maxPowerWatts * 1000) {
      throw const FormatException('Invalid P30 power');
    }
    Future<double?> phase(int address, int scale, int max) async {
      await Future<void>.delayed(const Duration(milliseconds: 550));
      final value = (await reader.optional(address, 2))?.getUint32(0);
      return value != null && value <= max * scale ? value / scale : null;
    }

    return WallboxReading(
      watts: raw / 1000,
      volts: [
        for (final address in [1040, 1042, 1044]) await phase(address, 1, 500),
      ],
      amps: [
        for (final address in [1008, 1010, 1012])
          await phase(address, 1000, 40),
      ],
    );
  } finally {
    await reader.close();
  }
}
