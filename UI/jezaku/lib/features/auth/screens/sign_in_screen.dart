import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jejaku/features/auth/services/auth_gateway.dart';
import 'package:jejaku/features/auth/states/auth_providers.dart';
import 'package:jejaku/l10n/l10n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:jezaku_ds/jezaku_ds.dart' show JzSpacing, JzTextField;

/// What to tell the user about a failed sign-in. Never says which of the
/// identifier or the password was wrong.
String authFailureMessage(AppLocalizations l10n, AuthFailureReason reason) {
  return switch (reason) {
    AuthFailureReason.invalidCredentials => l10n.authFailureInvalidCredentials,
    AuthFailureReason.network => l10n.authFailureNetwork,
    AuthFailureReason.server => l10n.authFailureServer,
    AuthFailureReason.unavailable => l10n.authFailureUnavailable,
    AuthFailureReason.sessionRejected => l10n.authFailureSessionRejected,
  };
}

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _missingInput = false;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_identifier.text.trim().isEmpty || _password.text.isEmpty) {
      setState(() => _missingInput = true);
      return;
    }
    setState(() => _missingInput = false);
    await ref.read(authControllerProvider.notifier).signIn(
          identifier: _identifier.text,
          password: _password.text,
        );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final error = _missingInput
        ? l10n.signInMissingInput
        : auth.failure == null
            ? null
            : authFailureMessage(l10n, auth.failure!.reason);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(JzSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.view_in_ar_outlined,
                      size: 48,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(height: JzSpacing.lg),
                    Text(
                      l10n.signInTitle,
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: JzSpacing.xl),
                    JzTextField(
                      key: const ValueKey('sign_in_identifier'),
                      controller: _identifier,
                      enabled: !auth.busy,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.username],
                      autocorrect: false,
                      label: l10n.signInIdentifierLabel,
                    ),
                    const SizedBox(height: JzSpacing.lg),
                    JzTextField(
                      key: const ValueKey('sign_in_password'),
                      controller: _password,
                      enabled: !auth.busy,
                      obscureText: !_showPassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      autocorrect: false,
                      enableSuggestions: false,
                      onSubmitted: (_) => _submit(),
                      label: l10n.signInPasswordLabel,
                      suffix: IconButton(
                        key: const ValueKey('sign_in_show_password'),
                        tooltip: _showPassword
                            ? l10n.signInHidePassword
                            : l10n.signInShowPassword,
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: JzSpacing.md),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          error,
                          key: const ValueKey('sign_in_error'),
                          style: TextStyle(color: theme.colorScheme.error),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      key: const ValueKey('sign_in_submit'),
                      onPressed: auth.busy ? null : _submit,
                      child: auth.busy
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                semanticsLabel: l10n.signInInProgress,
                              ),
                            )
                          : Text(l10n.signInSubmit),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
