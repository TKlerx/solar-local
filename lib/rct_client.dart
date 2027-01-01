import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'energy_reading.dart';

const _timeout = Duration(seconds: 3);
const _optionalTimeout = Duration(milliseconds: 650);
const _start = 0x2b;
const _escape = 0x2d;
const _serialOid = 0x7924abd9;
const _powerOid = 0x4e49aec5;
const _solarAOid = 0xdb11855b;
const _solarBOid = 0x0cb5d21b;
const _gridOid = 0x91617c58;
const _homeOid = 0x1ac87aa0;
const _batteryPowerOid = 0x400f015b;
const _batteryChargeOid = 0x959930bf;
const _batteryCapacityOid = 0xb57b59bd;
const _batteryCountOid = 0x663f1452;

Future<String> readInverterIdentity(String host) async {
  const connectTimeout = Duration(milliseconds: 150);
  final socket = await Socket.connect(host, 8899, timeout: connectTimeout);
  final reader = _Reader(socket);
  try {
    return await reader.readSerial(_optionalTimeout);
  } finally {
    await reader.close();
  }
}

Future<({String serial, double inverterAcWatts})> readInverter(
  String host, {
  int port = 8899,
}) async {
  final reader = await _Reader.connect(host, port);
  try {
    return await reader.readInverter();
  } finally {
    await reader.close();
  }
}

Future<EnergyReading> readEnergyFlow(String host, {int port = 8899}) async {
  final reader = await _Reader.connect(host, port);
  try {
    final inverter = await reader.readInverter();
    final solarA = await reader.optionalNonnegative(_solarAOid);
    final solarB = await reader.optionalNonnegative(_solarBOid);
    final grid = await reader.optionalFloat(_gridOid);
    final home = await reader.optionalFloat(_homeOid);
    final countData = await reader.optional(_batteryCountOid);
    final count = countData?.lengthInBytes == 1 ? countData!.getUint8(0) : null;
    final batteryPower = count == 0
        ? null
        : await reader.optionalFloat(_batteryPowerOid);
    final charge = count == 0
        ? null
        : await reader.optionalFloat(_batteryChargeOid);
    final capacity = count == 0
        ? null
        : await reader.optionalFloat(_batteryCapacityOid);
    final details = <String, num>{
      'solarInputAWatts': ?solarA,
      'solarInputBWatts': ?solarB,
    };
    for (final (name, oid) in const [
      ('homeTodayWh', 0x2f3c1d7d),
      ('gridImportTodayWh', 0x867def7d),
      ('gridExportTodayWh', 0x3c87c4f5),
      ('homeTotalWh', 0xeff4b537),
      ('gridImportTotalWh', 0x62fbe7dc),
      ('gridExportTotalWh', 0x44d4c533),
    ]) {
      // Feed-in counters are signed like grid power (negative is export), see
      // docs/rct-protocol.md. Every other counter must not be negative.
      final value = name.startsWith('gridExport')
          ? (await reader.optionalFloat(oid))?.abs()
          : await reader.optionalNonnegative(oid);
      if (value != null) details[name] = value;
    }
    final inverterTemperature = await reader.optionalFloat(0xf79d41d9);
    if (inverterTemperature != null) {
      details['inverterTemperature'] = inverterTemperature;
    }
    final solarTodayA = await reader.optionalNonnegative(0x2ae703f2);
    final solarTodayB = await reader.optionalNonnegative(0xfbf3ce97);
    if (solarTodayA != null) details['solarInputATodayWh'] = solarTodayA;
    if (solarTodayB != null) details['solarInputBTodayWh'] = solarTodayB;
    if (solarTodayA != null && solarTodayB != null) {
      details['solarTodayWh'] = solarTodayA + solarTodayB;
    }
    if (count != 0) {
      for (final (name, oid) in const [
        ('batteryCurrent', 0x21961b58),
        ('batteryTemperature', 0x902afafb),
      ]) {
        final value = await reader.optionalFloat(oid);
        if (value != null) details[name] = value;
      }
      for (final (name, oid) in const [
        ('batteryVoltage', 0x65eed11b),
        ('batteryChargedWh', 0x5570401b),
        ('batteryDischargedWh', 0xa9033880),
      ]) {
        final value = await reader.optionalNonnegative(oid);
        if (value != null) details[name] = value;
      }
    }
    final state = await reader.optional(0x5f33284e);
    if (state?.lengthInBytes == 1) {
      details['inverterState'] = state!.getUint8(0);
    }
    for (final (name, oid) in const [
      ('inverterTodayWh', 0xbd55905f),
      ('inverterTotalWh', 0xb1ef67ce),
      ('solarInputATotalWh', 0xfc724a9e),
      ('solarInputBTotalWh', 0x68eefd3d),
      ('solarInputAVoltage', 0xb298395d),
      ('solarInputBVoltage', 0x5bb8075a),
      ('gridFrequency', 0x1c4a665f),
    ]) {
      final value = await reader.optionalNonnegative(oid);
      if (value != null) details[name] = value;
    }
    final deviceName = await reader.optionalText(0xebc62737);
    final firmwareVersion = await reader.optionalText(0xddd1c2d0);
    return EnergyReading(
      serial: inverter.serial,
      deviceName: deviceName,
      firmwareVersion: firmwareVersion,
      inverterAcWatts: inverter.inverterAcWatts,
      solarWatts: solarA != null && solarB != null ? solarA + solarB : null,
      gridWatts: grid,
      homeWatts: home,
      batteryWatts: batteryPower,
      batteryCharge: charge != null && charge >= 0 && charge <= 1
          ? charge
          : null,
      batteryCapacityAh: capacity != null && capacity > 0 ? capacity : null,
      batteryCount: count,
      details: Map.unmodifiable(details),
    );
  } finally {
    await reader.close();
  }
}

class _Reader {
  _Reader(this.socket)
    : responses = StreamIterator(socket.expand(_ShortResponses().add));

  final Socket socket;
  final StreamIterator<ByteData> responses;
  Future<bool>? _next;
  bool _closed = false;

  static Future<_Reader> connect(String host, int port) async =>
      _Reader(await Socket.connect(host, port, timeout: _timeout));

  Future<({String serial, double inverterAcWatts})> readInverter() async {
    final serial = await readSerial(_timeout);
    final watts = _float(await read(_powerOid, _timeout));
    if (watts == null) {
      throw const FormatException('Invalid inverter AC power');
    }
    return (serial: serial, inverterAcWatts: watts);
  }

  Future<String> readSerial(Duration timeout) async {
    final serialData = await read(_serialOid, timeout);
    return _decodeText(serialData);
  }

  Future<ByteData> read(int oid, Duration timeout) async {
    socket.add(_readRequest(oid));
    final elapsed = Stopwatch()..start();
    while (elapsed.elapsed < timeout) {
      // Reuse a pending stream read after a timeout so late frames can be
      // discarded by OID without overlapping calls to moveNext.
      final hasResponse = await (_next ??= responses.moveNext()).timeout(
        timeout - elapsed.elapsed,
      );
      _next = null;
      if (!hasResponse) {
        _closed = true;
        throw const FormatException(
          'Connection closed before the RCT response',
        );
      }
      final response = responses.current;
      if (response.getUint32(2) == oid) {
        return ByteData.sublistView(response, 6, response.lengthInBytes - 2);
      }
    }
    throw TimeoutException('No RCT response');
  }

  Future<ByteData?> optional(int oid) async {
    if (_closed) return null;
    try {
      return await read(oid, _optionalTimeout);
    } on TimeoutException {
      return null;
    } on FormatException {
      return null;
    } on SocketException {
      _closed = true;
      return null;
    }
  }

  Future<double?> optionalFloat(int oid) async => _float(await optional(oid));

  Future<double?> optionalNonnegative(int oid) async {
    final value = await optionalFloat(oid);
    return value != null && value >= 0 ? value : null;
  }

  Future<String?> optionalText(int oid) async {
    final data = await optional(oid);
    if (data == null) return null;
    try {
      return _decodeText(data);
    } on FormatException {
      return null;
    }
  }

  Future<void> close() async {
    socket.destroy();
    await responses.cancel();
  }
}

String _decodeText(ByteData data) {
  final bytes = Uint8List.sublistView(data);
  final text = utf8
      .decode(bytes.takeWhile((byte) => byte != 0).toList())
      .trim();
  if (text.isEmpty || text.contains(RegExp(r'[\x00-\x1f\x7f]'))) {
    throw const FormatException('Invalid RCT text');
  }
  return text;
}

double? _float(ByteData? data) {
  if (data == null || data.lengthInBytes != 4) return null;
  final value = data.getFloat32(0);
  return value.isFinite ? value : null;
}

List<int> _readRequest(int oid) {
  final body = ByteData(8)
    ..setUint8(0, 0x01)
    ..setUint8(1, 4)
    ..setUint32(2, oid);
  body.setUint16(6, _crc(body, 6));
  return [
    _start,
    for (final byte in Uint8List.sublistView(body)) ...[
      if (byte == _start || byte == _escape) _escape,
      byte,
    ],
  ];
}

int _crc(ByteData data, int length) {
  var crc = 0xffff;
  for (var index = 0; index < length + length % 2; index++) {
    final byte = index < length ? data.getUint8(index) : 0;
    crc ^= byte << 8;
    for (var bit = 0; bit < 8; bit++) {
      final polynomial = (crc & 0x8000) != 0 ? 0x1021 : 0;
      crc = ((crc << 1) ^ polynomial) & 0xffff;
    }
  }
  return crc;
}

// ponytail: Only standard short responses are needed for these live reads.
// Add long responses when implementing the logger query.
class _ShortResponses {
  final _body = <int>[];
  bool _active = false;
  bool _escaped = false;

  Iterable<ByteData> add(Uint8List chunk) sync* {
    for (final byte in chunk) {
      if (!_escaped && byte == _start) {
        _body.clear();
        _active = true;
        continue;
      }
      if (!_active) continue;
      if (!_escaped && byte == _escape) {
        _escaped = true;
        continue;
      }
      _escaped = false;
      _body.add(byte);
      if (_body.first != 0x05) {
        _active = false;
        continue;
      }
      if (_body.length < 2 || _body.length < _body[1] + 4) continue;
      _active = false;
      if (_body[1] < 4) continue;
      final frame = ByteData.sublistView(Uint8List.fromList(_body));
      final crcOffset = frame.lengthInBytes - 2;
      if (_crc(frame, crcOffset) == frame.getUint16(crcOffset)) yield frame;
    }
  }
}
