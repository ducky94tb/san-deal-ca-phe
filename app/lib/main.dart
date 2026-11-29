import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'push.dart';
import 'screens/deal_detail_screen.dart';
import 'screens/deals_screen.dart';
import 'state.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(prefs);
  final push = PushService(prefs);
  await state.load();
  runApp(SanDealApp(state: state, push: push));
  unawaited(state.refresh());
  await push.init();
  await push.sync(state.settings);
}

class SanDealApp extends StatefulWidget {
  const SanDealApp({super.key, required this.state, required this.push});

  final AppState state;
  final PushService push;

  @override
  State<SanDealApp> createState() => _SanDealAppState();
}

class _SanDealAppState extends State<SanDealApp> with WidgetsBindingObserver {
  final _nav = GlobalKey<NavigatorState>();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  final _subs = <StreamSubscription<Object?>>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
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

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) widget.state.refresh();
  }

  Future<void> _openDeal(String id) async {
    if (widget.state.byId(id) == null) await widget.state.refresh();
    final deal = widget.state.byId(id);
    if (deal == null) return;
    _nav.currentState?.push(
        MaterialPageRoute(builder: (_) => DealDetailScreen(deal: deal)));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
      child: MaterialApp(
        title: 'Săn Deal Cà Phê',
        navigatorKey: _nav,
        scaffoldMessengerKey: _messenger,
        theme: theme(Brightness.light),
        darkTheme: theme(Brightness.dark),
        debugShowCheckedModeBanner: false,
        home: const DealsScreen(),
      ),
    );
  }
}
