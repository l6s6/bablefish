import 'package:flutter/foundation.dart';

import 'package:open_wearable/apps/bablefish/viewmodel/conversation/translator_view_model.dart';

class ConversationViewModel extends ChangeNotifier {
  String _transcript = '';
  bool _isConnected = false;
  final TranslatorViewModel _translatorViewModel;

  ConversationViewModel({
    required TranslatorViewModel translatorViewModel,
  }) : _translatorViewModel = translatorViewModel;

  //Getters for View
  String get transcript => _transcript;
  bool get isConnected => _isConnected;
  TranslatorViewModel get translatorViewModel => _translatorViewModel;


  void startConversation() {
    // TODO: _transcript = '';
    // TODO: _isConnected = false;
    // TODO: start TranslatorViewModel listener (partial/final updates -> appendTranscript)
    notifyListeners();
  }

  void stopConversation() {
    // TODO: end listener/subscriptions
    notifyListeners();
  }

  void appendTranscript(String text) {
    // TODO: _transcript += text;
    notifyListeners();
  }

  void setConnected(bool value) {
    _isConnected = value;
    notifyListeners();
  }


}
