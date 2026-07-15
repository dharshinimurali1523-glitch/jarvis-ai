// Single source of truth for talking to the JARVIS AI backend.
// The client NEVER calls the AI provider directly — always through our
// own backend, so auth, rate-limiting, and logging stay centralized.
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiService {
  // Point this at your deployed backend, e.g. https://api.jarvis-ai.app
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000', // Android emulator -> localhost
  );

  final _storage = const FlutterSecureStorage();

  Future<void> _saveTokens(String access, String refresh) async {
    await _storage.write(key: 'access_token', value: access);
    await _storage.write(key: 'refresh_token', value: refresh);
  }

  Future<String?> get accessToken => _storage.read(key: 'access_token');

  Future<bool> isLoggedIn() async => (await accessToken) != null;

  Future<void> logout() async {
    await _storage.delete(key: 'access_token');
    await _storage.delete(key: 'refresh_token');
  }

  Future<void> register(String email, String password, String displayName) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/auth/register'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password, 'display_name': displayName}),
    );
    if (res.statusCode != 201) throw Exception(_errorMessage(res));
    final body = jsonDecode(res.body);
    await _saveTokens(body['access_token'], body['refresh_token']);
  }

  Future<void> login(String email, String password) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'email': email, 'password': password}),
    );
    if (res.statusCode != 200) throw Exception(_errorMessage(res));
    final body = jsonDecode(res.body);
    await _saveTokens(body['access_token'], body['refresh_token']);
  }

  /// Streams the assistant's reply chunk by chunk as it's generated,
  /// so the UI can render it token-by-token (Section 3).
  Stream<String> sendMessageStream({
    required String message,
    String? conversationId,
    void Function(Map<String, String> headers)? onHeaders,
  }) async* {
    final token = await accessToken;
    final request = http.Request('POST', Uri.parse('$baseUrl/api/chat'))
      ..headers.addAll({
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      })
      ..body = jsonEncode({
        'conversation_id': conversationId,
        'message': message,
      });

    final streamedResponse = await http.Client().send(request);

    if (streamedResponse.statusCode != 200) {
      final body = await streamedResponse.stream.bytesToString();
      throw Exception('Chat failed: $body');
    }

    onHeaders?.call(streamedResponse.headers);

    await for (final chunk in streamedResponse.stream.transform(utf8.decoder)) {
      yield chunk;
    }
  }

  Future<Map<String, dynamic>> sendAgentMessage({
    required String message,
    String? conversationId,
  }) async {
    final token = await accessToken;
    final res = await http.post(
      Uri.parse('$baseUrl/api/agent/chat'),
      headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
      body: jsonEncode({'conversation_id': conversationId, 'message': message}),
    );
    if (res.statusCode != 200) throw Exception(_errorMessage(res));
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  Future<List<dynamic>> getConversations() async {
    final token = await accessToken;
    final res = await http.get(
      Uri.parse('$baseUrl/api/chat/conversations'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode != 200) throw Exception(_errorMessage(res));
    return jsonDecode(res.body) as List<dynamic>;
  }

  Future<List<dynamic>> getMessages(String conversationId) async {
    final token = await accessToken;
    final res = await http.get(
      Uri.parse('$baseUrl/api/chat/conversations/$conversationId/messages'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode != 200) throw Exception(_errorMessage(res));
    return jsonDecode(res.body) as List<dynamic>;
  }

  String _errorMessage(http.Response res) {
    try {
      return jsonDecode(res.body)['detail'] ?? 'Something went wrong';
    } catch (_) {
      return 'Something went wrong (${res.statusCode})';
    }
  }
}
