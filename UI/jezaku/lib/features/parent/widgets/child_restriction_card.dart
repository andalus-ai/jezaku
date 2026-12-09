import 'package:jejaku/features/parent/models/child_account.dart';
import 'package:material_ui/material_ui.dart';

/// The four safety switches of a child account.
///
/// Stateless: each switch shows what [restrictions] says and reports a change
/// through [onChanged], so the value on screen is always the stored one.
class ChildRestrictionCard extends StatelessWidget {
  const ChildRestrictionCard({
    super.key,
    required this.restrictions,
    required this.onChanged,
  });

  final ChildSafetyRestrictions restrictions;
  final void Function(ChildRestriction restriction, bool enabled) onChanged;

  /// Key of the switch for [restriction], for tests.
  static ValueKey<String> switchKey(ChildRestriction restriction) =>
      ValueKey('child_restriction_${restriction.name}');

  static const _labels = <ChildRestriction, String>{
    ChildRestriction.blockInappropriate: 'Block inappropriate content',
    ChildRestriction.blockStrangers: 'Block unknown people',
    ChildRestriction.requireFriendApproval: 'Require friend approval',
    ChildRestriction.hidePreciseLocation: 'Hide precise location',
  };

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
          for (final restriction in ChildRestriction.values)
            SwitchListTile(
              key: switchKey(restriction),
              title: Text(_labels[restriction]!),
              value: restrictions.isOn(restriction),
              onChanged: (enabled) => onChanged(restriction, enabled),
            ),
        ],
      ),
    );
  }
}
