import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme.dart';
import '../../providers/auth_providers.dart';
import '../../widgets/common.dart';
import 'auth_scaffold.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _passwordFocus = FocusNode();

  bool _submitting = false;
  bool _obscurePassword = true;
  String? _errorMessage;
  bool _errorIsNetwork = false;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _errorMessage = null;
      _errorIsNetwork = false;
    });

    try {
      await ref
          .read(authControllerProvider.notifier)
          .login(
            identifier: _identifierController.text,
            password: _passwordController.text,
          );
      // The router redirect moves to /home when auth state changes.
    } on ApiException catch (error) {
      if (!mounted) return;
      final AppStrings l10n = ref.read(stringsProvider);
      setState(() {
        _submitting = false;
        _errorIsNetwork = error.isNetwork;
        _errorMessage = switch (error.statusCode) {
          401 => l10n.wrongCredentials,
          403 when error.code == 'account_pending_approval' =>
            l10n.accountPendingApproval,
          403 when error.code == 'account_rejected' => l10n.accountRejected,
          423 => l10n.accountLocked,
          429 => l10n.tooManyAttemptsWait,
          _ => error.message,
        };
      });
    } catch (_) {
      if (!mounted) return;
      final AppStrings l10n = ref.read(stringsProvider);
      setState(() {
        _submitting = false;
        _errorIsNetwork = false;
        _errorMessage = l10n.somethingWrongTryAgain;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.watch(stringsProvider);
    final String? sessionMessage = ref.watch(authControllerProvider).message;

    return AuthScaffold(
      title: l10n.signInTitle,
      subtitle: l10n.signInSubtitle,
      footer: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.verified_user_outlined, size: 16, color: ds.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.signInHelpFooter,
              style: theme.textTheme.bodySmall?.copyWith(
                color: ds.textSecondary,
              ),
            ),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (sessionMessage != null) ...<Widget>[
              InlineMessage(
                message: sessionMessage,
                icon: Icons.info_outline_rounded,
                tone: InlineTone.info,
              ),
              const SizedBox(height: 14),
            ],
            if (_errorMessage != null) ...<Widget>[
              InlineMessage(
                message: _errorMessage!,
                icon: _errorIsNetwork
                    ? Icons.wifi_off_rounded
                    : Icons.error_outline_rounded,
                tone: InlineTone.error,
              ),
              const SizedBox(height: 14),
            ],
            TextFormField(
              controller: _identifierController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const <String>[AutofillHints.username],
              enabled: !_submitting,
              decoration: InputDecoration(
                labelText: l10n.universityIdOrEmail,
                hintText: l10n.identifierHint,
                prefixIcon: const Icon(Icons.badge_outlined),
              ),
              validator: (String? value) {
                final String identifier = (value ?? '').trim();
                if (identifier.isEmpty) return l10n.enterIdentifier;
                if (identifier.contains('@') && !identifier.contains('.')) {
                  return l10n.enterValidEmail;
                }
                return null;
              },
              onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _passwordController,
              focusNode: _passwordFocus,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              autofillHints: const <String>[AutofillHints.password],
              enabled: !_submitting,
              decoration: InputDecoration(
                labelText: l10n.passwordLabel,
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: _obscurePassword ? l10n.showPassword : l10n.hidePassword,
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
              validator: (String? value) {
                if (value == null || value.isEmpty) return l10n.enterPassword;
                return null;
              },
              onFieldSubmitted: (_) => _submit(),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => context.go('/forgot-password'),
                child: Text(l10n.forgotPassword),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: Colors.white,
                      ),
                    )
                  : Text(l10n.signInButton),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: _submitting ? null : () => context.go('/register'),
              child: Text(l10n.createAccount),
            ),
          ],
        ),
      ),
    );
  }
}
