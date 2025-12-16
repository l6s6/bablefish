import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_client_sse/constants/sse_request_type_enum.dart';
import 'package:flutter_client_sse/flutter_client_sse.dart';
import 'package:http/http.dart' as http;
import 'package:open_wearable/apps/bablefish/model/lt_api_ids_model.dart';
import 'package:record/record.dart';

/// Handles the connection and data streaming to the Lecture Translator API.
class LectureTranslatorService {
  // --- Constants ---
  static const String _ltUrlDev = "https://lt2srv.iar.kit.edu/";
  static const String _api = "webapi";
  static const String _tokenDev =
      "6muzbP3P-PAm8Zlg8cG0-4H3M-AfFLFvatzmNsr8Wdk=|1766330179|ulksl@student.kit.edu";
  static const int _sampleRate = 16000;

  // --- Private Properties ---
  final http.Client _httpClient;
  final AudioRecorder _audioRecorder;
  String? _sessionId;
  String? _streamId;
  StreamSubscription? _audioStreamSubscription;

  // Subscriptions for own and partner's translation streams
  StreamSubscription? _ownSseSubscription;
  StreamSubscription? _partnerSseSubscription;
  double _lastAudioEnd = 0.0;

  // Stream controllers for both translation directions
  final StreamController<String> _ownTranslationController =
      StreamController.broadcast();
  final StreamController<String> _partnerTranslationController =
      StreamController.broadcast();

  Stream<String> get ownTranslationStream => _ownTranslationController.stream;
  Stream<String> get partnerTranslationStream =>
      _partnerTranslationController.stream;

  LectureTranslatorService()
      : _httpClient = http.Client(),
        _audioRecorder = AudioRecorder();

  Future<LTApiIds?> startSession() async {
    final url = Uri.parse('$_ltUrlDev$_api/start_dialog');
    final body = json.encode(json.encode({"bot": "bot"}));

    try {
      final response =
          await _httpClient.post(url, headers: _headers, body: body);
      if (response.statusCode == 200) {
        final ids = response.body.split(' ');
        _sessionId = ids[0];
        _streamId = ids[1];
        print(
            'LT Session IDs obtained: SessionID=$_sessionId, StreamID=$_streamId');
        return LTApiIds(_sessionId!, _streamId!);
      }
      print(
          'Error starting LT session: ${response.statusCode} ${response.body}');
    } catch (e) {
      print('Exception during startSession: $e');
    }
    return null;
  }

  Future<void> startAudioStreaming() async {
    if (_sessionId == null || _streamId == null) return;
    if (await _audioRecorder.isRecording()) return;
    if (!await _audioRecorder.hasPermission()) return;

    await _sendStartCommand();
    _connectToOwnSse();
    _lastAudioEnd = 0.0;

    final stream = await _audioRecorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits, sampleRate: _sampleRate));

    _audioStreamSubscription = stream.listen(_sendAudioChunk);
    print("Audio streaming fully initialized and started.");
  }

  /// Connects to the partner's SSE stream to receive their translations.
  void listenToPartnerStream(String partnerSessionId) {
    _partnerSseSubscription?.cancel(); // Cancel any previous subscription
    print("--SUBSCRIBING TO PARTNER'S SSE (ID: $partnerSessionId)---");
    final sseUrl = '$_ltUrlDev$_api/stream?channel=$partnerSessionId';
    _partnerSseSubscription = SSEClient.subscribeToSSE(
            url: sseUrl,
            header: {"Cookie": "_forward_auth=$_tokenDev"},
            method: SSERequestType.GET)
        .listen((event) {
      if (event.data != null && event.data!.isNotEmpty) {
        _partnerTranslationController.add(event.data!);
      }
    }, onError: (err) => print("Partner SSE Error: $err"));
  }

  Future<void> stopAudioStreaming() async {
    if (await _audioRecorder.isRecording()) {
      await _audioRecorder.stop();
      _audioStreamSubscription?.cancel();
    }
  }

  Future<void> stopSession() async {
    await stopAudioStreaming();
    await _sendEndCommand();
    dispose();
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json; charset=utf-8',
        'Cookie': '_forward_auth=$_tokenDev',
      };

  String _doubleEncode(Map<String, dynamic> data) =>
      json.encode(json.encode(data));

  Future<void> _sendStartCommand() async {
    await _postAppend({"controll": "START"});
  }

  Future<void> _sendEndCommand() async {
    await _postAppend({"controll": "END"});
  }

  void _sendAudioChunk(Uint8List audioData) {
    final s = _lastAudioEnd;
    final e = s + (audioData.length / (2 * _sampleRate));
    _lastAudioEnd = e;
    _postAppend(
        {"b64_enc_pcm_s16le": base64.encode(audioData), "start": s, "end": e});
  }

  Future<void> _postAppend(Map<String, dynamic> data) async {
    if (_sessionId == null || _streamId == null) return;
    final url = Uri.parse('$_ltUrlDev$_api/$_sessionId/$_streamId/append');
    try {
      final response = await _httpClient.post(url,
          headers: _headers, body: _doubleEncode(data));
      if (response.statusCode != 200) {
        print('Error posting append: ${response.statusCode} ${response.body}');
      }
    } catch (e) {
      print('Exception in _postAppend: $e');
    }
  }

  void _connectToOwnSse() {
    if (_sessionId == null) return;
    final sseUrl = '$_ltUrlDev$_api/stream?channel=$_sessionId';
    _ownSseSubscription = SSEClient.subscribeToSSE(
            url: sseUrl,
            header: {"Cookie": "_forward_auth=$_tokenDev"},
            method: SSERequestType.GET)
        .listen((event) {
      if (event.data != null && event.data!.isNotEmpty) {
        _ownTranslationController.add(event.data!);
      }
    }, onError: (err) => print("Own SSE Error: $err"));
  }

  void dispose() {
    _httpClient.close();
    _audioRecorder.dispose();
    _audioStreamSubscription?.cancel();
    _ownSseSubscription?.cancel();
    _partnerSseSubscription?.cancel();
    _ownTranslationController.close();
    _partnerTranslationController.close();
    print("LectureTranslatorService disposed.");
  }
}
