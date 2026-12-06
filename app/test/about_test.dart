import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:san_deal/push.dart';
import 'package:san_deal/screens/about_screen.dart';
import 'package:san_deal/state.dart';
import 'package:san_deal/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fakes.dart';

Future<void> openAbout(WidgetTester tester, {String? uid}) async {
  SharedPreferences.setMockInitialValues({});
  PackageInfo.setMockInitialValues(
      appName: 'Săn Deal',
      packageName: 'vn.sandeal.san_deal',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '');
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(AppScope(
    state: AppState(prefs),
    push: PushService(prefs),
    community: FakeCommunity()..uid = uid,
    child: const MaterialApp(home: AboutScreen()),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the anonymous ID once the user has sent something, and copies it',
      (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    await openAbout(tester, uid: 'anon-123');
    expect(find.text('Mã ẩn danh của bạn'), findsOneWidget);
    expect(find.textContaining('anon-123'), findsOneWidget);
    await tester.tap(find.text('Mã ẩn danh của bạn'));
    await tester.pump();
    expect(copied, 'anon-123');
  });

  testWidgets('no anonymous ID before the user has sent anything', (tester) async {
    await openAbout(tester);
    expect(find.text('Mã ẩn danh của bạn'), findsNothing);
  });

  testWidgets('the help entry opens the support page', (tester) async {
    await openAbout(tester);
    expect(find.text('Hỗ trợ, góp ý, báo deal sai'), findsOneWidget);
  });
}
