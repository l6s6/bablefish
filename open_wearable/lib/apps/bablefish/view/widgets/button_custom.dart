import 'package:flutter/material.dart';

/// A custom button widget with configurable primary/secondary styling.
///
/// Primary buttons have a dark background (grey[800]) with white text.
/// Secondary buttons have a light background (grey[200]) with dark text.
///
/// The button has a fixed size and rounded corners.
class CustomButton extends StatelessWidget {
  // Layout constants
  static const double _kHeight = 70.0;
  static const double _kWidth = 200.0;
  static const double _kFontSize = 18.0;
  static const double _kVerticalPadding = 16.0;
  static const double _kBorderRadius = 12.0;

  // Color shade constants
  static const int _kPrimaryGreyShade = 800;
  static const int _kSecondaryGreyShade = 200;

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
      height: _kHeight,
      width: _kWidth,
      child: ElevatedButton(
        onPressed: _onPressed,
        style: ElevatedButton.styleFrom(
          // Primary: dark background, Secondary: light background
          backgroundColor: Colors
              .grey[_isPrimary ? _kPrimaryGreyShade : _kSecondaryGreyShade],
          padding: const EdgeInsets.symmetric(vertical: _kVerticalPadding),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(_kBorderRadius),
          ),
        ),
        child: Text(
          _text,
          style: TextStyle(
            fontSize: _kFontSize,
            // Primary: white text, Secondary: dark text
            color: _isPrimary ? Colors.white : Colors.grey[_kPrimaryGreyShade],
          ),
        ),
      ),
    );
  }
}
