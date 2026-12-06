import 'dart:async';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'community.dart';
import 'firebase_options.dart';
import 'home_widget_bridge.dart';
import 'push.dart';
import 'reminders.dart';
import 'screens/deal_detail_screen.dart';
import 'screens/home_screen.dart';
import 'screens/onboarding_screen.dart';
import 'state.dart';
import 'telemetry.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(prefs);
  final push = PushService(prefs);
  await state.load();

  var telemetry = const Telemetry.off();
  var firebase = false;
  Community? community;
  try {
    await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform);
    firebase = true;
    community =
        RestCommunity.firebase(DefaultFirebaseOptions.currentPlatform.projectId);
    // Proves writes come from this app. Enforce it in the Firebase console
    // only once store builds are out (sideloaded APKs fail Play Integrity).
    unawaited(FirebaseAppCheck.instance
        .activate(
          providerAndroid: kDebugMode
              ? const AndroidDebugProvider()
              : const AndroidPlayIntegrityProvider(),
          providerApple: kDebugMode
              ? const AppleDebugProvider()
              : const AppleAppAttestWithDeviceCheckFallbackProvider(),
        )
        .catchError((Object e) => debugPrint('App Check: $e')));
    telemetry = await Telemetry.start(
        enabled: state.settings.onboarded && state.settings.shareStats);
  } catch (e) {
    debugPrint('Firebase off: $e');
  }

  runApp(SanDealApp(
    state: state,
    push: push,
    telemetry: telemetry,
    reminders: LocalReminders(),
    widgets: HomeWidgetStore.start,
    community: community,
  ));
  unawaited(state.refresh());
  if (!firebase) return;
  await push.init();
  // Before the first-run screen is done, don't ask for notification
  // permission: that screen asks, once the user chose to be notified.
  if (state.settings.onboarded) await push.sync(state.settings);
}

class SanDealApp extends StatefulWidget {
  const SanDealApp({
    super.key,
    required this.state,
    required this.push,
    this.telemetry = const Telemetry.off(),
    this.reminders,
    this.widgets,
    this.community,
  });

  final AppState state;
  final PushService push;
  final Telemetry telemetry;
  final Reminders? reminders;
  final Community? community;

  /// Null in tests: no home-screen widgets.
  final Future<WidgetStore> Function()? widgets;

  @override
  State<SanDealApp> createState() => _SanDealAppState();
}

class _SanDealAppState extends State<SanDealApp> with WidgetsBindingObserver {
  final _nav = GlobalKey<NavigatorState>();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _subs = <StreamSubscription<Object?>>[];
  String? _remindersKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startReminders();
    _startWidgets();
    _subs
      ..add(widget.push.openedDeals.listen(_openDeal))
      ..add(widget.push.foregroundMessages.listen((m) async {
        await widget.state.refresh();
        final n = m.notification;
        final id = m.data['dealId'];
        _messenger.currentState?.showSnackBar(SnackBar(
          content: Text(n?.title ?? 'Có deal hời mới'),
          action: id is String
              ? SnackBarAction(label: 'Xem', onPressed: () => _openDeal(id))
              : null,
        ));
      }));
  }

  WidgetStore? _widgetStore;
  String? _widgetKey;

  Future<void> _startWidgets() async {
    final start = widget.widgets;
    if (start == null) return;
    try {
      _widgetStore = await start();
      _subs.add(HomeWidget.widgetClicked.listen(_openFromWidget));
      _openFromWidget(await HomeWidget.initiallyLaunchedFromHomeWidget());
    } catch (e) {
      debugPrint('Home widget off: $e');
      return;
    }
    widget.state.addListener(_pushWidgetData);
    await _pushWidgetData();
  }

  void _openFromWidget(Uri? uri) {
    final id = dealIdFromWidgetUri(uri);
    if (id != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openDeal(id));
    }
  }

  /// Hands the widgets new filters or a new feed.
  Future<void> _pushWidgetData() async {
    final s = widget.state;
    final key = '${s.feed?.generatedAt} ${s.settings.brands} '
        '${s.settings.myPayments} ${s.settings.onlyUsable}';
    if (key == _widgetKey) return;
    _widgetKey = key;
    try {
      await pushWidgetData(_widgetStore!, s);
    } catch (e) {
      debugPrint('Home widget: $e');
    }
  }

  Future<void> _startReminders() async {
    final r = widget.reminders;
    if (r == null) return;
    try {
      // A tap can arrive before the first frame (it launched the app).
      await r.init(
          onTap: (id) => WidgetsBinding.instance
              .addPostFrameCallback((_) => _openDeal(id)));
    } catch (e) {
      debugPrint('Reminders off: $e');
      return;
    }
    widget.state.addListener(_syncReminders);
    await _syncReminders(force: true);
  }

  /// Reschedules when saved deals or the setting change, and once per launch
  /// (time zone or clock may have changed since).
  Future<void> _syncReminders({bool force = false}) async {
    final s = widget.state;
    final key = [
      s.settings.remindSaved,
      for (final x in s.saved) '${x.deal.id}@${x.deal.validTo}',
    ].join('|');
    if (!force && key == _remindersKey) return;
    _remindersKey = key;
    await syncReminders(widget.reminders!, s);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) widget.state.refresh();
  }

  Future<void> _openDeal(String id) async {
    if (widget.state.byId(id) == null) await widget.state.refresh();
    final deal = widget.state.byId(id);
    if (deal == null) return;
    widget.telemetry.dealOpened(deal);
    _nav.currentState?.push(
        MaterialPageRoute(builder: (_) => DealDetailScreen(deal: deal)));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.state.removeListener(_syncReminders);
    widget.state.removeListener(_pushWidgetData);
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) => ThemeData(
          colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFFB22830), brightness: b),
          useMaterial3: true,
        );
    return AppScope(
      state: widget.state,
      push: widget.push,
      telemetry: widget.telemetry,
      reminders: widget.reminders,
      community: widget.community,
      child: MaterialApp(
        title: 'Săn Deal Cà Phê',
        navigatorKey: _nav,
        scaffoldMessengerKey: _messenger,
        theme: theme(Brightness.light),
        darkTheme: theme(Brightness.dark),
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => AppScope.state(context).settings.onboarded
              ? const HomeScreen()
              : const OnboardingScreen(),
        ),
      ),
    );
  }
}
