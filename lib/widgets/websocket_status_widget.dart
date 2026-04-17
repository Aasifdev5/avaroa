// lib/widgets/websocket_status_widget.dart
// Visual WebSocket Connection Status Indicator

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/reverb_service.dart';
import '../core/constants/api_constants.dart';

final websocketStatusProvider = StreamProvider<WebSocketStatus>((ref) {
  return ReverbService().statusStream;
});

final websocketLogsProvider = StreamProvider<String>((ref) {
  return ReverbService().logs;
});

class WebSocketStatusWidget extends ConsumerStatefulWidget {
  final bool showDetails;
  final VoidCallback? onReconnect;

  const WebSocketStatusWidget({
    super.key,
    this.showDetails = false,
    this.onReconnect,
  });

  @override
  ConsumerState<WebSocketStatusWidget> createState() =>
      _WebSocketStatusWidgetState();
}

class _WebSocketStatusWidgetState extends ConsumerState<WebSocketStatusWidget> {
  bool _expanded = false;
  final List<String> _logs = [];
  StreamSubscription? _logSubscription;

  @override
  void initState() {
    super.initState();
    _logSubscription = ReverbService().logs.listen((log) {
      if (mounted) {
        setState(() {
          _logs.insert(0, log);
          if (_logs.length > 50) _logs.removeLast();
        });
      }
    });
  }

  @override
  void dispose() {
    _logSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final statusAsync = ref.watch(websocketStatusProvider);

    return statusAsync.when(
      data: (status) => _buildStatusCard(status),
      loading: () => _buildStatusCard(WebSocketStatus.connecting),
      error: (_, __) => _buildStatusCard(WebSocketStatus.error),
    );
  }

  Widget _buildStatusCard(WebSocketStatus status) {
    final color = _getStatusColor(status);
    final text = _getStatusText(status);

    return Card(
      margin: const EdgeInsets.all(8),
      color: color.withOpacity(0.1),
      child: InkWell(
        onTap: widget.showDetails
            ? () => setState(() => _expanded = !_expanded)
            : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: color.withOpacity(0.4),
                          blurRadius: 8,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          text,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                        if (status == WebSocketStatus.connected) ...[
                          const SizedBox(height: 2),
                          Text(
                            'Socket: ${ReverbService().socketId ?? 'N/A'}',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (status != WebSocketStatus.connected &&
                      status != WebSocketStatus.connecting)
                    IconButton(
                      icon: const Icon(Icons.refresh, size: 20),
                      onPressed: widget.onReconnect,
                      color: color,
                    ),
                  if (widget.showDetails)
                    Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      size: 20,
                      color: Colors.grey,
                    ),
                ],
              ),
              if (_expanded && widget.showDetails) ...[
                const Divider(height: 16),
                _buildDiagnostics(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDiagnostics() {
    final service = ReverbService();
    final diagnostics = service.getDiagnostics();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildInfoRow('WebSocket URL', ApiConstants.websocketUrl),
        _buildInfoRow(
            'Socket ID', diagnostics['socketId']?.toString() ?? 'N/A'),
        _buildInfoRow('Channels',
            diagnostics['subscribedChannelsCount']?.toString() ?? '0'),
        _buildInfoRow('Status', diagnostics['status']?.toString() ?? 'N/A'),
        _buildInfoRow('Reconnect Attempts',
            diagnostics['reconnectAttempts']?.toString() ?? '0'),
        const SizedBox(height: 8),
        const Text(
          'Recent Logs:',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Container(
          height: 100,
          decoration: BoxDecoration(
            color: Colors.black87,
            borderRadius: BorderRadius.circular(4),
          ),
          child: ListView.builder(
            itemCount: _logs.length,
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                child: Text(
                  _logs[index],
                  style: const TextStyle(
                    fontSize: 9,
                    color: Colors.green,
                    fontFamily: 'monospace',
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: Colors.grey[600],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(WebSocketStatus status) {
    switch (status) {
      case WebSocketStatus.connected:
        return Colors.green;
      case WebSocketStatus.connecting:
        return Colors.orange;
      case WebSocketStatus.reconnecting:
        return Colors.amber;
      case WebSocketStatus.error:
        return Colors.red;
      case WebSocketStatus.disconnected:
        return Colors.grey;
    }
  }

  String _getStatusText(WebSocketStatus status) {
    switch (status) {
      case WebSocketStatus.connected:
        return 'Real-time Connected';
      case WebSocketStatus.connecting:
        return 'Connecting...';
      case WebSocketStatus.reconnecting:
        return 'Reconnecting...';
      case WebSocketStatus.error:
        return 'Connection Error';
      case WebSocketStatus.disconnected:
        return 'Disconnected';
    }
  }
}
