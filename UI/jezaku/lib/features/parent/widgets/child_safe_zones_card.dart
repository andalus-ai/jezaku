import 'package:material_ui/material_ui.dart';
import 'package:jejaku/features/parent/models/child_account.dart';
import 'package:jejaku/features/parent/presentation/parent_dashboard_presentation.dart';

/// The child's geofences with a button to add another.
class ChildSafeZonesCard extends StatelessWidget {
  const ChildSafeZonesCard({
    super.key,
    required this.child,
    required this.onAddGeofence,
  });

  final ChildAccount child;
  final VoidCallback onAddGeofence;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          ListTile(
            title: const Text(
              'Geofences',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            trailing: IconButton(
              tooltip: 'Add geofence',
              icon: const Icon(Icons.add_location_alt_outlined),
              onPressed: onAddGeofence,
            ),
          ),
          for (final zone in child.safeZones)
            ListTile(
              leading: Icon(
                zone.type == GeoFenceType.safe
                    ? Icons.shield_outlined
                    : Icons.warning_amber,
                semanticLabel: geofenceTypeLabel(zone.type),
              ),
              title: Text(zone.name),
              subtitle: Text(geofenceRadiusLabel(zone)),
            ),
        ],
      ),
    );
  }
}
