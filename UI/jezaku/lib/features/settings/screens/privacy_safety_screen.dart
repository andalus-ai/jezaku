import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTypography;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/settings/states/settings_providers.dart';
import 'package:jejaku/l10n/l10n.dart';

class PrivacySafetyScreen extends ConsumerWidget {
  const PrivacySafetyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final controller = ref.read(appSettingsProvider.notifier);
    final l10n = context.l10n;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.privacyTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: JzSpacing.xl),
        children: [
          _PrivacySectionHeader(title: l10n.privacySectionSharing),
          SwitchListTile(
            key: const ValueKey('share_precise_location_switch'),
            secondary: const Icon(Icons.location_on_outlined),
            title: Text(l10n.privacyPreciseLocationTitle),
            subtitle: Text(l10n.privacyPreciseLocationSubtitle),
            value: settings.sharePreciseLocation,
            onChanged: controller.setSharePreciseLocation,
          ),
          SwitchListTile(
            key: const ValueKey('comments_default_switch'),
            secondary: const Icon(Icons.mode_comment_outlined),
            title: Text(l10n.privacyCommentsTitle),
            subtitle: Text(l10n.privacyCommentsSubtitle),
            value: settings.commentsEnabledByDefault,
            onChanged: controller.setCommentsEnabledByDefault,
          ),
          SwitchListTile(
            key: const ValueKey('profile_discoverable_switch'),
            secondary: const Icon(Icons.travel_explore_outlined),
            title: Text(l10n.privacyDiscoverableTitle),
            subtitle: Text(l10n.privacyDiscoverableSubtitle),
            value: settings.profileDiscoverable,
            onChanged: controller.setProfileDiscoverable,
          ),
          const Divider(),
          _PrivacySectionHeader(title: l10n.privacySectionBlocked),
          if (settings.blockedAccounts.isEmpty)
            ListTile(
              leading: const Icon(Icons.verified_user_outlined),
              title: Text(l10n.privacyNoBlockedTitle),
              subtitle: Text(l10n.privacyNoBlockedSubtitle),
            )
          else
            for (final account in settings.blockedAccounts)
              ListTile(
                leading: const Icon(Icons.person_off_outlined),
                title: Text(account),
                subtitle: Text(l10n.privacyBlockedAccountSubtitle),
                trailing: TextButton(
                  key: ValueKey('unblock_account_${_accountKey(account)}'),
                  onPressed: () => _unblockAccount(
                    context,
                    controller.unblockAccount,
                    account,
                  ),
                  child: Text(l10n.privacyUnblock),
                ),
              ),
          const Divider(),
          _PrivacySectionHeader(title: l10n.privacySectionReview),
          ListTile(
            leading: Icon(
              settings.privateByDefault
                  ? Icons.lock_outline
                  : Icons.public_outlined,
            ),
            title: Text(l10n.privacyVisibilityTitle),
            subtitle: Text(
              settings.privateByDefault
                  ? l10n.privacyVisibilityPrivate
                  : l10n.privacyVisibilityPublic,
            ),
          ),
          ListTile(
            leading: Icon(
              settings.highAccuracyMode ? Icons.gps_fixed : Icons.gps_not_fixed,
            ),
            title: Text(l10n.privacyPrecisionTitle),
            subtitle: Text(
              settings.highAccuracyMode
                  ? l10n.privacyPrecisionHigh
                  : l10n.privacyPrecisionStandard,
            ),
          ),
        ],
      ),
    );
  }

  void _unblockAccount(
    BuildContext context,
    void Function(String accountName) unblockAccount,
    String account,
  ) {
    unblockAccount(account);
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(content: Text(context.l10n.privacyUnblocked(account))),
      );
  }
}

class _PrivacySectionHeader extends StatelessWidget {
  const _PrivacySectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
      child: Text(
        title,
        style: TextStyle(
          color: Theme.of(context).colorScheme.primary,
          fontSize: JzTypography.label,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

String _accountKey(String account) {
  return account
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
      .replaceAll(RegExp(r'^_|_$'), '');
}
