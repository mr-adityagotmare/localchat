// lib/services/bluetooth_service.dart

import '../models/models.dart';

import 'bt_impl_stub.dart'
    if (dart.library.android) 'bt_impl_android.dart' as _bt;

typedef BtPacketHandler = void Function(Packet packet);

abstract class BtServiceBase {
  BtPacketHandler? onPacketReceived;
  void Function()? onConnected;
  void Function()? onDisconnected;

  String? get connectedAddress;
  String? get connectedName;
  bool get isConnected;

  Future<List<dynamic>> getPairedDevices();
  Future<bool> isBluetoothEnabled();
  Future<void> enableBluetooth();
  Future<bool> connect(String address, String name);
  void sendPacket(Packet packet);
  Future<void> disconnect();
}

class BtService {
  BtService._();

  static final BtService instance = BtService._();

  final BtServiceBase _delegate = _bt.createBtService();

  set onPacketReceived(BtPacketHandler? h) =>
      _delegate.onPacketReceived = h;

  set onConnected(void Function()? h) =>
      _delegate.onConnected = h;

  set onDisconnected(void Function()? h) =>
      _delegate.onDisconnected = h;

  String? get connectedAddress => _delegate.connectedAddress;

  String? get connectedName => _delegate.connectedName;

  bool get isConnected => _delegate.isConnected;

  Future<List<dynamic>> getPairedDevices() =>
      _delegate.getPairedDevices();

  Future<bool> isBluetoothEnabled() =>
      _delegate.isBluetoothEnabled();

  Future<void> enableBluetooth() =>
      _delegate.enableBluetooth();

  Future<bool> connect(String address, String name) =>
      _delegate.connect(address, name);

  void sendPacket(Packet packet) =>
      _delegate.sendPacket(packet);

  Future<void> disconnect() =>
      _delegate.disconnect();
}