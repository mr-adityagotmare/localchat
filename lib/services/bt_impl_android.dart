// lib/services/bt_impl_android.dart
import 'dart:convert';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import '../models/models.dart';
import 'bluetooth_service.dart';

BtServiceBase createBtService() => _BtNative();

class _BtNative implements BtServiceBase {
  final FlutterBluetoothSerial _bt = FlutterBluetoothSerial.instance;
  BluetoothConnection? _connection;
  @override String? connectedAddress;
  @override String? connectedName;
  @override BtPacketHandler? onPacketReceived;
  @override void Function()? onConnected;
  @override void Function()? onDisconnected;

  @override bool get isConnected => _connection?.isConnected == true;

  @override
  Future<List<BluetoothDevice>> getPairedDevices() async {
    try { return await _bt.getBondedDevices(); } catch (_) { return []; }
  }

  @override
  Future<bool> connect(String address, String name) async {
    try {
      _connection = await BluetoothConnection.toAddress(address);
      connectedAddress = address; connectedName = name;
      _listen(); onConnected?.call();
      return true;
    } catch (_) { return false; }
  }

  void _listen() {
    String buffer = '';
    _connection?.input?.listen(
      (data) {
        buffer += utf8.decode(data);
        while (buffer.contains('\n')) {
          final idx = buffer.indexOf('\n');
          final raw = buffer.substring(0, idx).trim();
          buffer = buffer.substring(idx + 1);
          if (raw.isEmpty) continue;
          try {
            final json = jsonDecode(raw) as Map<String, dynamic>;
            onPacketReceived?.call(Packet.fromJson(json));
          } catch (_) {}
        }
      },
      onDone: () { connectedAddress = null; connectedName = null; onDisconnected?.call(); },
    );
  }

  @override
  void sendPacket(Packet packet) {
    if (_connection == null) return;
    try { _connection!.output.add(utf8.encode('${jsonEncode(packet.toJson())}\n')); } catch (_) {}
  }

  @override Future<void> disconnect() async {
    await _connection?.close();
    _connection = null; connectedAddress = null; connectedName = null;
  }

  @override Future<bool> isBluetoothEnabled() async => await _bt.isEnabled ?? false;
  @override Future<void> enableBluetooth() async => await _bt.requestEnable();
}