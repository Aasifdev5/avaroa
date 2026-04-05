import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/io.dart';

class ReverbService {
  static final ReverbService _instance = ReverbService._internal();
  factory ReverbService() => _instance;
  ReverbService._internal();

  WebSocketChannel? _channel;
  final _eventController = StreamController<Map<String, dynamic>>.broadcast();

  String? _socketId;
  String? _authToken;
  bool _isConnected = false;

  Stream<Map<String, dynamic>> get events => _eventController.stream;
  bool get isConnected => _isConnected;

  // 🔥 CHANGE THIS BASED ON DEVICE
  String get _wsUrl {
    if (kDebugMode) {
      return 'ws://10.0.2.2:8080/app/i9lcnrvujqjbvvmv6cyn'; // emulator
      // return 'ws://192.168.31.159:8080/app/i9lcnrvujqjbvvmv6cyn'; // real device
    } else {
      return 'wss://yourdomain.com/app/i9lcnrvujqjbvvmv6cyn';
    }
  }

  // CONNECT
  Future<void> connect({required String authToken}) async {
    _authToken = authToken;

    debugPrint('Connecting to: $_wsUrl');

    _channel = IOWebSocketChannel.connect(
      Uri.parse(_wsUrl),
      headers: {
        'Authorization': 'Bearer $authToken',
      },
    );

    _channel!.stream.listen(
      _onMessage,
      onError: (e) {
        debugPrint('WebSocket error: $e');
        _isConnected = false;
        _reconnect();
      },
      onDone: () {
        debugPrint('WebSocket closed');
        _isConnected = false;
        _reconnect();
      },
    );

    // ✅ WAIT UNTIL CONNECTED
    await Future.doWhile(() async {
      await Future.delayed(const Duration(milliseconds: 100));
      return !_isConnected;
    });
  }

  void _onMessage(dynamic message) {
    debugPrint('RAW: $message');

    try {
      final data = jsonDecode(message);

      // ✅ CONNECTED
      if (data['event'] == 'pusher:connection_established') {
        final socketData = jsonDecode(data['data']);
        _socketId = socketData['socket_id'];
        _isConnected = true;

        debugPrint('✅ Connected: $_socketId');
        return;
      }

      final eventName = data['event'];
      final channel = data['channel'];
      final eventData = data['data'] != null ? jsonDecode(data['data']) : null;

      if (eventName != null && eventData != null) {
        _eventController.add({
          'event': eventName,
          'channel': channel,
          'data': eventData,
        });
      }
    } catch (e) {
      debugPrint('Parse error: $e');
    }
  }

  // PUBLIC CHANNEL
  void subscribeToDeliveries() {
    if (!_isConnected) return;

    _send({
      'event': 'pusher:subscribe',
      'data': {
        'channel': 'delivery.requests.all',
      },
    });

    debugPrint('📡 Subscribed to delivery.requests.all');
  }

  // PRIVATE CHANNEL (OPTIONAL)
  Future<void> subscribeToDriverChannel(int driverId) async {
    if (!_isConnected || _socketId == null) return;

    // 👉 Call Laravel /broadcasting/auth here if needed
    final authSignature = ''; // implement API call if private

    _send({
      'event': 'pusher:subscribe',
      'data': {
        'channel': 'private-driver.$driverId',
        'auth': authSignature,
      },
    });

    debugPrint('📡 Subscribed to driver.$driverId');
  }

  void _send(Map<String, dynamic> data) {
    _channel?.sink.add(jsonEncode(data));
  }

  void _reconnect() {
    Future.delayed(const Duration(seconds: 5), () {
      if (_authToken != null) {
        connect(authToken: _authToken!);
      }
    });
  }

  void disconnect() {
    _channel?.sink.close();
    _isConnected = false;
  }
}
