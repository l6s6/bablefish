import 'package:flutter/material.dart';

/// This class represents a button with primary style.
class CustomButton extends StatelessWidget {
  final VoidCallback _onPressed;
  final String _text;
  final bool _isPrimary;

  const CustomButton(
      {super.key,
      required VoidCallback onPressed,
      required String text,
      required bool isPrimary})
      : _onPressed = onPressed,
        _isPrimary = isPrimary,
        _text = text;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 70,
      width: 200,
      child: ElevatedButton(
        onPressed: _onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.grey[_isPrimary ? 800 : 200],
          padding: const EdgeInsets.symmetric(vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          _text,
          style: TextStyle(
              fontSize: 18,
              color: _isPrimary ? Colors.white : Colors.grey[800]),
        ),
      ),
    );
  }
}
