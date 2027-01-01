import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_flow.dart';
import '../utils/validators.dart';
import '../widgets/auth_background.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/glass_card.dart';
import '../widgets/phone_field.dart';
import '../widgets/primary_button.dart';

class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = indianPhoneController();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      ref
          .read(authProvider.notifier)
          .signup(
            name: _name.text.trim(),
            email: _email.text.trim(),
            phone: _phone.value.international,
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    listenAuthFlow(context, ref);
    final loading = ref.watch(authProvider.select((s) => s.isLoading));
    final theme = Theme.of(context);
    final muted = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
      body: AuthBackground(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: GlassCard(
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Create account',
                        style: theme.textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 4),
                      Text('Sign up to get started', style: muted),
                      const SizedBox(height: 24),
                      AuthTextField(
                        label: 'Full name',
                        icon: Icons.person_outline,
                        controller: _name,
                        validator: Validators.name,
                        formatters: Validators.nameFormatters,
                      ),
                      const SizedBox(height: 14),
                      AuthTextField(
                        label: 'Email',
                        icon: Icons.email_outlined,
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        formatters: Validators.emailFormatters,
                        validator: Validators.email,
                      ),
                      const SizedBox(height: 14),
                      PhoneField(controller: _phone),
                      const SizedBox(height: 24),
                      PrimaryButton(
                        text: 'Sign up',
                        onPressed: _submit,
                        isLoading: loading,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text('Already have an account?', style: muted),
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Log in'),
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
      ),
    );
  }
}
