import 'dart:convert';

import 'package:deal_core/deal_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:san_deal/community.dart';
import 'package:san_deal/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

final manual = Deal(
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
  firstSeenAt: DateTime(2026, 12, 6),
);

const base =
    'https://firestore.googleapis.com/v1/projects/p/databases/(default)/documents';

void main() {
  test('reportDocId is stable, per user, and safe as a Firestore id', () {
    final a = reportDocId('uid1', 'momo:123/abc');
    expect(a, reportDocId('uid1', 'momo:123/abc'));
    expect(a, isNot(reportDocId('uid2', 'momo:123/abc')));
    expect(a, startsWith('uid1_'));
    expect(a, matches(RegExp(r'^[A-Za-z0-9_-]+$')));
  });

  test('toFirestoreFields types every value', () {
    expect(
      toFirestoreFields({
        's': 'x',
        'i': 20000,
        'b': true,
        'l': ['a'],
        'm': {'k': 'v'},
      }),
      {
        's': {'stringValue': 'x'},
        'i': {'integerValue': '20000'},
        'b': {'booleanValue': true},
        'l': {
          'arrayValue': {
            'values': [
              {'stringValue': 'a'}
            ]
          }
        },
        'm': {
          'mapValue': {
            'fields': {
              'k': {'stringValue': 'v'}
            }
          }
        },
      },
    );
  });

  test('submissionDeal sends the deal content, not app-local fields', () {
    expect(submissionDeal(manual), {
      'brand': 'phuclong',
      'title': 'Giảm 20k',
      'type': 'amountOff',
      'amountOff': 20000,
      'codes': ['PL20'],
      'payments': ['shopeepay'],
      'validTo': '2026-12-31',
      'url': 'https://example.com',
      'note': 'Dán từ app',
    });
  });

  group('RestCommunity', () {
    late List<http.Request> requests;
    RestCommunity community({String? appCheck = 'ac'}) => RestCommunity(
          MockClient((req) async {
            requests.add(req);
            return http.Response('{}', 200);
          }),
          projectId: 'p',
          signIn: () async => (uid: 'u1', idToken: 'tok', appCheck: appCheck),
        );
    setUp(() => requests = []);

    test('report upserts reports/<uid>_<deal> with uid, deal id and kind', () async {
      await community().report('momo:1', ReportKind.gone);
      final r = requests.single;
      expect(r.method, 'PATCH');
      expect(r.url.toString(), '$base/reports/${reportDocId('u1', 'momo:1')}');
      expect(r.headers['Authorization'], 'Bearer tok');
      expect(r.headers['X-Firebase-AppCheck'], 'ac');
      expect(jsonDecode(r.body), {
        'fields': {
          'uid': {'stringValue': 'u1'},
          'dealId': {'stringValue': 'momo:1'},
          'kind': {'stringValue': 'gone'},
        }
      });
    });

    test('submit creates a pending submission', () async {
      await community(appCheck: null).submit(manual);
      final r = requests.single;
      expect(r.method, 'POST');
      expect(r.url.toString(), '$base/submissions');
      expect(r.headers.containsKey('X-Firebase-AppCheck'), isFalse);
      final fields = (jsonDecode(r.body) as Map)['fields'] as Map;
      expect(fields['uid'], {'stringValue': 'u1'});
      expect(fields['status'], {'stringValue': 'pending'});
      expect(fields['deal'], toFirestoreFields({'deal': submissionDeal(manual)})['deal']);
    });

    test('a refused write throws', () async {
      final c = RestCommunity(
        MockClient((_) async => http.Response('{"error":{"status":"PERMISSION_DENIED"}}', 403)),
        projectId: 'p',
        signIn: () async => (uid: 'u1', idToken: 'tok', appCheck: null),
      );
      expect(c.report('momo:1', ReportKind.ok), throwsA(isA<CommunityError>()));
    });
  });

  group('AppState remembers', () {
    test('my report per deal, and which deals I sent', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final s = AppState(prefs);
      await s.setMyReport('momo:1', ReportKind.gone);
      await s.markSubmitted('manual:1');
      final again = AppState(prefs);
      await again.load();
      expect(again.myReports, {'momo:1': ReportKind.gone});
      expect(again.isSubmitted('manual:1'), isTrue);
      await again.setMyReport('momo:1', null);
      expect(again.myReports, isEmpty);
    });
  });
}
