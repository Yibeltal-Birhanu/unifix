import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme.dart';
import '../../providers/auth_providers.dart';
import '../../widgets/common.dart';
import '../../widgets/language_selector.dart';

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

    return Scaffold(
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[ds.heroEnd.withValues(alpha: 0.14), ds.surfacePage, ds.surfacePage],
                  stops: const <double>[0.0, 0.34, 1.0],
                ),
              ),
            ),
          ),
          Positioned(
            top: -80,
            right: -40,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(shape: BoxShape.circle, color: ds.accentSoft),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: DsEntrance(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          alignment: WrapAlignment.spaceBetween,
                          children: <Widget>[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(colors: <Color>[ds.heroStart, ds.heroEnd]),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(Icons.handyman_rounded, color: Colors.white, size: 22),
                                ),
                                const SizedBox(width: 10),
                                Text(l10n.appName, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                              ],
                            ),
                            const LanguageSelector(compact: true),
                          ],
                        ),
                        const SizedBox(height: 28),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: ds.accentSoft,
                            borderRadius: BorderRadius.circular(ds.radiusFull),
                            border: Border.all(color: ds.accentBorder),
                          ),
                          child: Text(
                            l10n.signInEyebrow,
                            style: theme.textTheme.labelSmall?.copyWith(color: ds.accentText, fontWeight: FontWeight.w700, letterSpacing: 0.7),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(l10n.signInTitle, style: theme.textTheme.displaySmall?.copyWith(fontSize: 34)),
                        const SizedBox(height: 8),
                        Text(l10n.signInSubtitle, style: theme.textTheme.bodyLarge?.copyWith(color: ds.textSecondary, height: 1.45)),
                        const SizedBox(height: 22),
                        if (sessionMessage != null) ...<Widget>[
                          InlineMessage(message: sessionMessage, icon: Icons.info_outline_rounded, tone: InlineTone.info),
                          const SizedBox(height: 14),
                        ],
                        if (_errorMessage != null) ...<Widget>[
                          InlineMessage(
                            message: _errorMessage!,
                            icon: _errorIsNetwork ? Icons.wifi_off_rounded : Icons.error_outline_rounded,
                            tone: InlineTone.error,
                          ),
                          const SizedBox(height: 14),
                        ],
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(22),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(l10n.universityIdOrEmail, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 4),
                                  Text(l10n.identifierHint, style: theme.textTheme.bodySmall?.copyWith(color: ds.textSecondary)),
                                  const SizedBox(height: 18),
                                  TextFormField(
                                    controller: _identifierController,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    autofillHints: const <String>[AutofillHints.username],
                                    enabled: !_submitting,
                                    decoration: InputDecoration(labelText: l10n.universityIdOrEmail, hintText: l10n.identifierHint, prefixIcon: const Icon(Icons.badge_outlined)),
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
                                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                        icon: Icon(_obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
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
                                    child: TextButton(onPressed: () => context.go('/forgot-password'), child: Text(l10n.forgotPassword)),
                                  ),
                                  const SizedBox(height: 8),
                                  DsPressable(
                                    onTap: _submitting ? null : _submit,
                                    child: SizedBox(
                                      width: double.infinity,
                                      child: FilledButton(
                                        onPressed: _submitting ? null : _submit,
                                        child: _submitting
                                            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                                            : Text(l10n.signInButton),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Align(
                                    alignment: Alignment.center,
                                    child: TextButton(
                                      onPressed: _submitting ? null : () => context.go('/register'),
                                      child: Text(l10n.createAccount),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Icon(Icons.verified_user_outlined, size: 16, color: ds.textSecondary),
                            const SizedBox(width: 8),
                            Expanded(child: Text(l10n.signInHelpFooter, style: theme.textTheme.bodySmall?.copyWith(color: ds.textSecondary))),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
