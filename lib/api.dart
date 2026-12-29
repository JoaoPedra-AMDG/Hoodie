import 'dart:convert';
import 'package:http/http.dart' as http;

class ApiFailure implements Exception {
  final String message;
  final int status;
  ApiFailure(this.message, this.status);
  @override
  String toString() => message;
}

class ThreadsApi {
  final String base;
  http.Client? _client;
  http.Client get client => _client ??= http.Client();
  ThreadsApi({String? base, http.Client? client})
    : base = base ?? const String.fromEnvironment('API_BASE'),
      _client = client;
  Future<dynamic> request(
    String method,
    String path, {
    String? token,
    Map<String, dynamic>? data,
  }) async {
    if (const bool.fromEnvironment('BACKEND_PENDING')) {
      throw ApiFailure('The contribution service is not connected yet.', 0);
    }
    final uri = Uri.parse('$base/api$path');
    final headers = {
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    final req = http.Request(method, uri)..headers.addAll(headers);
    if (data != null) req.body = jsonEncode(data);
    try {
      final response = await http.Response.fromStream(
        await client.send(req).timeout(const Duration(seconds: 65)),
      );
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 400) {
        throw ApiFailure(
          body is Map
              ? body['error'] as String? ?? 'Request failed.'
              : 'Request failed.',
          response.statusCode,
        );
      }
      return body;
    } on ApiFailure {
      rethrow;
    } catch (_) {
      throw ApiFailure('Could not connect. Please try again.', 0);
    }
  }
}
