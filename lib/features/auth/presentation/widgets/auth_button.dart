import 'package:flutter/material.dart';

class AuthButton extends StatelessWidget {
  const AuthButton({
    super.key,
    required this.onPressed,
    required this.buttonText,
    this.padding,
  });
  final VoidCallback? onPressed;
  final EdgeInsetsGeometry? padding;
  final String buttonText;
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(double.infinity, 50),
          padding: padding,
        ),
        onPressed: onPressed,
        child: Text(buttonText),
      ),
    );
  }
}
