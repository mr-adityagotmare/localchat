// lib/services/lan_service.dart

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/models.dart';

typedef PacketHandler = void Function(
  Packet packet,
  String fromIp,
);

class LanService {
  LanService._();

  static final LanService instance =
      LanService._();

  static const int tcpPort = 4040;
  static const int udpPort = 4041;

  String? localId;
  String? localName;

  ServerSocket? _server;
  RawDatagramSocket? _udp;

  // SINGLE ACTIVE SOCKET
  Socket? _socket;

  final Set<String> _discoveredIps = {};

  Timer? _heartbeatTimer;
  Timer? _discoveryTimer;

  PacketHandler? onPacketReceived;

  void Function(
    String ip,
    String id,
    String name,
  )? onPeerDiscovered;

  void Function(String ip)?
      onPeerDisconnected;

  bool get isRunning => _server != null;

  List<String> get connectedIps {
    if (_socket == null) {
      return [];
    }

    return [
      _socket!.remoteAddress.address,
    ];
  }

  // =====================================================
  // START
  // =====================================================

  Future<void> start(
    String id,
    String name,
  ) async {
    if (isRunning) {
      localId = id;
      localName = name;
      return;
    }

    localId = id;
    localName = name;

    print("LAN STARTING");

    await _startTcpServer();

    await _startUdp();

    _startHeartbeat();

    print("LAN STARTED");
  }

  // =====================================================
  // STOP
  // =====================================================

  Future<void> stop() async {
    _heartbeatTimer?.cancel();
    _discoveryTimer?.cancel();

    _heartbeatTimer = null;
    _discoveryTimer = null;

    try {
      _broadcastPresence(false);
    } catch (_) {}

    try {
      _socket?.destroy();
    } catch (_) {}

    _socket = null;

    await _server?.close();
    _server = null;

    _udp?.close();
    _udp = null;

    _discoveredIps.clear();
  }

  // =====================================================
  // TCP SERVER
  // =====================================================

  Future<void> _startTcpServer() async {
    try {
      _server = await ServerSocket.bind(
        InternetAddress.anyIPv4,
        tcpPort,
        shared: true,
      );

      print(
        "TCP SERVER RUNNING ON $tcpPort",
      );

      _server!.listen((socket) {
        final ip =
            socket.remoteAddress.address;

        print("INCOMING TCP: $ip");

        _socket = socket;

        _listenToSocket(socket, ip);
      });
    } catch (e) {
      print("TCP SERVER ERROR: $e");
    }
  }

  // =====================================================
  // CONNECT TO PEER
  // =====================================================

  Future<bool> connectToPeer(
    String ip,
  ) async {
    try {
      _socket = await Socket.connect(
        ip,
        tcpPort,
        timeout: const Duration(
          seconds: 5,
        ),
      );

      print("CONNECTED TO $ip");

      _listenToSocket(_socket!, ip);

      return true;
    } catch (e) {
      print("CONNECT FAILED: $e");

      return false;
    }
  }

  // =====================================================
  // SOCKET LISTENER
  // =====================================================

  void _listenToSocket(
    Socket socket,
    String ip,
  ) {
    String buffer = '';

    socket.listen(
      (data) {
        buffer += utf8.decode(
          data,
          allowMalformed: true,
        );

        while (buffer.contains('\n')) {
          final idx =
              buffer.indexOf('\n');

          final raw = buffer
              .substring(0, idx)
              .trim();

          buffer =
              buffer.substring(idx + 1);

          if (raw.isEmpty) {
            continue;
          }

          try {
            final json = jsonDecode(raw)
                as Map<String, dynamic>;

            final packet =
                Packet.fromJson(json);

            print(
              "MESSAGE FROM ${packet.senderName}",
            );

            onPacketReceived?.call(
              packet,
              ip,
            );
          } catch (e) {
            print(
              "PACKET PARSE ERROR: $e",
            );
          }
        }
      },
      onDone: () {
        print("DISCONNECTED: $ip");

        _socket = null;

        onPeerDisconnected?.call(ip);
      },
      onError: (e) {
        print("SOCKET ERROR: $e");

        _socket = null;

        onPeerDisconnected?.call(ip);
      },
      cancelOnError: true,
    );
  }

  // =====================================================
  // SEND PACKET
  // =====================================================

  void sendPacket(
    String ip,
    Packet packet,
  ) {
    if (_socket == null) {
      print("NO ACTIVE SOCKET");

      return;
    }

    try {
      final data =
          '${jsonEncode(packet.toJson())}\n';

      print("SENDING: $data");

      _socket!.write(data);

      _socket!.flush();
    } catch (e) {
      print("SEND ERROR: $e");
    }
  }

  // =====================================================
  // BROADCAST PACKET
  // =====================================================

  void broadcastPacket(Packet packet) {
    if (_socket == null) {
      return;
    }

    sendPacket('', packet);
  }

  // =====================================================
  // UDP START
  // =====================================================

  Future<void> _startUdp() async {
    try {
      _udp = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        udpPort,
        reuseAddress: true,
        reusePort: !Platform.isWindows,
      );

      _udp!.broadcastEnabled = true;

      print(
        "UDP LISTENING ON $udpPort",
      );

      _udp!.listen(_onUdpEvent);

      _discoveryTimer = Timer.periodic(
        const Duration(seconds: 3),
        (_) => _broadcastDiscover(),
      );

      _broadcastDiscover();
    } catch (e) {
      print("UDP START ERROR: $e");
    }
  }

  // =====================================================
  // UDP EVENTS
  // =====================================================

  void _onUdpEvent(
    RawSocketEvent event,
  ) {
    if (event != RawSocketEvent.read) {
      return;
    }

    final dg = _udp?.receive();

    if (dg == null) {
      return;
    }

    final senderIp =
        dg.address.address;

    final msg = utf8.decode(
      dg.data,
      allowMalformed: true,
    ).trim();

    print(
      "UDP RECEIVED FROM $senderIp : $msg",
    );

    if (msg == 'DISCOVER_LC') {
      _sendUdpReply(dg.address);
    } else if (msg.startsWith(
      'LC_HERE:',
    )) {
      try {
        final parts = msg
            .substring(8)
            .split('|');

        if (parts.length < 2) {
          return;
        }

        final peerId = parts[0];
        final peerName = parts[1];

        if (peerId == localId) {
          return;
        }

        if (!_discoveredIps.contains(
          senderIp,
        )) {
          _discoveredIps.add(senderIp);

          print(
            "PEER FOUND: $senderIp",
          );

          onPeerDiscovered?.call(
            senderIp,
            peerId,
            peerName,
          );
        }
      } catch (e) {
        print(
          "DISCOVERY PARSE ERROR: $e",
        );
      }
    }
  }

  // =====================================================
  // SEND DISCOVERY
  // =====================================================

  void _broadcastDiscover() {
    try {
      print("SENDING DISCOVERY");

      _udp?.send(
        utf8.encode('DISCOVER_LC'),
        InternetAddress(
          '255.255.255.255',
        ),
        udpPort,
      );
    } catch (e) {
      print(
        "DISCOVERY SEND ERROR: $e",
      );
    }
  }

  // =====================================================
  // SEND UDP REPLY
  // =====================================================

  void _sendUdpReply(
    InternetAddress addr,
  ) {
    try {
      final msg =
          'LC_HERE:$localId|$localName';

      print(
        "SENDING REPLY TO ${addr.address}",
      );

      _udp?.send(
        utf8.encode(msg),
        addr,
        udpPort,
      );
    } catch (e) {
      print("UDP REPLY ERROR: $e");
    }
  }

  // =====================================================
  // HEARTBEAT
  // =====================================================

  void _startHeartbeat() {
    _heartbeatTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _broadcastPresence(true),
    );

    _broadcastPresence(true);
  }

  // =====================================================
  // PRESENCE
  // =====================================================

  void _broadcastPresence(bool online) {
    if (localId == null ||
        localName == null) {
      return;
    }

    broadcastPacket(
      Packet(
        type: 'PRESENCE',
        senderId: localId!,
        senderName: localName!,
        isOnline: online,
      ),
    );
  }
}