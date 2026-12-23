import 'package:flutter/material.dart';

class AuthButton extends StatelessWidget {
  const AuthButton({super.key, required this.onPressed, required this.buttonText, this.backgroundColor});
  final VoidCallback onPressed;
  final String buttonText;
  final Color? backgroundColor;
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(double.infinity, 50),
          backgroundColor: backgroundColor,
        ),
        onPressed: () => {
          debugPrint("Button pressed"),
          onPressed()
        },
        child: Text(buttonText),
      ),
    );
  }
}
