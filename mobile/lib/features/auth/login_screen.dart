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
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _passwordFocus = FocusNode();

  bool _submitting = false;
  bool _obscurePassword = true;
  String? _errorMessage;
  bool _errorIsNetwork = false;

  @override
  void dispose() {
    _emailController.dispose();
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
            email: _emailController.text,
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
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: DsEntrance(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Align(
                      alignment: Alignment.centerRight,
                      child: LanguageSelector(compact: true),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: <Widget>[
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: <Color>[ds.heroEnd, ds.heroStart],
                            ),
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: const Icon(
                            Icons.handyman_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: ds.accentSoft,
                            borderRadius: BorderRadius.circular(ds.radiusFull),
                            border: Border.all(color: ds.accentBorder),
                          ),
                          child: Text(
                            l10n.signInEyebrow,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: ds.accentText,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    Text(l10n.signInTitle, style: theme.textTheme.displaySmall),
                    const SizedBox(height: 6),
                    Text(
                      l10n.signInSubtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: ds.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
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
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              TextFormField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                autofillHints: const <String>[
                                  AutofillHints.username,
                                ],
                                enabled: !_submitting,
                                decoration: InputDecoration(
                                  labelText: l10n.universityEmail,
                                  hintText: l10n.emailHint,
                                  prefixIcon: const Icon(
                                    Icons.mail_outline_rounded,
                                  ),
                                ),
                                validator: (String? value) {
                                  final String email = (value ?? '').trim();
                                  if (email.isEmpty) {
                                    return l10n.enterEmail;
                                  }
                                  if (!email.contains('@') ||
                                      !email.contains('.')) {
                                    return l10n.enterValidEmail;
                                  }
                                  return null;
                                },
                                onFieldSubmitted: (_) =>
                                    _passwordFocus.requestFocus(),
                              ),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _passwordController,
                                focusNode: _passwordFocus,
                                obscureText: _obscurePassword,
                                textInputAction: TextInputAction.done,
                                autofillHints: const <String>[
                                  AutofillHints.password,
                                ],
                                enabled: !_submitting,
                                decoration: InputDecoration(
                                  labelText: l10n.passwordLabel,
                                  prefixIcon: const Icon(
                                    Icons.lock_outline_rounded,
                                  ),
                                  suffixIcon: IconButton(
                                    tooltip: _obscurePassword
                                        ? l10n.showPassword
                                        : l10n.hidePassword,
                                    onPressed: () => setState(
                                      () =>
                                          _obscurePassword = !_obscurePassword,
                                    ),
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                                validator: (String? value) {
                                  if (value == null || value.isEmpty) {
                                    return l10n.enterPassword;
                                  }
                                  return null;
                                },
                                onFieldSubmitted: (_) => _submit(),
                              ),
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () =>
                                      context.go('/forgot-password'),
                                  child: Text(l10n.forgotPassword),
                                ),
                              ),
                              const SizedBox(height: 10),
                              DsPressable(
                                onTap: _submitting ? null : _submit,
                                child: SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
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
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: ds.textSecondary,
                          ),
                        ),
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
