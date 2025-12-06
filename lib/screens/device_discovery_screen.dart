import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import '../models/device.dart';
import '../widgets/device_tile.dart';
import 'led_control_screen.dart';

class DeviceDiscoveryScreen extends StatefulWidget {
  const DeviceDiscoveryScreen({super.key});

  @override
  State<DeviceDiscoveryScreen> createState() => _DeviceDiscoveryScreenState();
}

class _DeviceDiscoveryScreenState extends State<DeviceDiscoveryScreen> {
  bool _isScanning = false;
  List<Device> _devices = const [];
  String? _selectedIp;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(_searchDevices);
  }

  Future<void> _searchDevices() async {
    setState(() {
      _isScanning = true;
      _error = null;
      _devices = [];
    });

    try {
      // Limita el tiempo total de escaneo para no bloquear la UI en redes grandes.
      final discovered = await _discoverByPingSweep().timeout(
        const Duration(seconds: 15),
        onTimeout: () => <Device>[],
      );

      setState(() {
        _devices = discovered;
        _isScanning = false;
      });
    } catch (e) {
      setState(() {
        _error = 'No se pudo completar la busqueda: $e';
        _isScanning = false;
      });
    }
  }

  Future<List<Device>> _discoverByPingSweep({int port = 5000}) async {
    // 1) Tomamos la interfaz local y derivamos el rango /24.
    final localAddr = await _pickInterfaceAddress();
    if (localAddr == null) {
      throw Exception('No se encontro una interfaz IPv4 privada');
    }

    final localIp = localAddr.address;
    final base = localIp.split('.').take(3).join('.');

    // 2) Escaneamos 1..254 con un connect corto al puerto SSH (22).
    final candidates = List.generate(254, (i) => '$base.${i + 1}')
        .where((ip) => ip != localIp)
        .toList();

    final devices = <Device>[];
    const concurrency = 30;

    Future<void> probe(String ip) async {
      final ok = await _canConnect(ip, port, const Duration(milliseconds: 450));
      if (ok) {
        devices.add(Device(name: 'Dispositivo en $ip', ip: ip, isRaspberry: true));
      }
    }

    // Ejecuta en lotes para no saturar la red/CPU.
    for (var i = 0; i < candidates.length; i += concurrency) {
      final slice = candidates.skip(i).take(concurrency);
      await Future.wait(slice.map(probe));
    }

    return devices;
  }

  Future<bool> _canConnect(String host, int port, Duration timeout) async {
    try {
      final socket = await Socket.connect(host, port, timeout: timeout);
      socket.destroy();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<InternetAddress?> _pickInterfaceAddress() async {
    final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4);
    for (final iface in interfaces) {
      for (final addr in iface.addresses) {
        final ip = addr.address;
        if (ip.startsWith('192.168.') || ip.startsWith('10.') || ip.startsWith('172.')) {
          return addr;
        }
      }
    }
    return null;
  }

  void _selectDevice(Device device) {
    setState(() {
      _selectedIp = device.ip;
    });
    
    // Navegar a la pantalla de control de LEDs
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LedControlScreen(ipAddress: device.ip),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Buscar Raspberry en la red'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              elevation: 0,
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Escanear la red',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _isScanning ? null : _searchDevices,
                            icon: const Icon(Icons.search),
                            label: Text(_isScanning ? 'Buscando...' : 'Buscar dispositivos'),
                          ),
                        ),
                        if (_isScanning) ...[
                          const SizedBox(width: 12),
                          const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_selectedIp != null)
              Card(
                elevation: 0,
                color: Theme.of(context).colorScheme.primaryContainer,
                child: ListTile(
                  title: const Text('IP seleccionada'),
                  subtitle: Text(_selectedIp!),
                  trailing: const Icon(Icons.check_circle, color: Colors.green),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Expanded(child: _buildDeviceList()),
          ],
        ),
      ),
    );
  }

  Widget _buildDeviceList() {
    if (_isScanning && _devices.isEmpty) {
      return const Center(child: Text('Buscando dispositivos...'));
    }

    if (_devices.isEmpty) {
      return const Center(child: Text('Sin resultados aun. Inicia una busqueda.'));
    }

    return ListView.separated(
      itemCount: _devices.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final device = _devices[index];
        return DeviceTile(
          device: device,
          selectedIp: _selectedIp,
          onTap: () => _selectDevice(device),
        );
      },
    );
  }
}
