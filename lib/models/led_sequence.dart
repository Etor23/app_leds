class LedSequenceEntry {
  final int tiempo;
  final List<bool> leds;

  const LedSequenceEntry({required this.tiempo, required this.leds});

  Map<String, dynamic> toJson() {
    return {
      'tiempo': tiempo,
      'leds': leds,
    };
  }
}
