import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../core/constants/api_constants.dart';
import 'api_service.dart';

enum WebSocketStatus {
  disconnected,
  connecting,
  connected,
  error,
  reconnecting,
}

class ReverbService {
  static final ReverbService _instance = ReverbService._internal();
  factory ReverbService() => _instance;
  ReverbService._internal();

  WebSocketChannel? _channel;

  final _eventController = StreamController<Map<String, dynamic>>.broadcast();
  final _statusController = StreamController<WebSocketStatus>.broadcast();
  final _logController = StreamController<String>.broadcast();

  Stream<Map<String, dynamic>> get events => _eventController.stream;
  Stream<WebSocketStatus> get statusStream => _statusController.stream;
  Stream<String> get logs => _logController.stream;

  Stream<bool> get connectionState =>
      statusStream.map((s) => s == WebSocketStatus.connected);

  bool _connected = false;
  String? _socketId;

  String? _authToken;
  int? _driverId;

  final Set<String> _channels = {};
  final Map<String, bool> _private = {};

  Timer? _reconnectTimer;
  Timer? _pingTimer;

  int _reconnectAttempts = 0;

  WebSocketStatus _status = WebSocketStatus.disconnected;

  bool get isConnected => _connected;
  String? get socketId => _socketId;
  List<String> get subscribedChannels => _channels.toList();

  // ================= CONNECT =================
  Future<void> connect({
    required String authToken,
    required int driverId,
  }) async {
    if (_connected) {
      _log('Already connected');
      return;
    }

    _authToken = authToken;
    _driverId = driverId;

    _updateStatus(WebSocketStatus.connecting);
    _log('Connecting to: ${ApiConstants.websocketUrl}');

    try {
      _channel = IOWebSocketChannel.connect(
        Uri.parse(ApiConstants.websocketUrl),
        headers: {
          'Authorization': 'Bearer $authToken',
          'Accept': 'application/json',
        },
        pingInterval: const Duration(seconds: 20),
      );

      _channel!.stream.listen(
        _onMessage,
        onError: _onError,
        onDone: _onDone,
      );

      _log('WebSocket channel created');
    } catch (e, stackTrace) {
      _log('Connection error: $e');
      debugPrint(stackTrace.toString());
      _scheduleReconnect();
    }
  }

  // ================= MESSAGE HANDLER =================
  void _onMessage(dynamic message) {
    _log('📨 RAW MESSAGE: $message');

    try {
      final data = jsonDecode(message);
      final event = data['event'];

      _log('🎯 Event: $event');
      _log('📡 Channel: ${data['channel']}');

      // Handle connection established
      if (event == 'pusher:connection_established') {
        final socketData = jsonDecode(data['data']);
        _socketId = socketData['socket_id'];

        _connected = true;
        _reconnectAttempts = 0;

        _updateStatus(WebSocketStatus.connected);
        _log('✅ Connected with socket ID: $_socketId');

        _resubscribe();
        _startPing();
        return;
      }

      // Handle subscription success
      if (event == 'pusher_internal:subscription_succeeded') {
        _log('✅ Subscribed to channel: ${data['channel']}');
        return;
      }

      // Handle ping
      if (event == 'pusher:ping') {
        _send({'event': 'pusher:pong'});
        return;
      }

      // Handle application events
      if (event != null && data['data'] != null) {
        dynamic decodedData;

        // Check if data is a string that needs parsing
        if (data['data'] is String) {
          try {
            decodedData = jsonDecode(data['data']);
            _log('📦 Parsed string data: $decodedData');
          } catch (e) {
            decodedData = data['data'];
            _log('⚠️ Could not parse data string, using as is: $e');
          }
        } else {
          decodedData = data['data'];
        }

        _log('📦 App event: $event with data: $decodedData');

        _eventController.add({
          'event': event,
          'channel': data['channel'],
          'data': decodedData,
        });
      }
    } catch (e, stackTrace) {
      _log('❌ Error parsing message: $e');
      debugPrint(stackTrace.toString());
    }
  }

  void _onError(error) {
    _log('❌ WebSocket Error: $error');
    _handleDisconnect();
  }

  void _onDone() {
    _log('🔌 WebSocket closed');
    _handleDisconnect();
  }

  // ================= SUBSCRIBE =================
  void subscribeToPublicChannel(String channel) {
    // Remove any private prefix for public channels
    final publicChannel = channel.replaceFirst('private-', '');

    _channels.add(publicChannel);
    _private[publicChannel] = false;

    if (!_connected) {
      _log('⏳ Queueing public channel subscription: $publicChannel');
      return;
    }

    _send({
      'event': 'pusher:subscribe',
      'data': {
        'channel': publicChannel,
      }
    });
    _log('📡 Subscribing to public channel: $publicChannel');
  }

  void subscribeToPrivateChannel(String channel) async {
    // Ensure private prefix
    final privateChannel =
        channel.startsWith('private-') ? channel : 'private-$channel';

    _channels.add(privateChannel);
    _private[privateChannel] = true;

    if (!_connected) {
      _log('⏳ Queueing private channel subscription: $privateChannel');
      return;
    }

    try {
      final res = await ApiService.post(
        ApiConstants.broadcastingAuth,
        {
          'socket_id': _socketId,
          'channel_name': privateChannel,
        },
      );

      _log('🔐 Auth response for $privateChannel: $res');

      if (res == null || res['auth'] == null) {
        _log('❌ Auth failed for $privateChannel - response: $res');
        return;
      }

      _send({
        'event': 'pusher:subscribe',
        'data': {
          'channel': privateChannel,
          'auth': res['auth'],
        }
      });
      _log('🔒 Subscribed to private channel: $privateChannel');
    } catch (e) {
      _log('❌ Error subscribing to $privateChannel: $e');
    }
  }

  void subscribeToChannel(String channel) {
    if (channel.startsWith('private-') || channel.startsWith('presence-')) {
      subscribeToPrivateChannel(channel);
    } else {
      subscribeToPublicChannel(channel);
    }
  }

  void subscribeToDriverChannel(int driverId) {
    subscribeToPrivateChannel('driver.$driverId');
  }

  void subscribeToTripChannel(int tripId) {
    subscribeToPrivateChannel('delivery.trip.$tripId');
  }

  void unsubscribeFromChannel(String channel) {
    final cleanChannel = channel.replaceFirst('private-', '');
    _channels.remove(cleanChannel);
    _private.remove(cleanChannel);

    _send({
      'event': 'pusher:unsubscribe',
      'data': {'channel': cleanChannel}
    });

    _log('🚫 Unsubscribed: $cleanChannel');
  }

  void _resubscribe() {
    _log('🔄 Resubscribing to ${_channels.length} channels...');
    for (final ch in _channels.toList()) {
      if (_private[ch] == true) {
        subscribeToPrivateChannel(ch);
      } else {
        subscribeToPublicChannel(ch);
      }
    }
  }

  void _send(Map<String, dynamic> data) {
    final json = jsonEncode(data);
    _log('📤 SENDING: $json');
    _channel?.sink.add(json);
  }

  // ================= PING =================
  void _startPing() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _send({'event': 'pusher:ping'}),
    );
    _log('🏓 Ping started');
  }

  void _stopPing() {
    _pingTimer?.cancel();
  }

  // ================= DISCONNECT =================
  void _handleDisconnect() {
    if (!_connected) return;

    _connected = false;
    _updateStatus(WebSocketStatus.disconnected);
    _stopPing();
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _reconnectAttempts++;
    final delay = math.min(30, math.pow(2, _reconnectAttempts).toInt());

    _log('⏱️ Reconnecting in $delay seconds (attempt $_reconnectAttempts)');

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delay), () {
      if (_authToken != null && _driverId != null) {
        _updateStatus(WebSocketStatus.reconnecting);
        connect(
          authToken: _authToken!,
          driverId: _driverId!,
        );
      }
    });
  }

  // ================= STATUS =================
  void _updateStatus(WebSocketStatus status) {
    _status = status;
    _statusController.add(status);
    _log('Status changed: $status');
  }

  void _log(String msg) {
    final logMsg = '[WS ${DateTime.now().toIso8601String()}] $msg';
    debugPrint(logMsg);
    _logController.add(logMsg);
  }

  // ================= DIAGNOSTICS =================
  Map<String, dynamic> getDiagnostics() {
    return {
      'isConnected': _connected,
      'socketId': _socketId,
      'subscribedChannels': _channels.toList(),
      'privateChannels':
          _private.entries.where((e) => e.value).map((e) => e.key).toList(),
      'publicChannels':
          _private.entries.where((e) => !e.value).map((e) => e.key).toList(),
      'status': _status.toString(),
      'reconnectAttempts': _reconnectAttempts,
    };
  }

  void checkSubscriptions() {
    _log('Current subscriptions: ${_channels.toList()}');
    _log('Connection status: $_connected');
    _log('Socket ID: $_socketId');
  }

  // ================= DISPOSE =================
  void dispose() {
    _connected = false;
    _stopPing();
    _reconnectTimer?.cancel();
    _channel?.sink.close();

    _eventController.close();
    _statusController.close();
    _logController.close();
  }

  Map<String, dynamic> checkConnection() {
    return getDiagnostics();
  }

  void disconnect() {
    _connected = false;
    _channel?.sink.close();
    _stopPing();
    _reconnectTimer?.cancel();
    _updateStatus(WebSocketStatus.disconnected);
  }
}
