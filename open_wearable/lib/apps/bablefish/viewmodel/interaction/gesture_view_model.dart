import 'package:flutter/foundation.dart';

import 'package:open_wearable/apps/bablefish/services/audio_hardware/earable_service.dart';

class GestureViewModel extends ChangeNotifier {
  final EarableService _earableService;

  String _lastGesture = '';
  DateTime? _lastGestureTime;

  GestureViewModel({
    required EarableService earableService,
  }) : _earableService = earableService;

  //Getters for View
  EarableService get earableService => _earableService;
  String get lastGesture => _lastGesture;
  DateTime? get lastGestureTime => _lastGestureTime;

  //This here might be completely different based on how gestures are detected and reported.
  //because the current design is utterly stupid. TODO
  void onGestureDetected(String gesture) {
    // TODO: Normalize gesture naming if needed.
    _lastGesture = gesture;
    _lastGestureTime = DateTime.now();
    notifyListeners();
  }


  void resetGesture() {
    _lastGesture = '';
    _lastGestureTime = null;
    notifyListeners();
  }
}
