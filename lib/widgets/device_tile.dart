import 'package:flutter/material.dart';
import '../models/device.dart';

class DeviceTile extends StatelessWidget {
  final Device device;
  final String? selectedIp;
  final VoidCallback onTap;

  const DeviceTile({
    super.key,
    required this.device,
    required this.selectedIp,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = selectedIp == device.ip;

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: device.isRaspberry
            ? Theme.of(context).colorScheme.primaryContainer
            : Theme.of(context).colorScheme.secondaryContainer,
        child: Icon(
          device.isRaspberry ? Icons.memory : Icons.devices,
          color: Theme.of(context).colorScheme.onPrimaryContainer,
        ),
      ),
      title: Text(device.name),
      subtitle: Text(device.ip),
      trailing: Icon(
        isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
        color: isSelected
            ? Theme.of(context).colorScheme.primary
            : Theme.of(context).iconTheme.color,
      ),
      onTap: onTap,
    );
  }
}
