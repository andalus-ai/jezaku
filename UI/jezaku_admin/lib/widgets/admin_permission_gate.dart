import 'package:material_ui/material_ui.dart';

/// Presentation state for a capability in the admin console.
///
/// Values must come from a trusted, authenticated session/capability response.
/// This widget is an affordance only; every backend request must independently
/// authenticate and authorize the operator and the target resource scope.
enum AdminPermissionState {
  unknown,
  granted,
  denied,
}

class AdminPermissionGate extends StatelessWidget {
  const AdminPermissionGate({
    required this.state,
    required this.permission,
    required this.child,
    this.scopeLabel,
    this.deniedMessage,
    super.key,
  });

  final AdminPermissionState state;
  final String permission;
  final String? scopeLabel;
  final String? deniedMessage;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    switch (state) {
      case AdminPermissionState.granted:
        return child;
      case AdminPermissionState.denied:
        return _GateMessage(
          icon: Icons.lock_outline,
          title: 'Access not permitted',
          message: deniedMessage ??
              'Your current operator grant does not include $permission.',
          scopeLabel: scopeLabel,
        );
      case AdminPermissionState.unknown:
        return _GateMessage(
          icon: Icons.pending_outlined,
          title: 'Permission not verified',
          message:
              'The console cannot verify $permission yet. This capability stays unavailable until a trusted authorization response is available.',
          scopeLabel: scopeLabel,
        );
    }
  }
}

class _GateMessage extends StatelessWidget {
  const _GateMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.scopeLabel,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? scopeLabel;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: colors.onSurfaceVariant),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 5),
                  Text(message),
                  if (scopeLabel != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Scope: $scopeLabel',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
