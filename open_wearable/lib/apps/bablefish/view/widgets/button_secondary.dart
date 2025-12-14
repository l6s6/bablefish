import 'package:flutter/material.dart';

/// This class represents a button with secondary style.
class SecondaryButton extends StatelessWidget {
  final VoidCallback _onPressed;
  final String _text;

  const SecondaryButton({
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
          backgroundColor: Colors.grey[200],
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          _text,
          style: TextStyle(fontSize: 18, color: Colors.grey[800]),
        ),
      ),
    );
  }
}
