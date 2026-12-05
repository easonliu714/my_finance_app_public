import 'package:material_ui/material_ui.dart';

/// Presentation gate only. The page action and durable/native fences remain
/// the authorities; this widget never grants permission to dispatch a probe.
class LabMayJuneDualPositiveAction extends StatelessWidget {
  const LabMayJuneDualPositiveAction({
    super.key,
    required this.actionsDisabled,
    required this.pairVerified,
    required this.openVerified,
    required this.probeUnresolved,
    required this.onPressed,
  });

  final bool actionsDisabled;
  final bool pairVerified;
  final bool openVerified;
  final bool probeUnresolved;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.tonal(
    key: const ValueKey<String>('lab-may-june-dual-positive-action'),
    onPressed: actionsDisabled || !pairVerified ||
            !openVerified || probeUnresolved
        ? null : onPressed,
    child: const Text('雙 PDF 隔離正向診斷（指定頁／完整10碼）'),
  );
}
