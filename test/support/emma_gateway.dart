import 'dart:io';

import 'modbus_server.dart';

List<int> _values(List<int> values) => [
  for (final value in values) ...u32(value),
];

Future<ModbusServer> startTestEmmaGateway({
  InternetAddress? bindAddress,
  int? idleSoc,
  int? cutoff,
  List<int>? Function()? cutoffReply,
  List<int>? Function(int unit)? inverterTotalReply,
  int? inverterSoc,
  String inverterSerial = 'INVERTER-TEST',
  List<int> Function()? meterStatusReply,
  int otherStatus = 0,
  int wallboxPower = 110,
  bool missingSitePower = false,
  Map<int, List<int>? Function()> siteReplies = const {},
}) async {
  // Synthetic inventory with a paginated EMMA reply, two inverters,
  // and a charger whose connector address differs from its enclosure.
  final inventory = {
    0x87: [5],
    0x88: '1=SUN2000-TEST;5=2;9=0'.codeUnits,
    0x89: '1=SUN2000-TEST;5=3;9=0'.codeUnits,
    0x8a: '1=SCharger-TEST;5=18;9=0'.codeUnits,
    0x8b: '1=SmartAcGun;5=24;9=18'.codeUnits,
  };
  final registers = {
    0: {
      30000: textRegisters('SmartHEMS', 15),
      30015: textRegisters('SITE-TEST', 10),
      30035: textRegisters('TEST-FIRMWARE', 15),
      if (!missingSitePower)
        30354: _values([1200, 3400, 2000, idleSoc == null ? -200 : 0]),
      30364: u32(1400),
      if (!missingSitePower) 30368: u16(idleSoc ?? 7000),
      30342: u32(140),
      30324: u32(340),
      30326: _values([0, 20]),
      30346: u32(240),
      31639: _values([23000, 23100, 23200, 0, 0, 0, 10, 20, 30, 2000]),
      30804: u16(1),
    },
    2: {
      37762: u16(otherStatus),
      32080: u32(600),
      32064: u32(500),
      32114: u32(30),
    },
    3: {
      30000: textRegisters('SUN2000-TEST', 15),
      30015: textRegisters(inverterSerial, 10),
      37762: u16(2),
      37765: u32(-300),
      if (inverterSoc != null) 37760: u16(inverterSoc),
      if (cutoff != null) 47082: u16(cutoff),
      32080: u32(800),
      32064: u32(700),
      32114: u32(40),
    },
    18: {
      30500: _values([2280, 2290, 2300, 2000, 260]),
    },
    24: {
      31006: _values([
        ...[3, 1, 0, 2300, 2310, 2320, 160, 160, 160],
        ...[wallboxPower, 2000],
      ]),
    },
  };
  return ModbusServer.start(
    (_, _) => null,
    bindAddress: bindAddress,
    pduReply: (unit, pdu) {
      if (pdu.first == 0x2b) {
        if (unit != 0 || pdu.length != 4 || pdu[1] != 0x0e || pdu[2] != 3) {
          throw StateError('Unexpected EMMA inventory request');
        }
        final page = pdu[3];
        final object = inventory[page]!;
        final more = page < 0x8b;
        return [
          0x2b,
          0x0e,
          3,
          3,
          more ? 255 : 0,
          more ? page + 1 : 0,
          5,
          page,
          object.length,
          ...object,
        ];
      }
      if (pdu.first != 3 || pdu.length != 5) {
        throw StateError('Unexpected EMMA register request');
      }
      final address = (pdu[1] << 8) | pdu[2];
      if (address == 32106 && inverterTotalReply != null) {
        return inverterTotalReply(unit);
      }
      if (unit == 3 && address == 37100 && meterStatusReply != null) {
        return meterStatusReply();
      }
      final override = siteReplies[address];
      if (unit == 0 && override != null) return override();
      if (unit == 3 && address == 47082 && cutoffReply != null) {
        return cutoffReply();
      }
      final data = registers[unit]?[address];
      return data == null
          ? [0x83, address == 37100 ? 3 : 2]
          : [3, data.length, ...data];
    },
  );
}
