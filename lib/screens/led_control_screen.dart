import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../models/led_sequence.dart';

class LedControlScreen extends StatefulWidget {
  final String ipAddress;

  const LedControlScreen({super.key, required this.ipAddress});

  @override
  State<LedControlScreen> createState() => _LedControlScreenState();
}

class _LedControlScreenState extends State<LedControlScreen> {
  // Estados de los 5 LEDs: Verde, Azul, Rojo, Blanco, Amarillo
  final List<bool> _ledStates = [false, false, false, false, false];
  
  final List<LedSequenceEntry> _sequence = [];
  int? _lastClickTime;
  Stopwatch? _stopwatch;
  bool _isSending = false;

  final List<LedColor> _colors = [
    LedColor('Verde', Colors.green.shade900, Colors.green.shade300),
    LedColor('Azul', Colors.blue.shade900, Colors.blue.shade300),
    LedColor('Rojo', Colors.red.shade900, Colors.red.shade300),
    LedColor('Blanco', Colors.grey.shade700, Colors.white),
    LedColor('Amarillo', Colors.yellow.shade900, Colors.yellow.shade300),
  ];

  bool get _hasAnyLedOn => _ledStates.any((state) => state);

  void _toggleLed(int index) {
    final currentTime = _stopwatch?.elapsedMilliseconds ?? 0;

    // Si es el primer clic, inicia el cronómetro
    if (_stopwatch == null) {
      _stopwatch = Stopwatch()..start();
      _lastClickTime = 0;
    } else {
      // Registra el tiempo desde el último clic
      final elapsed = currentTime - (_lastClickTime ?? 0);
      _sequence.add(LedSequenceEntry(
        tiempo: elapsed,
        leds: List.from(_ledStates),
      ));
      _lastClickTime = currentTime;
    }

    setState(() {
      _ledStates[index] = !_ledStates[index];
    });
  }

  Future<void> _sendSequence() async {
    if (!_hasAnyLedOn || _sequence.isEmpty) return;

    setState(() => _isSending = true);

    try {
      // Registrar el estado final con el tiempo transcurrido
      final currentTime = _stopwatch?.elapsedMilliseconds ?? 0;
      final elapsed = currentTime - (_lastClickTime ?? 0);
      _sequence.add(LedSequenceEntry(
        tiempo: elapsed,
        leds: List.from(_ledStates),
      ));

      final json = _sequence.map((e) => e.toJson()).toList();
      final url = Uri.parse('http://${widget.ipAddress}:5000/sequence');

      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(json),
      ).timeout(const Duration(seconds: 10));

      if (!mounted) return;

      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Secuencia enviada exitosamente')),
        );
        Navigator.pop(context);
      } else {
        throw Exception('Status ${response.statusCode}');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al enviar: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  void dispose() {
    _stopwatch?.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Control LEDs - ${widget.ipAddress}'),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Spacer(),
            // Fila de botones LED
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(5, (index) {
                final color = _colors[index];
                final isOn = _ledStates[index];
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: ElevatedButton(
                        onPressed: () => _toggleLed(index),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isOn ? color.onColor : color.offColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: EdgeInsets.zero,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isOn ? Icons.lightbulb : Icons.lightbulb_outline,
                              size: 32,
                              color: isOn ? Colors.white : Colors.white70,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              color.name,
                              style: TextStyle(
                                fontSize: 10,
                                color: isOn ? Colors.white : Colors.white70,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
            const Spacer(),
            // Información del timer
            if (_stopwatch != null)
              StreamBuilder(
                stream: Stream.periodic(const Duration(milliseconds: 100)),
                builder: (context, snapshot) {
                  final elapsed = _stopwatch?.elapsedMilliseconds ?? 0;
                  return Text(
                    'Tiempo: ${elapsed}ms',
                    style: Theme.of(context).textTheme.titleMedium,
                  );
                },
              ),
            const SizedBox(height: 24),
            // Botón enviar
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _hasAnyLedOn && !_isSending ? _sendSequence : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                ),
                child: _isSending
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Enviar',
                        style: TextStyle(fontSize: 18),
                      ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class LedColor {
  final String name;
  final Color offColor;
  final Color onColor;

  LedColor(this.name, this.offColor, this.onColor);
}
