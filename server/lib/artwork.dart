import 'dart:convert';
import 'dart:io';

/// Generates a small set of printable vector primitives from structured output.
class ArtworkService {
  final String? apiKey;
  final String model;
  ArtworkService({this.apiKey, this.model = 'gpt-4.1-mini'});

  Future<String?> generate(String description, String colour) async {
    if (apiKey == null || apiKey!.isEmpty) return null;
    final client =
        HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final request = await client.postUrl(
        Uri.parse('https://api.openai.com/v1/responses'),
      );
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $apiKey');
      request.headers.contentType = ContentType.json;
      final shape = {
        'type': 'object',
        'properties': {
          'kind': {
            'type': 'string',
            'enum': ['path', 'circle', 'ellipse', 'rect'],
          },
          'path': {'type': 'string'},
          'x': {'type': 'number'},
          'y': {'type': 'number'},
          'width': {'type': 'number'},
          'height': {'type': 'number'},
          'fill': {'type': 'boolean'},
        },
        'required': ['kind', 'path', 'x', 'y', 'width', 'height', 'fill'],
        'additionalProperties': false,
      };
      request.write(
        jsonEncode({
          'model': model,
          'store': false,
          'instructions':
              'Design an original simple emblem for hoodie printing. Use a 200 by 200 canvas with generous margins, bold clean lines and few shapes. Return vector primitives. Paths may use only absolute M L C Q Z commands. For circles width is radius. For ellipses width and height are radii. Use black ink and the supplied accent colour, assigned automatically by the renderer. Unused numeric fields may be zero and unused path may be empty.',
          'input':
              'Accent colour $colour. Illustration description: $description',
          'text': {
            'format': {
              'type': 'json_schema',
              'name': 'emblem',
              'strict': true,
              'schema': {
                'type': 'object',
                'properties': {
                  'shapes': {'type': 'array', 'items': shape},
                },
                'required': ['shapes'],
                'additionalProperties': false,
              },
            },
          },
        }),
      );
      final response = await request.close().timeout(
        const Duration(seconds: 55),
      );
      final body = await utf8.decoder.bind(response).join();
      if (response.statusCode != 200) return null;
      final data = jsonDecode(body) as Map;
      for (final output in (data['output'] as List? ?? [])) {
        for (final item in (output['content'] as List? ?? [])) {
          if (item['type'] == 'output_text') {
            return renderShapes(
              jsonDecode(item['text'] as String) as Map,
              colour,
            );
          }
        }
      }
    } catch (_) {
      // A failed generation leaves the original description available to submit.
    } finally {
      client.close(force: true);
    }
    return null;
  }
}

String renderShapes(Map data, String colour) {
  if (!RegExp(r'^#[0-9A-Fa-f]{6}$').hasMatch(colour)) {
    throw const FormatException('Invalid colour');
  }
  final shapes = data['shapes'] as List;
  if (shapes.isEmpty || shapes.length > 80) {
    throw const FormatException('Invalid shapes');
  }
  final out = StringBuffer(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200">',
  );
  for (final raw in shapes) {
    final s = raw as Map;
    double number(String key) {
      final n = (s[key] as num).toDouble();
      if (!n.isFinite || n < 0 || n > 200) {
        throw const FormatException('Invalid coordinate');
      }
      return n;
    }

    final x = number('x'),
        y = number('y'),
        w = number('width'),
        h = number('height');
    final fill = s['fill'] == true ? colour : 'none';
    final style =
        'fill="$fill" stroke="#28231F" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"';
    switch (s['kind']) {
      case 'path':
        final d = s['path'] as String;
        if (d.length > 3000 || !RegExp(r'^[MLCQZ0-9., ]+$').hasMatch(d)) {
          throw const FormatException('Invalid path');
        }
        out.write('<path d="$d" $style/>');
      case 'circle':
        out.write('<circle cx="$x" cy="$y" r="$w" $style/>');
      case 'ellipse':
        out.write('<ellipse cx="$x" cy="$y" rx="$w" ry="$h" $style/>');
      case 'rect':
        out.write('<rect x="$x" y="$y" width="$w" height="$h" $style/>');
      default:
        throw const FormatException('Invalid shape');
    }
  }
  return (out..write('</svg>')).toString();
}
