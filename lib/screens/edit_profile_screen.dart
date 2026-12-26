import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/profile_provider.dart';
import '../services/auth_api.dart';
import '../utils/validators.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/auth_background.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/glass_card.dart';
import '../widgets/labeled_field.dart';
import '../widgets/primary_button.dart';

/// Changes the user's name and email.
class EditProfileScreen extends ConsumerStatefulWidget {
  final AuthUser user;
  const EditProfileScreen({super.key, required this.user});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.user.name);
  late final _email = TextEditingController(text: widget.user.email);

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final error = await ref
        .read(profileActionsProvider.notifier)
        .save(name: _name.text.trim(), email: _email.text.trim());
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context);
    } else {
      AppSnackbar.error(context, error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final saving = ref.watch(profileActionsProvider) == ProfileBusy.saving;
    return PopScope(
      canPop: !saving,
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white),
        ),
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
                        const Text(
                          'Edit your details',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 24),
                        LabeledField(
                          icon: Icons.person_outline,
                          heading: 'Full Name',
                          child: AuthTextField(
                            hint: 'Your full name',
                            controller: _name,
                            validator: Validators.name,
                            formatters: Validators.nameFormatters,
                          ),
                        ),
                        const SizedBox(height: 16),
                        LabeledField(
                          icon: Icons.email_outlined,
                          heading: 'Email',
                          child: AuthTextField(
                            hint: 'name@example.com',
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            formatters: Validators.emailFormatters,
                            validator: Validators.email,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Phone ${widget.user.phone} is your login and '
                          "can't be changed.",
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white70),
                        ),
                        const SizedBox(height: 24),
                        PrimaryButton(
                          text: 'Save',
                          onPressed: _save,
                          isLoading: saving,
                        ),
                      ],
                    ),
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
