import 'package:material_ui/material_ui.dart';

Widget buildGoogleSignInButton({
  required VoidCallback onPressed,
  required bool disabled,
}) => OutlinedButton.icon(
  onPressed: disabled ? null : onPressed,
  icon: const Icon(Icons.login_rounded),
  label: const Text('Continue with Google'),
);
