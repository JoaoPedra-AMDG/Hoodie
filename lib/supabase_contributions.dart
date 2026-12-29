import 'dart:convert';
import 'package:http/http.dart' as http;
import 'api.dart';

/// The shared contribution table used by the GitHub Pages build.
class SupabaseContributions {
  final String url;
  final String key;
  final http.Client client;

  SupabaseContributions({String? url, String? key, http.Client? client})
    : url = url ?? const String.fromEnvironment('SUPABASE_URL'),
      key = key ?? const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
      client = client ?? http.Client();

  Future<List<Map<String, dynamic>>> _request(
    String method, {
    Map<String, String> query = const {},
    Map<String, dynamic>? body,
  }) async {
    if (url.isEmpty || key.isEmpty) {
      throw ApiFailure('The contribution service is not configured.', 0);
    }
    final uri = Uri.parse(
      '$url/rest/v1/seven_threads_contributions',
    ).replace(queryParameters: query.isEmpty ? null : query);
    final request = http.Request(method, uri)
      ..headers.addAll({
        'apikey': key,
        'Content-Type': 'application/json',
        'Prefer': 'return=representation',
      });
    if (body != null) request.body = jsonEncode(body);
    try {
      final response = await http.Response.fromStream(
        await client.send(request).timeout(const Duration(seconds: 30)),
      );
      if (response.statusCode >= 400) {
        throw ApiFailure(
          'Could not save or load contributions.',
          response.statusCode,
        );
      }
      final value = jsonDecode(utf8.decode(response.bodyBytes));
      return (value as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } on ApiFailure {
      rethrow;
    } catch (_) {
      throw ApiFailure('Could not connect. Please try again.', 0);
    }
  }

  Future<List<Map<String, dynamic>>> all() =>
      _request('GET', query: {'select': '*', 'order': 'created_at.desc'});

  Future<void> save({
    String? id,
    required String author,
    required String recipient,
    required String type,
    required String content,
  }) async {
    final values = <String, dynamic>{
      'author_id': author,
      'recipient_id': recipient,
      'entry_type': type,
      'content': content,
      'generation_status': type == 'image' ? 'pending' : 'not_applicable',
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    await _request(
      id == null ? 'POST' : 'PATCH',
      query: id == null ? const {} : {'id': 'eq.$id'},
      body: values,
    );
  }
}
