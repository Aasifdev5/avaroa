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

  // FIXED: Using broadcast streams properly with single controllers
  final _eventController = StreamController<Map<String, dynamic>>.broadcast();
  final _statusController = StreamController<WebSocketStatus>.broadcast();
  final _logController = StreamController<String>.broadcast();

  Stream<Map<String, dynamic>> get events => _eventController.stream;
  Stream<WebSocketStatus> get statusStream => _statusController.stream;
  Stream<String> get logs => _logController.stream;

  // FIXED: Removed problematic connectionState mapped stream
  // Instead, use direct status checks or listen to statusStream

  bool _connected = false;
  bool _isConnecting = false;
  String? _socketId;

  String? _authToken;
  int? _driverId;

  final Set<String> _channels = {};
  final Map<String, bool> _private = {};

  Timer? _reconnectTimer;
  Timer? _pingTimer;
  Timer? _connectionTimeoutTimer;

  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 15;

  WebSocketStatus _status = WebSocketStatus.disconnected;

  bool get isConnected => _connected;
  bool get isConnecting => _isConnecting;
  String? get socketId => _socketId;
  List<String> get subscribedChannels => _channels.toList();
  WebSocketStatus get currentStatus => _status;

  // ================= CONNECT =================
  Future<void> connect({
    required String authToken,
    required int driverId,
  }) async {
    if (_connected) {
      _log('Ya conectado');
      return;
    }

    if (_isConnecting) {
      _log('Conexión en progreso, ignorando solicitud duplicada');
      return;
    }

    _isConnecting = true;
    _authToken = authToken;
    _driverId = driverId;

    // Cancel any pending reconnect
    _reconnectTimer?.cancel();
    _connectionTimeoutTimer?.cancel();

    _updateStatus(WebSocketStatus.connecting);
    _log('🔌 Conectando a: ${ApiConstants.websocketUrl}');

    try {
      // Clean up existing channel
      await _channel?.sink.close();
      _channel = null;

      // CRITICAL: Connect without Authorization header in WebSocket handshake
      // Reverb/Pusher connects unauthenticated. Auth is done later via HTTP.
      _channel = IOWebSocketChannel.connect(
        Uri.parse(ApiConstants.websocketUrl),
        pingInterval: const Duration(seconds: 30),
      );

      _channel!.stream.listen(
        _onMessage,
        onError: (dynamic error) {
          _log('❌ Stream error: $error');
          _handleConnectionFailure('Stream error');
        },
        onDone: () {
          _log('🔌 Stream cerrado (onDone)');
          _handleDisconnect();
        },
      );

      // CRITICAL: Timeout if server never sends pusher:connection_established
      _connectionTimeoutTimer = Timer(const Duration(seconds: 15), () {
        if (!_connected && _authToken != null) {
          _log('⏱️ Timeout esperando handshake de Reverb');
          _handleConnectionFailure('Handshake timeout');
        }
      });
    } catch (e, stackTrace) {
      _log('❌ Error creando conexión: $e');
      if (kDebugMode) debugPrint(stackTrace.toString());
      _handleConnectionFailure(e.toString());
    }
  }

  void _handleConnectionFailure(String reason) {
    _connectionTimeoutTimer?.cancel();
    _isConnecting = false;
    _connected = false;
    _updateStatus(WebSocketStatus.error);

    // Close broken channel
    _channel?.sink.close();
    _channel = null;

    // Always schedule reconnect, even on first failure
    _scheduleReconnect();
  }

  // ================= MESSAGE HANDLER =================
  void _onMessage(dynamic message) {
    _log('📨 RAW: $message');

    try {
      final data = jsonDecode(message) as Map<String, dynamic>;
      final event = data['event'] as String?;

      _log('🎯 Evento: $event');

      if (event == 'pusher:connection_established') {
        try {
          final rawData = data['data'];
          final socketData = rawData is String
              ? jsonDecode(rawData) as Map<String, dynamic>
              : rawData as Map<String, dynamic>;

          _socketId = socketData['socket_id']?.toString();

          _connected = true;
          _reconnectAttempts = 0;
          _isConnecting = false;
          _connectionTimeoutTimer?.cancel();

          _updateStatus(WebSocketStatus.connected);
          _log('✅ Conectado con socket ID: $_socketId');

          _resubscribe();
          _startPing();
        } catch (e, stackTrace) {
          _log('❌ Error en connection_established: $e');
          if (kDebugMode) debugPrint(stackTrace.toString());
          _handleConnectionFailure('Invalid connection data');
        }
        return;
      }

      if (event == 'pusher_internal:subscription_succeeded') {
        _log('✅ Suscrito a canal: ${data['channel']}');
        return;
      }

      if (event == 'pusher:ping') {
        _send({'event': 'pusher:pong'});
        return;
      }

      if (event != null && data['data'] != null) {
        dynamic decodedData;
        final rawData = data['data'];

        if (rawData is String) {
          try {
            decodedData = jsonDecode(rawData);
          } catch (_) {
            decodedData = rawData;
          }
        } else {
          decodedData = rawData;
        }

        if (!_eventController.isClosed) {
          _eventController.add({
            'event': event,
            'channel': data['channel'],
            'data': decodedData,
          });
        }
      }
    } catch (e, stackTrace) {
      _log('❌ Error parseando mensaje: $e');
      if (kDebugMode) debugPrint(stackTrace.toString());
    }
  }

  // ================= SUBSCRIBE =================
  void subscribeToPublicChannel(String channel) {
    if (channel.startsWith('private-') || channel.startsWith('presence-')) {
      _log('⚠️ Canal privado/presence enviado como público: $channel');
    }

    _channels.add(channel);
    _private[channel] = false;

    if (!_connected) {
      _log('⏳ Encolando suscripción pública: $channel');
      return;
    }

    _send({
      'event': 'pusher:subscribe',
      'data': {'channel': channel}
    });
    _log('📡 Suscribiendo a canal público: $channel');
  }

  Future<void> subscribeToPrivateChannel(String channel) async {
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

    if (_connected) {
      _send({
        'event': 'pusher:unsubscribe',
        'data': {'channel': cleanChannel}
      });
    }

    _log('🚫 Desuscrito: $cleanChannel');
  }

  void _resubscribe() {
    if (_channels.isEmpty) return;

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
    if (_channel == null) {
      _log('⚠️ No se puede enviar: canal nulo');
      return;
    }

    try {
      final json = jsonEncode(data);
      _log('📤 ENVIANDO: $json');
      _channel!.sink.add(json);
    } catch (e) {
      _log('❌ Error enviando: $e');
    }
  }

  // ================= PING =================
  void _startPing() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (_connected) {
          _send({'event': 'pusher:ping'});
        }
      },
    );
    _log('🏓 Ping iniciado');
  }

  void _stopPing() {
    _pingTimer?.cancel();
  }

  // ================= DISCONNECT & RECONNECT =================
  void _handleDisconnect() {
    _connectionTimeoutTimer?.cancel();
    _stopPing();

    final wasConnected = _connected;
    _connected = false;
    _isConnecting = false;
    _socketId = null;

    if (wasConnected) {
      _updateStatus(WebSocketStatus.disconnected);
    }

    // Always schedule reconnect if we have credentials
    if (_authToken != null && _driverId != null) {
      _scheduleReconnect();
    }
  }

  void _scheduleReconnect() {
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      _log('🚫 Máximo reintentos alcanzado ($_maxReconnectAttempts)');
      _updateStatus(WebSocketStatus.error);
      return;
    }

    _reconnectAttempts++;
    // Exponential backoff: 1s, 2s, 4s, 8s... max 30s
    final delay = math.min(
      30,
      math.pow(2, math.min(_reconnectAttempts - 1, 5)).toInt(),
    );

    _log(
        '⏱️ Reconectando en ${delay}s (intento $_reconnectAttempts/$_maxReconnectAttempts)');

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delay), () {
      if (_authToken != null &&
          _driverId != null &&
          !_connected &&
          !_isConnecting) {
        _updateStatus(WebSocketStatus.reconnecting);
        connect(authToken: _authToken!, driverId: _driverId!);
      }
    });
  }

  // ================= STATUS =================
  void _updateStatus(WebSocketStatus status) {
    _status = status;
    if (!_statusController.isClosed) {
      _statusController.add(status);
    }
    _log('Estado cambiado: $status');
  }

  void _log(String msg) {
    final logMsg = '[WS ${DateTime.now().toIso8601String()}] $msg';
    if (kDebugMode) debugPrint(logMsg);
    if (!_logController.isClosed) {
      _logController.add(logMsg);
    }
  }

  // ================= DIAGNOSTICS =================
  Map<String, dynamic> getDiagnostics() {
    return {
      'isConnected': _connected,
      'isConnecting': _isConnecting,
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
    _log('Suscripciones: ${_channels.toList()}');
    _log('Conectado: $_connected');
    _log('Socket ID: $_socketId');
  }

  // ================= LIFECYCLE =================
  /// Soft disconnect. Keeps stream controllers alive for reuse.
  void disconnect() {
    _log('Desconectando (soft)...');
    _reconnectTimer?.cancel();
    _connectionTimeoutTimer?.cancel();
    _stopPing();
    _channel?.sink.close();
    _channel = null;
    _connected = false;
    _isConnecting = false;
    _socketId = null;
    _updateStatus(WebSocketStatus.disconnected);
  }

  /// Hard destroy. Only call on app termination.
  void destroy() {
    disconnect();
    if (!_eventController.isClosed) _eventController.close();
    if (!_statusController.isClosed) _statusController.close();
    if (!_logController.isClosed) _logController.close();
  }

  Map<String, dynamic> checkConnection() => getDiagnostics();
}
