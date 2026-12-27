import 'package:flutter/material.dart';
import 'package:secret_santa/core/extensions/context_extension.dart';
import 'package:secret_santa/core/utils/validators.dart';
import 'package:secret_santa/features/auth/presentation/widgets/auth_form_field.dart';

class LoginForm extends StatelessWidget {
  const LoginForm({
    super.key,
    required this.emailController,
    required this.passwordController,
    required this.formKey,
  });

  final TextEditingController emailController;
  final TextEditingController passwordController;
  final GlobalKey<FormState> formKey;

  static bool isValid(BuildContext context, String email, String password) {
    return _validateEmail(context, email) == null &&
        _validatePassword(context, password) == null;
  }

  static String? _validateEmail(BuildContext context, String? value) {
    return Validators.validateEmail(
      value,
      emptyMessage: context.loc.emailRequired,
      invalidMessage: context.loc.emailInvalid,
    );
  }

  static String? _validatePassword(BuildContext context, String? value) {
    return Validators.validatePassword(
      value?.trim(),
      emptyMessage: context.loc.passwordRequired,
      tooShortMessage: context.loc.passwordTooShort,
    );
  }

  Widget _buildError(BuildContext context, String message) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 12, top: 4, bottom: 4),
      child: Text(
        message,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.error,
          fontWeight: FontWeight.w400,
          height: 1.25,
          letterSpacing: 0,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.copyWith(
          bodyMedium: theme.textTheme.bodyMedium?.copyWith(height: 18 / 14),
        ),
        inputDecorationTheme: theme.inputDecorationTheme.copyWith(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 22,
          ),
        ),
      ),
      child: Form(
        key: formKey,
        child: Column(
          children: [
            AuthFormField(
              labelText: context.loc.emailLabel,
              hintText: "santa@northpole.com",
              controller: emailController,
              isEmailField: true,
              prefixIcon: const Icon(Icons.email),
              validator: (value) => _validateEmail(context, value),
              errorBuilder: _buildError,
            ),
            AuthFormField(
              controller: passwordController,
              isPasswordField: true,
              prefixIcon: const Icon(Icons.lock),
              labelText: context.loc.passwordLabel,
              hintText: "********",
              validator: (value) => _validatePassword(context, value),
              errorBuilder: _buildError,
            ),
          ],
        ),
      ),
    );
  }
}
