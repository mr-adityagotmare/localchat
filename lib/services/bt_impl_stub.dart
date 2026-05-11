// lib/services/bt_impl_stub.dart

import '../models/models.dart';
import 'bluetooth_service.dart';

class StubBtService implements BtServiceBase {
  @override
  BtPacketHandler? onPacketReceived;

  @override
  void Function()? onConnected;

  @override
  void Function()? onDisconnected;

  @override
  String? get connectedAddress => null;

  @override
  String? get connectedName => null;

  @override
  bool get isConnected => false;

  @override
  Future<bool> connect(String address, String name) async {
    return false;
  }

  @override
  Future<void> disconnect() async {}

  @override
  Future<void> enableBluetooth() async {}

  @override
  Future<List<dynamic>> getPairedDevices() async {
    return [];
  }

  @override
  Future<bool> isBluetoothEnabled() async {
    return false;
  }

  @override
  void sendPacket(Packet packet) {}
}

BtServiceBase createBtService() {
  return StubBtService();
}