import 'dart:convert';

import 'package:deal_core/deal_core.dart';
import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;

/// FCM condition reaching phones that follow the brand's hot deals and hold
/// one of the deal's payment methods. FCM allows 5 topics per condition.
String fcmCondition(Deal d) {
  final brand = "'${hotTopic(d.brandId)}' in topics";
  final pays = d.payments.toList()..sort((a, b) => a.name.compareTo(b.name));
  if (pays.isEmpty || pays.length > 4) return brand;
  final any = pays.map((p) => "'${payTopic(p)}' in topics").join(' || ');
  return '$brand && ($any)';
}

Map<String, Object?> fcmMessage(Deal d, {String titlePrefix = ''}) {
  final brand = d.brand?.name ?? d.brandId;
  final lines = [
    d.title,
    if (d.codes.isNotEmpty) 'Mã: ${d.codes.join(', ')}',
    if (d.validTo != null) 'HSD: ${formatDate(d.validTo!)}',
  ];
  return {
    'message': {
      'condition': fcmCondition(d),
      'notification': {
        'title': '$titlePrefix$brand · ${dealHeadline(d)}',
        'body': lines.join('\n'),
      },
      'data': {'dealId': d.id},
      'android': {
        'priority': 'high',
        'notification': {'channel_id': hotDealsChannelId},
      },
      'apns': {
        'payload': {
          'aps': {'sound': 'default'},
        },
      },
    },
  };
}

class FcmNotifier {
  FcmNotifier._(this._client, this._projectId);

  static Future<FcmNotifier> fromServiceAccountJson(String json) async {
    final creds = ServiceAccountCredentials.fromJson(json);
    final projectId = (jsonDecode(json) as Map)['project_id'] as String;
    final client = await clientViaServiceAccount(
      creds,
      ['https://www.googleapis.com/auth/firebase.messaging'],
    );
    return FcmNotifier._(client, projectId);
  }

  final http.Client _client;
  final String _projectId;

  Future<void> send(Deal d, {String titlePrefix = ''}) async {
    final res = await _client.post(
      Uri.parse('https://fcm.googleapis.com/v1/projects/$_projectId/messages:send'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(fcmMessage(d, titlePrefix: titlePrefix)),
    );
    if (res.statusCode != 200) {
      throw Exception('FCM ${res.statusCode}: ${res.body}');
    }
  }

  void close() => _client.close();
}
