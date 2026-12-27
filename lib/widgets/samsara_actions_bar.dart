import 'package:flutter/material.dart';
import '../services/samsara_launcher.dart';

class SamsaraActionsBar extends StatefulWidget {
const SamsaraActionsBar({
super.key,
required this.routeId,
this.compact = false,
});

final String routeId;
final bool compact;

@override
State<SamsaraActionsBar> createState() => _SamsaraActionsBarState();
}

class _SamsaraActionsBarState extends State<SamsaraActionsBar> {
bool _busy = false;

Future<void> _run(Future<bool> Function() action, String fallbackError) async {
if (_busy) return;
setState(() => _busy = true);
try {
  final ok = await action();
  if (!mounted) return;
  if (!ok) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(fallbackError)),
    );
  }
} catch (e) {
  if (!mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Erreur Samsara : $e')),
  );
} finally {
  if (mounted) setState(() => _busy = false);
}
}

@override
Widget build(BuildContext context) {
final routeButton = FilledButton.icon(
  onPressed: _busy || widget.routeId.trim().isEmpty
      ? null
      : () => _run(
            () => SamsaraLauncher.openDriverRoute(widget.routeId.trim()),
            'Impossible d’ouvrir la tournée dans Samsara Driver.',
          ),
  icon: const Icon(Icons.alt_route, size: 18),
  label: const Text('Tournée'),
);

final fleetButton = OutlinedButton.icon(
  onPressed: _busy
      ? null
      : () => _run(
            SamsaraLauncher.openFleetApp,
            'Impossible d’ouvrir Samsara Fleet.',
          ),
  icon: const Icon(Icons.local_shipping_outlined, size: 18),
  label: const Text('Fleet'),
);

return widget.compact
    ? Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          routeButton,
          const SizedBox(width: 8),
          fleetButton,
        ],
      )
    : Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [routeButton, fleetButton],
      );
}
}
