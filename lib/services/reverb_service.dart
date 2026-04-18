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
      _log('Ya conectado');
      return;
    }

    _authToken = authToken;
    _driverId = driverId;

    _updateStatus(WebSocketStatus.connecting);
    _log('Conectando a: ${ApiConstants.websocketUrl}');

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

      _log('Canal WebSocket creado');
    } catch (e, stackTrace) {
      _log('Error de conexión: $e');
      debugPrint(stackTrace.toString());
      _scheduleReconnect();
    }
  }

  // ================= MESSAGE HANDLER =================
  void _onMessage(dynamic message) {
    _log('📨 MENSAJE RAW: $message');

    try {
      final data = jsonDecode(message);
      final event = data['event'];

      _log('🎯 Evento: $event');
      _log('📡 Canal: ${data['channel']}');

      if (event == 'pusher:connection_established') {
        final socketData = jsonDecode(data['data']);
        _socketId = socketData['socket_id'];

        _connected = true;
        _reconnectAttempts = 0;

        _updateStatus(WebSocketStatus.connected);
        _log('✅ Conectado con socket ID: $_socketId');

        _resubscribe();
        _startPing();
        return;
      }

      if (event == 'pusher_internal:subscription_succeeded') {
        _log('✅ Suscrito al canal: ${data['channel']}');
        return;
      }

      if (event == 'pusher:ping') {
        _send({'event': 'pusher:pong'});
        return;
      }

      if (event != null && data['data'] != null) {
        dynamic decodedData;

        if (data['data'] is String) {
          try {
            decodedData = jsonDecode(data['data']);
            _log('📦 Datos parseados: $decodedData');
          } catch (e) {
            decodedData = data['data'];
          }
        } else {
          decodedData = data['data'];
        }

        _eventController.add({
          'event': event,
          'channel': data['channel'],
          'data': decodedData,
        });
      }
    } catch (e, stackTrace) {
      _log('❌ Error parseando mensaje: $e');
      debugPrint(stackTrace.toString());
    }
  }

  void _onError(error) {
    _log('❌ Error WebSocket: $error');
    _handleDisconnect();
  }

  void _onDone() {
    _log('🔌 WebSocket cerrado');
    _handleDisconnect();
  }

  // ================= SUBSCRIBE =================
  void subscribeToPublicChannel(String channel) {
    final publicChannel = channel.replaceFirst('private-', '');

    _channels.add(publicChannel);
    _private[publicChannel] = false;

    if (!_connected) {
      _log('⏳ Encolando suscripción pública: $publicChannel');
      return;
    }

    _send({
      'event': 'pusher:subscribe',
      'data': {
        'channel': publicChannel,
      }
    });
    _log('📡 Suscribiendo a canal público: $publicChannel');
  }

  void subscribeToPrivateChannel(String channel) async {
    final privateChannel =
        channel.startsWith('private-') ? channel : 'private-$channel';

    _channels.add(privateChannel);
    _private[privateChannel] = true;

    if (!_connected) {
      _log('⏳ Encolando suscripción privada: $privateChannel');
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

      _log('🔐 Auth respuesta para $privateChannel: $res');

      if (res == null || res['auth'] == null) {
        _log('❌ Auth falló para $privateChannel');
        return;
      }

      _send({
        'event': 'pusher:subscribe',
        'data': {
          'channel': privateChannel,
          'auth': res['auth'],
        }
      });
      _log('🔒 Suscrito a canal privado: $privateChannel');
    } catch (e) {
      _log('❌ Error suscribiendo a $privateChannel: $e');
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

    _log('🚫 Desuscrito: $cleanChannel');
  }

  void _resubscribe() {
    _log('🔄 Re-suscribiendo a ${_channels.length} canales...');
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
    _log('📤 ENVIANDO: $json');
    _channel?.sink.add(json);
  }

  // ================= PING =================
  void _startPing() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _send({'event': 'pusher:ping'}),
    );
    _log('🏓 Ping iniciado');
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

    _log('⏱️ Reconectando en $delay segundos (intento $_reconnectAttempts)');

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
    _log('Estado cambiado: $status');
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
    _log('Suscripciones actuales: ${_channels.toList()}');
    _log('Estado conexión: $_connected');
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
