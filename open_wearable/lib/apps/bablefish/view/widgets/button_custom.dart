import 'package:flutter/material.dart';

/// A custom button widget with configurable primary/secondary styling.
///
/// Primary buttons have a dark background (grey[800]) with white text.
/// Secondary buttons have a light background (grey[200]) with dark text.
///
/// The button has a fixed size of 70x200 and rounded corners.
class CustomButton extends StatelessWidget {
  final VoidCallback _onPressed;
  final String _text;
  final bool _isPrimary;

  /// Creates a custom button.
  ///
  /// [onPressed] is the callback function triggered when the button is tapped.
  /// [text] is the label displayed on the button.
  /// [isPrimary] determines the button style (true for primary, false for secondary).
  const CustomButton({
    super.key,
    required VoidCallback onPressed,
    required String text,
    required bool isPrimary,
  })  : _onPressed = onPressed,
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
          // Primary: dark background, Secondary: light background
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
            // Primary: white text, Secondary: dark text
            color: _isPrimary ? Colors.white : Colors.grey[800],
          ),
        ),
      ),
    );
  }
}
