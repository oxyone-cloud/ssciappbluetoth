import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

void main() {
  runApp(const SsciBluetoothApp());
}

class SsciBluetoothApp extends StatelessWidget {
  const SsciBluetoothApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SSCI Bluetooth',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0288D1)),
        useMaterial3: true,
      ),
      home: const BleScannerPage(),
    );
  }
}

class BleScannerPage extends StatefulWidget {
  const BleScannerPage({super.key, this.enableBle = true});

  final bool enableBle;

  @override
  State<BleScannerPage> createState() => _BleScannerPageState();
}

class _BleScannerPageState extends State<BleScannerPage> {
  BluetoothAdapterState _adapterState = BluetoothAdapterState.unknown;
  bool _isScanning = false;
  List<ScanResult> _results = [];
  BluetoothDevice? _connectedDevice;
  List<BluetoothService> _services = [];
  final List<String> _logs = [];
  final Map<String, StreamSubscription<List<int>>> _notifySubs = {};
  final Map<String, String> _charValues = {};

  StreamSubscription<BluetoothAdapterState>? _adapterSub;
  StreamSubscription<bool>? _scanningSub;
  StreamSubscription<List<ScanResult>>? _scanResultsSub;

  @override
  void initState() {
    super.initState();
    if (!widget.enableBle) return;

    try {
      _adapterSub = FlutterBluePlus.adapterState.listen(
        (state) {
          if (!mounted) return;
          setState(() => _adapterState = state);
          _addLog('État adaptateur : ${state.name}');
        },
        onError: (Object e) => _addLog('Erreur adaptateur : $e'),
      );

      _scanningSub = FlutterBluePlus.isScanning.listen(
        (scanning) {
          if (!mounted) return;
          setState(() => _isScanning = scanning);
        },
        onError: (Object e) => _addLog('Erreur état scan : $e'),
      );

      _scanResultsSub = FlutterBluePlus.scanResults.listen(
        (results) {
          if (!mounted) return;
          setState(() => _results = results);
        },
        onError: (Object e) => _addLog('Erreur résultats scan : $e'),
      );
    } catch (e) {
      _addLog('BLE non disponible sur cette plateforme : $e');
    }
  }

  void _addLog(String message) {
    final now = DateTime.now();
    final stamp =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
    if (!mounted) return;
    setState(() {
      _logs.insert(0, '[$stamp] $message');
      if (_logs.length > 60) _logs.removeLast();
    });
  }

  String _formatBytes(List<int> bytes) {
    if (bytes.isEmpty) return '(vide)';
    final hex = bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
        .join(' ');
    final utf8Text = utf8.decode(bytes, allowMalformed: true).trim();
    return utf8Text.isNotEmpty ? '$utf8Text [$hex]' : '[$hex]';
  }

  Future<void> _clearSubscriptions() async {
    for (final sub in _notifySubs.values) {
      await sub.cancel();
    }
    _notifySubs.clear();
    _charValues.clear();
  }

  Future<void> _startScan() async {
    if (!widget.enableBle) {
      _addLog('Mode test : BLE désactivé.');
      return;
    }
    if (_adapterState != BluetoothAdapterState.on) {
      _addLog('Bluetooth désactivé (${_adapterState.name})');
      return;
    }
    try {
      setState(() => _results = []);
      _addLog('Démarrage du scan BLE...');
      await FlutterBluePlus.startScan(timeout: const Duration(seconds: 10));
    } catch (e) {
      _addLog('Erreur scan : $e');
    }
  }

  Future<void> _stopScan() async {
    if (!widget.enableBle) return;
    try {
      await FlutterBluePlus.stopScan();
      _addLog('Scan arrêté.');
    } catch (e) {
      _addLog('Erreur arrêt scan : $e');
    }
  }

  Future<void> _connectDevice(BluetoothDevice device) async {
    try {
      if (_isScanning) {
        await FlutterBluePlus.stopScan();
      }
      await _clearSubscriptions();
      final name = device.platformName.isNotEmpty
          ? device.platformName
          : device.remoteId.str;
      _addLog('Connexion à $name...');
      await device.connect(
        license: License.nonprofit,
        timeout: const Duration(seconds: 12),
      );
      final services = await device.discoverServices();
      if (!mounted) return;
      setState(() {
        _connectedDevice = device;
        _services = services;
      });
      _addLog('Connecté à $name (${services.length} services)');
    } catch (e) {
      _addLog('Erreur connexion : $e');
    }
  }

  Future<void> _disconnectDevice() async {
    final device = _connectedDevice;
    if (device == null) return;
    try {
      await _clearSubscriptions();
      await device.disconnect();
      if (!mounted) return;
      setState(() {
        _connectedDevice = null;
        _services = [];
      });
      _addLog('Déconnecté.');
    } catch (e) {
      _addLog('Erreur déconnexion : $e');
    }
  }

  Future<void> _readCharacteristic(BluetoothCharacteristic c) async {
    try {
      final value = await c.read();
      final formatted = _formatBytes(value);
      setState(() => _charValues[c.uuid.str] = formatted);
      _addLog('Lecture ${c.uuid.str} : $formatted');
    } catch (e) {
      _addLog('Erreur lecture ${c.uuid.str} : $e');
    }
  }

  Future<void> _toggleNotify(BluetoothCharacteristic c) async {
    final key = c.uuid.str;
    try {
      if (_notifySubs.containsKey(key)) {
        await c.setNotifyValue(false);
        await _notifySubs[key]?.cancel();
        _notifySubs.remove(key);
        setState(() {});
        _addLog('Notifications arrêtées sur $key');
      } else {
        await c.setNotifyValue(true);
        final sub = c.lastValueStream.listen((value) {
          final formatted = _formatBytes(value);
          if (!mounted) return;
          setState(() => _charValues[key] = formatted);
          _addLog('Notify $key : $formatted');
        });
        _notifySubs[key] = sub;
        setState(() {});
        _addLog('Abonné aux notifications sur $key');
      }
    } catch (e) {
      _addLog('Erreur notify $key : $e');
    }
  }

  @override
  void dispose() {
    _adapterSub?.cancel();
    _scanningSub?.cancel();
    _scanResultsSub?.cancel();
    for (final sub in _notifySubs.values) {
      sub.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final connected = _connectedDevice;
    return Scaffold(
      appBar: AppBar(
        title: const Text('SSCI Bluetooth (Autonome)'),
        actions: [
          IconButton(
            tooltip: _isScanning ? 'Arrêter le scan' : 'Scanner',
            onPressed: _isScanning ? _stopScan : _startScan,
            icon: Icon(_isScanning ? Icons.stop : Icons.bluetooth_searching),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Adaptateur : ${_adapterState.name.toUpperCase()}'),
                Text('${_results.length} appareil(s)'),
              ],
            ),
          ),
          if (connected != null)
            Expanded(
              flex: 4,
              child: Card(
                margin: const EdgeInsets.all(10),
                child: ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Connecté : ${connected.platformName.isNotEmpty ? connected.platformName : connected.remoteId.str}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _disconnectDevice,
                          icon: const Icon(Icons.link_off),
                          label: const Text('Déconnecter'),
                        ),
                      ],
                    ),
                    const Divider(),
                    for (final s in _services) ...[
                      Text(
                        'Service ${s.uuid}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      for (final c in s.characteristics)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            'Caract. ${c.uuid}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          subtitle: Text(
                            'Valeur : ${_charValues[c.uuid.str] ?? '(aucune)'}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Wrap(
                            spacing: 6,
                            children: [
                              if (c.properties.read)
                                OutlinedButton(
                                  onPressed: () => _readCharacteristic(c),
                                  child: const Text('Lire'),
                                ),
                              if (c.properties.notify || c.properties.indicate)
                                FilledButton.tonal(
                                  onPressed: () => _toggleNotify(c),
                                  child: Text(
                                    _notifySubs.containsKey(c.uuid.str)
                                        ? 'Stop'
                                        : 'Notify',
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            )
          else
            Expanded(
              flex: 3,
              child: _results.isEmpty
                  ? Center(
                      child: Text(
                        _isScanning
                            ? 'Recherche d\'appareils BLE...'
                            : 'Appuyez sur le bouton scan pour rechercher des appareils.',
                      ),
                    )
                  : ListView.builder(
                      itemCount: _results.length,
                      itemBuilder: (context, index) {
                        final r = _results[index];
                        final name = r.device.platformName.isNotEmpty
                            ? r.device.platformName
                            : 'Appareil inconnu';
                        return ListTile(
                          leading: const Icon(Icons.bluetooth),
                          title: Text(name),
                          subtitle: Text(
                            '${r.device.remoteId.str} • RSSI : ${r.rssi} dBm',
                          ),
                          trailing: ElevatedButton(
                            onPressed: () => _connectDevice(r.device),
                            child: const Text('Connecter'),
                          ),
                        );
                      },
                    ),
            ),
          const Divider(height: 1),
          Expanded(
            flex: 2,
            child: ListView.builder(
              padding: const EdgeInsets.all(10),
              itemCount: _logs.length,
              itemBuilder: (context, index) => Text(
                _logs[index],
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
