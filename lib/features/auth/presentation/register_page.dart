import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import '../../../core/failures.dart';
import '../../../core/validators.dart';
import 'session.dart';

class RegisterPage extends ConsumerStatefulWidget {
  const RegisterPage({super.key});
  @override
  ConsumerState<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends ConsumerState<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _email = TextEditingController();
  final _group = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  AppFailure? _error;
  @override
  void dispose() {
    for (final c in [_fullName, _email, _group, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref
          .read(sessionProvider.notifier)
          .register(
            email: _email.text.trim(),
            password: _password.text,
            fullName: _fullName.text.trim(),
            group: _group.text.trim(),
          );
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loading = _loading;
    final error = _error;
    final fields = error is ValidationFailure
        ? error.fields
        : const <String, String>{};
    final emailTaken = error is ConflictFailure ? error.message : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Créer un compte'),
        leading: BackButton(onPressed: () => context.go('/connexion')),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              TextFormField(
                controller: _fullName,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: 'Nom complet',
                  errorText: fields['fullName'],
                ),
                validator: (v) =>
                    Validators.required(v, message: 'Nom complet obligatoire.'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: 'E-mail',
                  errorText: fields['email'] ?? emailTaken,
                ),
                validator: Validators.email,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _group,
                decoration: const InputDecoration(
                  labelText: 'Groupe (facultatif)',
                  hintText: 'M2-INFO',
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _password,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Mot de passe',
                  helperText:
                      '8 caractères minimum, au moins une lettre et un chiffre',
                  errorText: fields['password'],
                ),
                validator: Validators.newPassword,
              ),
              const SizedBox(height: 24),
              if (error != null &&
                  error is! ValidationFailure &&
                  error is! ConflictFailure)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    error.message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              FilledButton(
                onPressed: loading ? null : _submit,
                child: loading
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text("S'inscrire"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
