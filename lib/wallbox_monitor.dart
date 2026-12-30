import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'inverter_discovery.dart';
import 'wallbox_client.dart';
import 'wallbox_adapters.dart';

typedef WallboxReader =
    Future<WallboxReading> Function(String address, {int port, int unitId});

class WallboxConnection {
  const WallboxConnection({
    required this.address,
    this.model = WallboxModel.huawei,
    this.port = 502,
    this.unitId = 0,
  });
  final WallboxModel model;
  final String address;
  final int port;
  final int unitId;
  bool get isValid =>
      isLocalAddress(address) &&
      port > 0 &&
      port <= 65535 &&
      (model == WallboxModel.huawei || unitId == model.unit) &&
      unitId >= 0 &&
      (unitId <= 247 || unitId == 255);
  Map<String, Object> toJson() => {
    'model': model.name,
    'address': address,
    'port': port,
    'unitId': unitId,
  };
  factory WallboxConnection.fromJson(Map data) {
    final address = data['address'];
    final port = data['port'];
    final unit = data['unitId'];
    if (address is! String || port is! int || unit is! int) {
      throw const FormatException('Invalid wallbox connection');
    }
    final model = data.containsKey('model')
        ? WallboxModel.values.where((m) => m.name == data['model']).firstOrNull
        : WallboxModel.huawei;
    if (model == null) throw const FormatException('Unknown wallbox model');
    final config = WallboxConnection(
      model: model,
      address: address,
      port: port,
      unitId: unit,
    );
    if (!config.isValid) {
      throw const FormatException('Invalid wallbox connection');
    }
    return config;
  }
}

class WallboxMonitor extends ChangeNotifier {
  WallboxMonitor({this._read = readHuaweiWallbox});
  static const _preference = 'wallboxConnectionV1';
  final WallboxReader _read;
  WallboxConnection? connection;
  WallboxReading? reading;
  DateTime? lastSuccess;
  String? error;
  String? setupError;
  bool busy = false;
  Completer<void>? _refreshDone;
  bool _disposed = false;

  Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getString(_preference);
      if (_disposed) return;
      if (stored != null) {
        final data = jsonDecode(stored);
        if (data is! Map) {
          throw const FormatException('Invalid wallbox profile');
        }
        connection = WallboxConnection.fromJson(data);
      }
    } on Exception {
      error = 'Die gespeicherte Wallbox konnte nicht geladen werden.';
    }
    _notify();
  }

  Future<bool> connect(WallboxConnection config) => _update(config, save: true);
  Future<void> refresh() async {
    if (connection case final config?) await _update(config);
  }

  Future<bool> _update(WallboxConnection config, {bool save = false}) async {
    if (busy || _disposed || !config.isValid) return false;
    if (save) setupError = null;
    if (!save) _refreshDone = Completer<void>();
    busy = true;
    _notify();
    try {
      final result = await switch (config.model) {
        WallboxModel.huawei => _read(
          config.address,
          port: config.port,
          unitId: config.unitId,
        ),
        WallboxModel.keba => readKeba(config.address, port: config.port),
        WallboxModel.goe => readGoe(config.address, port: config.port),
      };
      if (_disposed) return false;
      if (save) {
        final prefs = await SharedPreferences.getInstance();
        if (!await prefs.setString(_preference, jsonEncode(config.toJson()))) {
          throw Exception('Could not save wallbox');
        }
        if (_disposed) return false;
        connection = config;
      }
      reading = result;
      lastSuccess = DateTime.now();
      error = null;
      return true;
    } on Exception {
      final message = config.model == WallboxModel.goe
          ? 'Keine gültige Antwort. Prüfe Heim-WLAN, IP-Adresse und HTTP API v2 in der go-e App.'
          : 'Wallbox nicht lesbar. Prüfen Sie Heim-WLAN, IP-Adresse und die direkte Modbus-TCP-Freigabe an der Wallbox.';
      if (save) setupError = message;
      // The setup form rebuilds the profile even when no field changed.
      if (!save || mapEquals(config.toJson(), connection?.toJson())) {
        error = message;
      }
      return false;
    } finally {
      _refreshDone?.complete();
      _refreshDone = null;
      busy = false;
      _notify();
    }
  }

  Future<void> restoreConnection(Object? data) async {
    if (data == null) return;
    if (busy || _disposed) throw Exception('Wallbox busy');
    if (data is! Map) throw const FormatException('Invalid wallbox profile');
    final config = WallboxConnection.fromJson(data);
    busy = true;
    _notify();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.setString(_preference, jsonEncode(config.toJson()))) {
        throw Exception('Could not save wallbox');
      }
      if (_disposed) return;
      connection = config;
      reading = null;
      lastSuccess = null;
      error = null;
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> disconnect() async {
    // A periodic refresh can start while the confirmation dialog is open.
    final refresh = _refreshDone;
    if (refresh != null) await refresh.future;
    if (_disposed) return;
    if (busy) throw Exception('Wallbox busy');
    busy = true;
    _notify();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.remove(_preference)) {
        throw Exception('Could not remove wallbox');
      }
      if (_disposed) return;
      connection = null;
      reading = null;
      lastSuccess = null;
      error = null;
    } finally {
      busy = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
