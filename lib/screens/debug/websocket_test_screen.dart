// lib/screens/debug/websocket_test_screen.dart
// Full WebSocket Testing & Diagnostics Screen

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/reverb_service.dart';
import '../../services/api_service.dart';
import '../../widgets/websocket_status_widget.dart';
import '../../core/constants/api_constants.dart';

class WebSocketTestScreen extends ConsumerStatefulWidget {
  const WebSocketTestScreen({super.key});

  @override
  ConsumerState<WebSocketTestScreen> createState() =>
      _WebSocketTestScreenState();
}

class _WebSocketTestScreenState extends ConsumerState<WebSocketTestScreen> {
  final ReverbService _reverb = ReverbService();
  String _testResult = '';
  bool _isTesting = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('WebSocket Diagnostics'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _runFullTest,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Status Card
            const WebSocketStatusWidget(showDetails: true),

            const SizedBox(height: 16),

            // Configuration Card
            _buildConfigCard(),

            const SizedBox(height: 16),

            // Test Actions
            _buildTestActions(),

            const SizedBox(height: 16),

            // Test Results
            _buildResultsCard(),
          ],
        ),
      ),
    );
  }

  Widget _buildConfigCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Configuration',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const Divider(),
            _buildConfigRow('WebSocket URL', ApiConstants.websocketUrl),
            _buildConfigRow('API Base URL', ApiConstants.baseUrl),
            _buildConfigRow('App Key', ApiConstants.websocketKey),
            _buildConfigRow('Port', ApiConstants.websocketPort.toString()),
          ],
        ),
      ),
    );
  }

  Widget _buildConfigRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey[600], fontSize: 13),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTestActions() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Test Actions',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const Divider(),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  onPressed: _testConnection,
                  icon: const Icon(Icons.cast_connected),
                  label: const Text('Test Connect'),
                ),
                ElevatedButton.icon(
                  onPressed: _testAuth,
                  icon: const Icon(Icons.security),
                  label: const Text('Test Auth'),
                ),
                ElevatedButton.icon(
                  onPressed: _testSubscribe,
                  icon: const Icon(Icons.notifications),
                  label: const Text('Test Subscribe'),
                ),
                ElevatedButton.icon(
                  onPressed: _disconnect,
                  icon: const Icon(Icons.stop),
                  label: const Text('Disconnect'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Test Results',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                if (_isTesting)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const Divider(),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _testResult.isEmpty
                    ? 'Run a test to see results...'
                    : _testResult,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  color: _testResult.contains('❌') ? Colors.red : Colors.black,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _runFullTest() async {
    setState(() {
      _isTesting = true;
      _testResult = '🧪 Running full WebSocket test...\n\n';
    });

    try {
      // Step 1: Check API connectivity
      _addResult('1️⃣ Testing API connectivity...');
      await ApiService.initialize();
      final isAuth = await ApiService.isAuthenticated();
      _addResult(isAuth ? '   ✅ API Auth OK' : '   ❌ API Not Authenticated');

      if (!isAuth) {
        _addResult('\n⚠️ Please login first');
        return;
      }

      final token = await ApiService.getToken();
      final driverId = await _getDriverId();

      if (driverId == null) {
        _addResult('   ❌ No driver ID found');
        return;
      }

      _addResult('   ✅ Driver ID: $driverId');

      // Step 2: Test WebSocket connection
      _addResult('\n2️⃣ Testing WebSocket connection...');
      _addResult('   URL: ${ApiConstants.websocketUrl}');

      if (!_reverb.isConnected) {
        await _reverb.connect(authToken: token!, driverId: driverId);
        await Future.delayed(const Duration(seconds: 2));
      }

      final diagnostics = _reverb.getDiagnostics();
      _addResult(diagnostics['isConnected'] == true
          ? '   ✅ WebSocket Connected'
          : '   ❌ WebSocket Not Connected');
      _addResult('   Socket ID: ${diagnostics['socketId'] ?? 'N/A'}');

      // Step 3: Test channel subscription
      if (diagnostics['isConnected'] == true) {
        _addResult('\n3️⃣ Testing channel subscription...');
        _reverb.subscribeToDriverChannel(driverId);
        await Future.delayed(const Duration(seconds: 1));

        final channels = _reverb.subscribedChannels;
        _addResult(channels.isNotEmpty
            ? '   ✅ Subscribed to: ${channels.join(', ')}'
            : '   ❌ No channels subscribed');
      }

      _addResult('\n✅ Test completed!');
    } catch (e, stackTrace) {
      _addResult('\n❌ Error: $e');
      _addResult(stackTrace.toString());
    } finally {
      setState(() => _isTesting = false);
    }
  }

  void _addResult(String text) {
    setState(() => _testResult += '$text\n');
  }

  Future<void> _testConnection() async {
    setState(() => _isTesting = true);
    _testResult = '🔌 Testing connection...\n';

    try {
      final token = await ApiService.getToken();
      final driverId = await _getDriverId();

      if (token == null || driverId == null) {
        _addResult('❌ Missing token or driver ID');
        return;
      }

      await _reverb.connect(authToken: token, driverId: driverId);
      await Future.delayed(const Duration(seconds: 2));

      final diagnostics = _reverb.getDiagnostics();
      _addResult(
          diagnostics['isConnected'] == true ? '✅ Connected!' : '❌ Failed');
      _addResult('Socket: ${diagnostics['socketId']}');
      _addResult('Status: ${diagnostics['status']}');
    } catch (e) {
      _addResult('❌ Error: $e');
    } finally {
      setState(() => _isTesting = false);
    }
  }

  Future<void> _testAuth() async {
    setState(() => _isTesting = true);
    _testResult = '🔐 Testing authentication...\n';

    try {
      final response = await ApiService.post(
        ApiConstants.broadcastingAuth,
        {
          'socket_id': _reverb.socketId ?? 'test.123',
          'channel_name': 'private-driver.1',
        },
      );
      _addResult('✅ Auth endpoint reachable');
      _addResult('Response: $response');
    } catch (e) {
      _addResult('❌ Auth failed: $e');
    } finally {
      setState(() => _isTesting = false);
    }
  }

  Future<void> _testSubscribe() async {
    setState(() => _isTesting = true);
    _testResult = '📡 Testing subscription...\n';

    try {
      final driverId = await _getDriverId();
      if (driverId != null) {
        _reverb.subscribeToDriverChannel(driverId);
        _addResult('✅ Subscribe request sent');
        await Future.delayed(const Duration(seconds: 1));
        _addResult('Channels: ${_reverb.subscribedChannels}');
      } else {
        _addResult('❌ Could not get driver ID');
      }
    } catch (e) {
      _addResult('❌ Error: $e');
    } finally {
      setState(() => _isTesting = false);
    }
  }

  void _disconnect() {
    _reverb.disconnect();
    setState(() {
      _testResult = '🔌 Disconnected\n';
    });
  }

  Future<int?> _getDriverId() async {
    try {
      await ApiService.initialize();
      final response = await ApiService.get(ApiConstants.driverProfile);

      debugPrint('Driver profile response: $response');

      // Try different possible response structures
      if (response['success'] == true) {
        final data = response['data'];

        // Try to extract driver ID from various possible paths
        if (data != null) {
          // Path 1: data.profile.id
          if (data['profile'] != null && data['profile']['id'] != null) {
            return data['profile']['id'];
          }
          // Path 2: data.driver.id
          if (data['driver'] != null && data['driver']['id'] != null) {
            return data['driver']['id'];
          }
          // Path 3: data.id
          if (data['id'] != null) {
            return data['id'];
          }
          // Path 4: data.driver_id
          if (data['driver_id'] != null) {
            return data['driver_id'];
          }
        }

        // Path 5: direct response id
        if (response['id'] != null) {
          return response['id'];
        }
      }

      debugPrint('Could not extract driver ID from response');
      return null;
    } catch (e) {
      debugPrint('Error getting driver ID: $e');
      return null;
    }
  }
}
