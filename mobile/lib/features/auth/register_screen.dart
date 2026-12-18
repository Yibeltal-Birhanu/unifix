import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme.dart';
import '../../models/user.dart';
import '../../providers/auth_providers.dart';
import '../../widgets/common.dart';
import 'auth_scaffold.dart';
import 'password_screens.dart';

/// The three kinds of university member that may create their own account.
/// Technicians and admins are provisioned by staff and are deliberately absent.
enum SignUpRole { student, teacher, community }

extension SignUpRoleX on SignUpRole {
  String get apiValue => switch (this) {
    SignUpRole.student => 'Student',
    SignUpRole.teacher => 'Teacher',
    SignUpRole.community => 'CommunityWorker',
  };
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _universityCodeController =
      TextEditingController();
  final TextEditingController _universityIdController = TextEditingController();
  final TextEditingController _joinCodeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _passwordFocus = FocusNode();

  SignUpRole _role = SignUpRole.student;
  bool _submitting = false;
  bool _obscurePassword = true;
  String? _errorMessage;
  bool _errorIsNetwork = false;
  SignUpResult? _submitted;

  @override
  void dispose() {
    _fullNameController.dispose();
    _emailController.dispose();
    _universityCodeController.dispose();
    _universityIdController.dispose();
    _joinCodeController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  String _messageFor(ApiException error, AppStrings l10n) {
    switch (error.code) {
      case 'sign_up_closed':
        return l10n.signUpClosed;
      case 'invalid_join_code':
        return l10n.invalidJoinCode;
      case 'email_taken':
        return l10n.emailTaken;
      case 'university_id_taken':
        return l10n.universityIdTaken;
    }
    if (error.statusCode == 429) return l10n.tooManyAttemptsWait;
    final Iterable<List<String>> fieldErrors = error.fieldErrors.values;
    if (fieldErrors.isNotEmpty && fieldErrors.first.isNotEmpty) {
      return fieldErrors.first.first;
    }
    return error.message;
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
      final SignUpResult result = await ref.read(apiClientProvider).signUp(
        fullName: _fullNameController.text,
        email: _emailController.text,
        password: _passwordController.text,
        universityCode: _universityCodeController.text,
        role: _role.apiValue,
        universityIdNumber: _role == SignUpRole.community
            ? null
            : _universityIdController.text,
        joinCode: _role == SignUpRole.community
            ? _joinCodeController.text
            : null,
      );
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _submitted = result;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      final AppStrings l10n = ref.read(stringsProvider);
      setState(() {
        _submitting = false;
        _errorIsNetwork = error.isNetwork;
        _errorMessage = _messageFor(error, l10n);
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

    return AuthScaffold(
      title: l10n.signUpTitle,
      subtitle: l10n.signUpSubtitle,
      footer: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.verified_user_outlined, size: 16, color: ds.textSecondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.signUpHelpFooter,
              style: theme.textTheme.bodySmall?.copyWith(
                color: ds.textSecondary,
              ),
            ),
          ),
        ],
      ),
      child: _submitted != null
          ? _SubmittedPanel(
              result: _submitted!,
              l10n: l10n,
              onBackToSignIn: () => context.go('/login'),
            )
          : Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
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
                  Text(
                    l10n.signUpRoleLegend,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final SignUpRole role in SignUpRole.values)
                        ChoiceChip(
                          label: Text(switch (role) {
                            SignUpRole.student => l10n.roleStudent,
                            SignUpRole.teacher => l10n.roleTeacher,
                            SignUpRole.community => l10n.roleCommunity,
                          }),
                          selected: _role == role,
                          onSelected: _submitting
                              ? null
                              : (_) => setState(() => _role = role),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _fullNameController,
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.words,
                    enabled: !_submitting,
                    decoration: InputDecoration(
                      labelText: l10n.fullNameLabel,
                      hintText: 'Selam Tesfaye',
                      prefixIcon: const Icon(Icons.person_outline_rounded),
                    ),
                    validator: (String? value) => (value ?? '').trim().isEmpty
                        ? l10n.enterFullName
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    enabled: !_submitting,
                    decoration: InputDecoration(
                      labelText: l10n.emailLabel,
                      hintText: l10n.emailHint,
                      prefixIcon: const Icon(Icons.mail_outline_rounded),
                    ),
                    validator: (String? value) {
                      final String email = (value ?? '').trim();
                      if (email.isEmpty) return l10n.enterEmail;
                      if (!email.contains('@') || !email.contains('.')) {
                        return l10n.enterValidEmail;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _universityCodeController,
                    textInputAction: TextInputAction.next,
                    enabled: !_submitting,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: l10n.universityCodeLabel,
                      hintText: l10n.universityCodeHint,
                      prefixIcon: const Icon(Icons.account_balance_outlined),
                    ),
                    validator: (String? value) {
                      final String code = (value ?? '').trim().toUpperCase();
                      if (code.isEmpty || !RegExp(r'^[A-Z]{2,8}$').hasMatch(code)) {
                        return l10n.enterUniversityCode;
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  if (_role != SignUpRole.community)
                    TextFormField(
                      controller: _universityIdController,
                      textInputAction: TextInputAction.next,
                      enabled: !_submitting,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        labelText: l10n.universityIdLabel,
                        hintText: l10n.universityIdHint,
                        prefixIcon: const Icon(Icons.badge_outlined),
                      ),
                      validator: (String? value) {
                        final String id = (value ?? '').trim().toUpperCase();
                        if (id.isEmpty) return l10n.enterUniversityId;
                        if (_role == SignUpRole.student && !id.startsWith('UGR-')) {
                          return l10n.studentIdFormat;
                        }
                        if (_role == SignUpRole.teacher && !id.startsWith('TEA-')) {
                          return l10n.teacherIdFormat;
                        }
                        return null;
                      },
                    )
                  else
                    TextFormField(
                      controller: _joinCodeController,
                      textInputAction: TextInputAction.next,
                      enabled: !_submitting,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        labelText: l10n.joinCodeLabel,
                        hintText: l10n.joinCodeHint,
                        prefixIcon: const Icon(Icons.key_outlined),
                      ),
                      validator: (String? value) =>
                          (value ?? '').trim().isEmpty
                          ? l10n.enterJoinCode
                          : null,
                    ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _passwordController,
                    focusNode: _passwordFocus,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    enabled: !_submitting,
                    decoration: InputDecoration(
                      labelText: l10n.passwordLabel,
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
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
                    onFieldSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 20),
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
                        : Text(l10n.signUpButton),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: _submitting ? null : () => context.go('/login'),
                    child: Text(l10n.backToSignIn),
                  ),
                ],
              ),
            ),
    );
  }
}

/// Success state: the account exists but cannot sign in until an admin approves it.
class _SubmittedPanel extends StatelessWidget {
  const _SubmittedPanel({
    required this.result,
    required this.l10n,
    required this.onBackToSignIn,
  });

  final SignUpResult result;
  final AppStrings l10n;
  final VoidCallback onBackToSignIn;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final DsTokens ds = context.ds;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        InlineMessage(
          message: l10n.signUpPendingTitle,
          icon: Icons.mark_email_read_outlined,
          tone: InlineTone.success,
        ),
        const SizedBox(height: 14),
        Text(
          l10n.signUpPendingBody,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: ds.textSecondary,
            height: 1.5,
          ),
        ),
        if (result.message.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            result.message,
            style: theme.textTheme.bodySmall?.copyWith(color: ds.textSecondary),
          ),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: onBackToSignIn,
          child: Text(l10n.backToSignIn),
        ),
      ],
    );
  }
}
