// Checks firestore.rules against what the app really sends. Needs the
// Firestore emulator; from the repo root:
//   firebase emulators:exec --only firestore --project demo-sandeal \
//     "cd app && flutter test test/firestore_rules_test.dart"
@Tags(['emulator'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:deal_core/deal_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:san_deal/community.dart';

final emulator = Platform.environment['FIRESTORE_EMULATOR_HOST'];
const project = 'demo-sandeal';

/// The emulator takes unsigned ID tokens.
String token(String uid) {
  String b64(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return '${b64({'alg': 'none', 'typ': 'JWT'})}.${b64({
    'iss': 'https://securetoken.google.com/$project',
    'aud': project,
    'sub': uid,
    'user_id': uid,
    'iat': now,
    'exp': now + 3600,
    'auth_time': now,
    'firebase': {'sign_in_provider': 'anonymous', 'identities': {}},
  })}.';
}

RestCommunity as(String uid) => RestCommunity(
      http.Client(),
      projectId: project,
      host: 'http://$emulator',
      signIn: () async => (uid: uid, idToken: token(uid), appCheck: null),
    );

final base = 'http://$emulator/v1/projects/$project/databases/(default)/documents';

/// Raw write as [uid] (or signed out), to try what the app never sends.
Future<int> write(String method, String path, Map<String, Object?> fields, {String? uid}) async {
  final req = http.Request(method, Uri.parse('$base/$path'))
    ..headers['Content-Type'] = 'application/json'
    ..body = jsonEncode({'fields': toFirestoreFields(fields)});
  if (uid != null) req.headers['Authorization'] = 'Bearer ${token(uid)}';
  return (await http.Response.fromStream(await req.send())).statusCode;
}

final myDeal = Deal(
  id: 'manual:1',
  brandId: 'phuclong',
  source: DealSource.manual,
  title: 'Giảm 20k',
  type: DealType.amountOff,
  amountOff: 20000,
  codes: const ['PL20'],
  payments: const {PaymentMethod.shopeepay},
  validTo: DateTime(2026, 12, 31),
  url: 'https://example.com',
  note: 'Dán từ app',
);

void main() {
  if (emulator == null) {
    test('firestore.rules (needs the Firestore emulator)', () {}, skip: 'FIRESTORE_EMULATOR_HOST not set');
    return;
  }

  group('reports', () {
    test('the app can report, and change its mind', () async {
      await as('alice').report('momo:1', ReportKind.gone);
      await as('alice').report('momo:1', ReportKind.ok);
    });
    test('signed-out writes are refused', () async {
      expect(await write('PATCH', 'reports/${reportDocId('x', 'momo:1')}',
          {'uid': 'x', 'dealId': 'momo:1', 'kind': 'ok'}), 403);
    });
    test("no writing someone else's vote", () async {
      expect(await write('PATCH', 'reports/${reportDocId('bob', 'momo:1')}',
          {'uid': 'bob', 'dealId': 'momo:1', 'kind': 'gone'}, uid: 'alice'), 403);
      expect(await write('PATCH', 'reports/${reportDocId('alice', 'momo:1')}',
          {'uid': 'bob', 'dealId': 'momo:1', 'kind': 'gone'}, uid: 'alice'), 403);
    });
    test('only ok/gone, and no extra fields', () async {
      final id = reportDocId('alice', 'momo:2');
      expect(await write('PATCH', 'reports/$id',
          {'uid': 'alice', 'dealId': 'momo:2', 'kind': 'maybe'}, uid: 'alice'), 403);
      expect(await write('PATCH', 'reports/$id',
          {'uid': 'alice', 'dealId': 'momo:2', 'kind': 'ok', 'x': 1}, uid: 'alice'), 403);
    });
    test('nobody can read reports', () async {
      final res = await http.get(Uri.parse('$base/reports'),
          headers: {'Authorization': 'Bearer ${token('alice')}'});
      expect(res.statusCode, 403);
    });
  });

  group('submissions', () {
    test('the app can send its own deal', () async {
      await as('alice').submit(myDeal);
    });
    test('a submission cannot approve itself', () async {
      expect(await write('POST', 'submissions',
          {'uid': 'alice', 'status': 'approved', 'deal': submissionDeal(myDeal)}, uid: 'alice'), 403);
    });
    test('deal fields are limited', () async {
      expect(await write('POST', 'submissions', {
        'uid': 'alice',
        'status': 'pending',
        'deal': {...submissionDeal(myDeal), 'source': 'momo'},
      }, uid: 'alice'), 403);
      expect(await write('POST', 'submissions', {
        'uid': 'alice',
        'status': 'pending',
        'deal': {...submissionDeal(myDeal), 'note': 'x' * 5001},
      }, uid: 'alice'), 403);
    });
    test('signed out: refused', () async {
      expect(await write('POST', 'submissions',
          {'uid': 'x', 'status': 'pending', 'deal': submissionDeal(myDeal)}), 403);
    });
  });
}
