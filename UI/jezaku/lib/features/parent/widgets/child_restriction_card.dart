import 'package:material_ui/material_ui.dart';

/// The four safety switches of a child account.
class ChildRestrictionCard extends StatelessWidget {
  const ChildRestrictionCard({
    super.key,
    required this.blockInappropriate,
    required this.blockStrangers,
    required this.requireApproval,
    required this.hidePreciseLocation,
    required this.onBlockInappropriateChanged,
    required this.onBlockStrangersChanged,
    required this.onRequireApprovalChanged,
    required this.onHidePreciseLocationChanged,
  });

  final bool blockInappropriate;
  final bool blockStrangers;
  final bool requireApproval;
  final bool hidePreciseLocation;
  final ValueChanged<bool> onBlockInappropriateChanged;
  final ValueChanged<bool> onBlockStrangersChanged;
  final ValueChanged<bool> onRequireApprovalChanged;
  final ValueChanged<bool> onHidePreciseLocationChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          const ListTile(
            title: Text(
              'Safety Restrictions',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          SwitchListTile(
            title: const Text('Block inappropriate content'),
            value: blockInappropriate,
            onChanged: onBlockInappropriateChanged,
          ),
          SwitchListTile(
            title: const Text('Block unknown people'),
            value: blockStrangers,
            onChanged: onBlockStrangersChanged,
          ),
          SwitchListTile(
            title: const Text('Require friend approval'),
            value: requireApproval,
            onChanged: onRequireApprovalChanged,
          ),
          SwitchListTile(
            title: const Text('Hide precise location'),
            value: hidePreciseLocation,
            onChanged: onHidePreciseLocationChanged,
          ),
        ],
      ),
    );
  }
}
