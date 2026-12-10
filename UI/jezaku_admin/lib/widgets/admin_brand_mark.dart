import 'package:material_ui/material_ui.dart';

/// The Jezaku logo tile shown in the top bar and the sidebar header.
class AdminBrandMark extends StatelessWidget {
  const AdminBrandMark({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(
        Icons.layers_rounded,
        color: Colors.white,
        size: 20,
      ),
    );
  }
}
