import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class LTConnection {
  final String _BASE_URL;
  final String _MAIN_TOKEN;
  final http.Client _client;

  String? _sessionId;
  String? _streamId;

  String? get sessionId => _sessionId;
  String? get streamId => _streamId;

  LTConnection({
    String baseUrl = "https://lt2srv-backup.iar.kit.edu",
    String mainToken =
    "T0ZEBzL9vg8yan482OgPSllkmglCT8oyvnDtb0gi_mk=|1770042912|pse202526@lt.edu",
    http.Client? client,
  })  : _BASE_URL = baseUrl,
        _MAIN_TOKEN = mainToken,
        _client = client ?? http.Client();

  Future<void> init() async {
    await _startSession(url: _BASE_URL, token: _MAIN_TOKEN);
  }

  Future<void> _startSession({
    required String url,
    required String token,
  }) async {
    final setupData = {
      "language": "en",
      "mt": jsonEncode(["de"]),
      "log": "True",
      "error_correction": "None",
      "tts": "de",
      "asr_prop": {"mode": "SendUnstable"},
      "mt_prop": {"mode": "SendPartialAndUnstable"},
      "prep_prop": {},
      "textseg_prop": {},
      "tts_prop": {},
      "lip_prop": {},
    };

    debugPrint("Requesting default graph for ASR...");
    final response = await _client.post(
      Uri.parse("$url/webapi/get_default_asr"),
      headers: {
        "Cookie": "_forward_auth=$token",
        "Content-Type": "application/json",
      },
      body: jsonEncode(jsonEncode(setupData)),
    );

    if (response.statusCode != 200) {
      throw Exception(
        "Session-Start fehlgeschlagen (${response.statusCode}): ${response.body}",
      );
    }

    final ids = response.body.trim().split(" ");
    _sessionId = ids[0];
    _streamId = ids[1];
    debugPrint(
      'LTConnection sessionId=$_sessionId | streamId=$_streamId',
    );
  }
}

