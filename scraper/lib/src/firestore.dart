import 'dart:convert';

import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;

/// A Firestore document as plain Dart values.
class FirestoreDoc {
  FirestoreDoc({
    required this.id,
    required this.fields,
    required this.createTime,
    required this.updateTime,
  });

  final String id;
  final Map<String, Object?> fields;
  final DateTime createTime;
  final DateTime updateTime;
}

/// Firestore REST's typed value (`{"stringValue": "x"}`, ...) as a Dart value.
/// Timestamps stay ISO strings; integers become ints.
Object? decodeFirestoreValue(Map<String, Object?> v) {
  if (v.containsKey('stringValue')) return v['stringValue'];
  if (v.containsKey('integerValue')) return int.parse('${v['integerValue']}');
  if (v.containsKey('doubleValue')) return (v['doubleValue'] as num).toDouble();
  if (v.containsKey('booleanValue')) return v['booleanValue'];
  if (v.containsKey('timestampValue')) return v['timestampValue'];
  if (v.containsKey('arrayValue')) {
    final values = (v['arrayValue'] as Map)['values'] as List? ?? const [];
    return [for (final x in values) decodeFirestoreValue((x as Map).cast())];
  }
  if (v.containsKey('mapValue')) {
    return _fields((v['mapValue'] as Map)['fields'] as Map?);
  }
  return null;
}

Map<String, Object?> _fields(Map? fields) => {
      for (final MapEntry(:key, :value) in (fields ?? const {}).entries)
        key as String: decodeFirestoreValue((value as Map).cast()),
    };

/// The documents in a `documents:runQuery` response.
List<FirestoreDoc> parseRunQuery(String body) => [
      for (final row in jsonDecode(body) as List)
        if ((row as Map)['document'] case final Map doc)
          FirestoreDoc(
            id: (doc['name'] as String).split('/').last,
            fields: _fields(doc['fields'] as Map?),
            createTime: DateTime.parse(doc['createTime'] as String),
            updateTime: DateTime.parse(doc['updateTime'] as String),
          ),
    ];

/// Reads collections of the project's default Firestore database.
class FirestoreReader {
  FirestoreReader(this._client, this._projectId);

  /// Signs in with a service-account JSON (needs Firestore read access,
  /// e.g. the "Cloud Datastore User" role).
  static Future<FirestoreReader> fromServiceAccountJson(String json) async {
    final client = await clientViaServiceAccount(
      ServiceAccountCredentials.fromJson(json),
      ['https://www.googleapis.com/auth/datastore'],
    );
    return FirestoreReader(client, (jsonDecode(json) as Map)['project_id'] as String);
  }

  final http.Client _client;
  final String _projectId;

  /// Every document of [collection], or those whose field equals a string.
  Future<List<FirestoreDoc>> query(String collection,
      {(String, String)? whereEquals}) async {
    final res = await _client.post(
      Uri.parse('https://firestore.googleapis.com/v1/projects/$_projectId'
          '/databases/(default)/documents:runQuery'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'structuredQuery': {
          'from': [
            {'collectionId': collection}
          ],
          if (whereEquals case (final field, final value))
            'where': {
              'fieldFilter': {
                'field': {'fieldPath': field},
                'op': 'EQUAL',
                'value': {'stringValue': value},
              }
            },
        }
      }),
    );
    if (res.statusCode != 200) {
      throw Exception('Firestore ${res.statusCode}: ${res.body}');
    }
    return parseRunQuery(res.body);
  }

  void close() => _client.close();
}
