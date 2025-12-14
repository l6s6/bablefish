import 'package:flutter/material.dart';

/// This class represents a button with primary style.
class PrimaryButton extends StatelessWidget {
  final VoidCallback _onPressed;
  final String _text;

  const PrimaryButton({
    super.key,
    required VoidCallback onPressed,
    required String text,
  })  : _onPressed = onPressed,
        _text = text;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 70,
      width: 200,
      child: ElevatedButton(
        onPressed: _onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.grey[800],
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          _text,
          style: const TextStyle(fontSize: 18, color: Colors.white),
        ),
      ),
    );
  }
}
