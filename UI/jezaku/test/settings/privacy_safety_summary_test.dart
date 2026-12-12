import 'package:flutter_test/flutter_test.dart';
import 'package:jejaku/features/settings/models/app_settings.dart';
import 'package:jejaku/features/settings/presentation/privacy_safety_summary.dart';
import 'package:jejaku/l10n/app_localizations_en.dart';
import 'package:jejaku/l10n/app_localizations_id.dart';

AppSettings _settings({
  bool precise = true,
  bool comments = true,
  List<String> blocked = const [],
}) {
  return AppSettings(
    nearbyNotifications: true,
    privateByDefault: false,
    highAccuracyMode: true,
    familyLocationAlerts: true,
    weeklyGuardianDigest: true,
    approvalReminders: true,
    cachedMediaMb: 0,
    sharePreciseLocation: precise,
    commentsEnabledByDefault: comments,
    profileDiscoverable: true,
    blockedAccounts: blocked,
  );
}

void main() {
  final en = AppLocalizationsEn();
  final id = AppLocalizationsId();

  group('blockedAccountsText', () {
    test('counts in English, singular and plural', () {
      expect(blockedAccountsText(en, _settings()), '0 blocked accounts');
      expect(blockedAccountsText(en, _settings(blocked: ['a'])),
          '1 blocked account');
      expect(blockedAccountsText(en, _settings(blocked: ['a', 'b'])),
          '2 blocked accounts');
    });

    test('counts in Indonesian', () {
      expect(blockedAccountsText(id, _settings(blocked: ['a', 'b'])),
          '2 akun diblokir');
    });
  });

  group('privacySafetySummaryText', () {
    test('joins location, comments and blocked accounts', () {
      expect(
        privacySafetySummaryText(en, _settings(blocked: ['a', 'b'])),
        'Precise location on - Comments on - 2 blocked accounts',
      );
      expect(
        privacySafetySummaryText(
          en,
          _settings(precise: false, comments: false, blocked: ['a']),
        ),
        'Approximate location only - Comments off - 1 blocked account',
      );
    });

    test('reads in Indonesian', () {
      expect(
        privacySafetySummaryText(
          id,
          _settings(precise: false, comments: false, blocked: ['a']),
        ),
        'Hanya lokasi perkiraan - Komentar nonaktif - 1 akun diblokir',
      );
    });
  });
}
