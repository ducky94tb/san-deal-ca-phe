import 'dart:convert';

import 'package:deal_core/deal_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// What a user says about a deal's code.
enum ReportKind { ok, gone }

class CommunityError implements Exception {
  CommunityError(this.message);
  final String message;
  @override
  String toString() => 'CommunityError: $message';
}

/// Sends reports and deals to the shared Firestore database. The app only
/// writes; the scraper reads them into the feed (see firestore.rules).
abstract class Community {
  Future<void> report(String dealId, ReportKind kind);

  /// Sends one of the user's own deals for review.
  Future<void> submit(Deal deal);

  /// The anonymous ID the user's reports and deals are stored under, or
  /// null before they have sent anything. Quoted in a deletion request.
  String? get userId;
}

/// One report per user and deal: the document id, Firestore-safe.
String reportDocId(String uid, String dealId) =>
    '${uid}_${base64Url.encode(utf8.encode(dealId)).replaceAll('=', '')}';

/// The deal fields a submission carries (firestore.rules allows these).
Map<String, Object?> submissionDeal(Deal d) {
  final j = d.toJson();
  const keep = {
    'brand', 'title', 'type', 'amountOff', 'percentOff', 'maxDiscount',
    'minOrder', 'codes', 'payments', 'validTo', 'url', 'note', //
  };
  return {
    for (final e in j.entries)
      if (keep.contains(e.key)) e.key: e.value,
  };
}

Map<String, Object?> _value(Object? v) => switch (v) {
      null => {'nullValue': null},
      final String s => {'stringValue': s},
      final bool b => {'booleanValue': b},
      final int i => {'integerValue': '$i'},
      final double d => {'doubleValue': d},
      final List<Object?> l => {
          'arrayValue': {'values': [for (final x in l) _value(x)]}
        },
      final Map<String, Object?> m => {
          'mapValue': {'fields': toFirestoreFields(m)}
        },
      _ => throw ArgumentError('Not a Firestore value: $v'),
    };

/// Plain values as Firestore REST's typed `fields`.
Map<String, Object?> toFirestoreFields(Map<String, Object?> plain) =>
    {for (final e in plain.entries) e.key: _value(e.value)};

typedef CommunityUser = ({String uid, String idToken, String? appCheck});

/// Writes through Firestore's REST API, as the signed-in (anonymous) user.
class RestCommunity implements Community {
  /// [host] is for the Firestore emulator in tests.
  RestCommunity(this._client,
      {required String projectId,
      required this.signIn,
      String? Function()? currentUid,
      String host = 'https://firestore.googleapis.com'})
      : _currentUid = currentUid ?? (() => null),
        _base = '$host/v1/projects/$projectId/databases/(default)/documents';

  /// Firebase anonymous sign-in plus an App Check token when there is one.
  factory RestCommunity.firebase(String projectId) =>
      RestCommunity(http.Client(),
          projectId: projectId,
          signIn: _firebaseUser,
          currentUid: () => FirebaseAuth.instance.currentUser?.uid);

  final http.Client _client;
  final String _base;
  final Future<CommunityUser> Function() signIn;
  final String? Function() _currentUid;

  @override
  String? get userId => _currentUid();

  static Future<CommunityUser> _firebaseUser() async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser ?? (await auth.signInAnonymously()).user!;
    final token = await user.getIdToken();
    String? appCheck;
    try {
      appCheck = await FirebaseAppCheck.instance.getToken();
    } catch (e) {
      // Not set up for this build (sideloaded APK, simulator): the write
      // still goes out and passes while App Check is not enforced.
      debugPrint('App Check: $e');
    }
    return (uid: user.uid, idToken: token!, appCheck: appCheck);
  }

  Future<void> _send(String method, String path, Map<String, Object?> fields,
      CommunityUser u) async {
    final req = http.Request(method, Uri.parse('$_base/$path'))
      ..headers.addAll({
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${u.idToken}',
        if (u.appCheck != null) 'X-Firebase-AppCheck': u.appCheck!,
      })
      ..body = jsonEncode({'fields': toFirestoreFields(fields)});
    final res = await http.Response.fromStream(await _client.send(req));
    if (res.statusCode != 200) {
      throw CommunityError('${res.statusCode}: ${res.body}');
    }
  }

  @override
  Future<void> report(String dealId, ReportKind kind) async {
    final u = await signIn();
    await _send('PATCH', 'reports/${reportDocId(u.uid, dealId)}',
        {'uid': u.uid, 'dealId': dealId, 'kind': kind.name}, u);
  }

  @override
  Future<void> submit(Deal deal) async {
    final u = await signIn();
    await _send('POST', 'submissions',
        {'uid': u.uid, 'status': 'pending', 'deal': submissionDeal(deal)}, u);
  }
}
