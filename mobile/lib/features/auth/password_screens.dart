import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme.dart';
import '../../providers/auth_providers.dart';
import '../../providers/push_providers.dart';
import '../../widgets/common.dart';

/// Password policy mirrored from the API so the user gets immediate feedback.
String? validateNewPassword(String? value, {AppStrings l10n = AppStrings.en}) {
  final String password = value ?? '';
  if (password.length < 9) return l10n.passwordMinChars;
  if (!password.contains(RegExp(r'[A-Z]'))) return l10n.passwordNeedUpper;
  if (!password.contains(RegExp(r'[a-z]'))) return l10n.passwordNeedLower;
  if (!password.contains(RegExp(r'[0-9]'))) return l10n.passwordNeedDigit;
  return null;
}

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();

  bool _submitting = false;
  String? _errorMessage;
  String? _token;

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_submitting || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _errorMessage = null;
      _token = null;
    });
    try {
      final String? token = await ref
          .read(apiClientProvider)
          .forgotPassword(
            _emailController.text,
            universityCode: _codeController.text,
          );
      if (!mounted) return;
      setState(() => _token = token);
    } on ApiException catch (error) {
      if (!mounted) return;
      final l10n = ref.read(stringsProvider);
      setState(() => _errorMessage = l10n.apiMessage(error, fallback: l10n.couldNotSendResetLink));
    } catch (_) {
      if (!mounted) return;
      final AppStrings l10n = ref.read(stringsProvider);
      setState(() => _errorMessage = l10n.couldNotSendResetLink);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.resetPasswordTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(color: ds.surfaceCard, borderRadius: BorderRadius.circular(ds.radiusLg), border: Border.all(color: ds.borderDefault)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l10n.forgotPasswordHeading, style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 8),
                      Text(l10n.forgotPasswordSubtitle, style: theme.textTheme.bodyMedium?.copyWith(color: ds.textSecondary, height: 1.45)),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  if (_errorMessage != null) ...<Widget>[
                    InlineMessage(
                      message: _errorMessage!,
                      icon: Icons.error_outline_rounded,
                      tone: InlineTone.error,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_token != null) ...<Widget>[
                    InlineMessage(
                      message: l10n.devResetTokenNote,
                      icon: Icons.info_outline_rounded,
                      tone: InlineTone.warning,
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: ds.surfaceSunken,
                        borderRadius: BorderRadius.circular(ds.radiusMd),
                        border: Border.all(color: ds.borderDefault),
                      ),
                      child: SelectableText(
                        _token!,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () => context.go(
                          '/reset-password?token=${Uri.encodeComponent(_token!)}',
                        ),
                        child: Text(l10n.continueLabel),
                      ),
                    ),
                    const SizedBox(height: 24),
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
                              enabled: !_submitting,
                              decoration: InputDecoration(
                                labelText: l10n.emailLabel,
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
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _codeController,
                              enabled: !_submitting,
                              textCapitalization: TextCapitalization.characters,
                              decoration: InputDecoration(
                                labelText: l10n.universityCodeOptional,
                                hintText: 'WSU',
                                prefixIcon: const Icon(Icons.school_outlined),
                              ),
                            ),
                            const SizedBox(height: 22),
                            SizedBox(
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
                                    : Text(l10n.sendResetLink),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: () => context.go('/login'),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: Text(l10n.backToSignIn),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key, this.initialToken});

  final String? initialToken;

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _tokenController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _submitting = false;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.initialToken != null) {
      _tokenController.text = widget.initialToken!;
    }
  }

  @override
  void dispose() {
    _tokenController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_submitting || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _errorMessage = null;
    });
    try {
      await ref
          .read(apiClientProvider)
          .resetPassword(_tokenController.text, _passwordController.text);
      if (!mounted) return;
      context.go('/login');
    } on ApiException catch (error) {
      if (!mounted) return;
      final l10n = ref.read(stringsProvider);
      setState(() => _errorMessage = l10n.apiMessage(error, fallback: l10n.couldNotResetPassword));
    } catch (_) {
      if (!mounted) return;
      final AppStrings l10n = ref.read(stringsProvider);
      setState(() => _errorMessage = l10n.couldNotResetPassword);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.chooseNewPasswordTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(color: ds.surfaceCard, borderRadius: BorderRadius.circular(ds.radiusLg), border: Border.all(color: ds.borderDefault)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l10n.chooseNewPasswordTitle, style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 8),
                      Text(l10n.passwordRequirementsHelp, style: theme.textTheme.bodyMedium?.copyWith(color: ds.textSecondary, height: 1.45)),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  if (_errorMessage != null) ...<Widget>[
                    InlineMessage(
                      message: _errorMessage!,
                      icon: Icons.error_outline_rounded,
                      tone: InlineTone.error,
                    ),
                    const SizedBox(height: 16),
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
                              controller: _tokenController,
                              enabled: !_submitting,
                              decoration: InputDecoration(
                                labelText: l10n.resetTokenLabel,
                                prefixIcon: const Icon(Icons.key_outlined),
                              ),
                              validator: (String? value) =>
                                  (value ?? '').trim().isEmpty
                                  ? l10n.enterResetToken
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              enabled: !_submitting,
                              autofillHints: const <String>[
                                AutofillHints.newPassword,
                              ],
                              decoration: InputDecoration(
                                labelText: l10n.newPasswordLabel,
                                prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                ),
                                suffixIcon: IconButton(
                                  tooltip: _obscurePassword
                                      ? l10n.showPassword
                                      : l10n.hidePassword,
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: (String? value) =>
                                  validateNewPassword(value, l10n: l10n),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _confirmController,
                              obscureText: _obscureConfirm,
                              enabled: !_submitting,
                              autofillHints: const <String>[
                                AutofillHints.newPassword,
                              ],
                              decoration: InputDecoration(
                                labelText: l10n.confirmPasswordLabel,
                                prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                ),
                                suffixIcon: IconButton(
                                  tooltip: _obscureConfirm
                                      ? l10n.showPassword
                                      : l10n.hidePassword,
                                  onPressed: () => setState(
                                    () => _obscureConfirm = !_obscureConfirm,
                                  ),
                                  icon: Icon(
                                    _obscureConfirm
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: (String? value) =>
                                  value != _passwordController.text
                                  ? l10n.passwordsDoNotMatch
                                  : null,
                            ),
                            const SizedBox(height: 22),
                            SizedBox(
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
                                    : Text(l10n.setNewPassword),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _currentController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _submitting = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _errorMessage;
  bool _saved = false;

  @override
  void dispose() {
    _currentController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (_submitting || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _errorMessage = null;
      _saved = false;
    });
    try {
      await ref
          .read(apiClientProvider)
          .changePassword(_currentController.text, _passwordController.text);
      // The API revokes every active session, including this one.
      await ref.read(pushNotificationsProvider).unregister();
      await ref.read(authControllerProvider.notifier).logout();
      if (!mounted) return;
      context.go('/login');
    } on ApiException catch (error) {
      if (!mounted) return;
      final l10n = ref.read(stringsProvider);
      setState(() => _errorMessage = l10n.apiMessage(error, fallback: l10n.couldNotChangePassword));
    } catch (_) {
      if (!mounted) return;
      final AppStrings l10n = ref.read(stringsProvider);
      setState(() => _errorMessage = l10n.couldNotChangePassword);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;
    final AppStrings l10n = ref.watch(stringsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.changePasswordTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(color: ds.surfaceCard, borderRadius: BorderRadius.circular(ds.radiusLg), border: Border.all(color: ds.borderDefault)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l10n.changePasswordTitle, style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 8),
                      Text(l10n.changePasswordNotice, style: theme.textTheme.bodyMedium?.copyWith(color: ds.textSecondary, height: 1.45)),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  if (_errorMessage != null) ...<Widget>[
                    InlineMessage(
                      message: _errorMessage!,
                      icon: Icons.error_outline_rounded,
                      tone: InlineTone.error,
                    ),
                    const SizedBox(height: 16),
                  ],
                  if (_saved) ...<Widget>[
                    InlineMessage(
                      message: l10n.passwordChanged,
                      icon: Icons.check_circle_outline_rounded,
                      tone: InlineTone.success,
                    ),
                    const SizedBox(height: 16),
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
                              controller: _currentController,
                              obscureText: _obscureCurrent,
                              enabled: !_submitting,
                              autofillHints: const <String>[
                                AutofillHints.password,
                              ],
                              decoration: InputDecoration(
                                labelText: l10n.currentPasswordLabel,
                                prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                ),
                                suffixIcon: IconButton(
                                  tooltip: _obscureCurrent
                                      ? l10n.showPassword
                                      : l10n.hidePassword,
                                  onPressed: () => setState(
                                    () => _obscureCurrent = !_obscureCurrent,
                                  ),
                                  icon: Icon(
                                    _obscureCurrent
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: (String? value) =>
                                  (value ?? '').isEmpty
                                  ? l10n.enterCurrentPassword
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _passwordController,
                              obscureText: _obscureNew,
                              enabled: !_submitting,
                              autofillHints: const <String>[
                                AutofillHints.newPassword,
                              ],
                              decoration: InputDecoration(
                                labelText: l10n.newPasswordLabel,
                                prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                ),
                                suffixIcon: IconButton(
                                  tooltip: _obscureNew
                                      ? l10n.showPassword
                                      : l10n.hidePassword,
                                  onPressed: () => setState(
                                    () => _obscureNew = !_obscureNew,
                                  ),
                                  icon: Icon(
                                    _obscureNew
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: (String? value) =>
                                  validateNewPassword(value, l10n: l10n),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _confirmController,
                              obscureText: _obscureConfirm,
                              enabled: !_submitting,
                              autofillHints: const <String>[
                                AutofillHints.newPassword,
                              ],
                              decoration: InputDecoration(
                                labelText: l10n.confirmPasswordLabel,
                                prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                ),
                                suffixIcon: IconButton(
                                  tooltip: _obscureConfirm
                                      ? l10n.showPassword
                                      : l10n.hidePassword,
                                  onPressed: () => setState(
                                    () => _obscureConfirm = !_obscureConfirm,
                                  ),
                                  icon: Icon(
                                    _obscureConfirm
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                ),
                              ),
                              validator: (String? value) =>
                                  value != _passwordController.text
                                  ? l10n.passwordsDoNotMatch
                                  : null,
                            ),
                            const SizedBox(height: 22),
                            SizedBox(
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
                                    : Text(l10n.changePasswordTitle),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
