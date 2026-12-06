import 'dart:async';

import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';

import '../ui.dart';

/// First run: what the app does, which shops to follow, which wallets and
/// cards the user has, and whether to send notifications. Without the last
/// two, pushes would reach people who cannot use the deal.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  int _page = 0;
  Set<String> _brands = Brands.all.map((b) => b.id).toSet();
  Set<PaymentMethod> _payments = {};
  bool _notify = true;
  bool _shareStats = true;
  bool _saving = false;

  static const _count = 3;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() => _pages.nextPage(
      duration: const Duration(milliseconds: 250), curve: Curves.easeOut);

  Future<void> _finish() async {
    setState(() => _saving = true);
    final state = AppScope.state(context);
    final push = AppScope.pushOf(context);
    final telemetry = AppScope.telemetryOf(context);
    final next = state.settings.copyWith(
      brands: _brands,
      // No choice = show every deal, rather than hide most of them.
      myPayments: _payments.isEmpty ? PaymentMethod.values.toSet() : _payments,
      notify: _notify,
      shareStats: _shareStats,
      onboarded: true,
    );
    await telemetry.setEnabled(_shareStats);
    telemetry.onboardingDone(
        brands: _brands.length, payments: _payments.length, notify: _notify);
    // Enter the app at once; subscribing to topics can take seconds. The
    // notification permission prompt still comes right after this choice.
    await state.updateSettings(next);
    unawaited(push.sync(next));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canGoOn = _page != 1 || _brands.isNotEmpty;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: PageView(
              controller: _pages,
              onPageChanged: (p) => setState(() => _page = p),
              children: [
                _welcome(theme),
                _brandsPage(theme),
                _paymentsPage(theme),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Row(children: [
              for (var i = 0; i < _count; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.only(right: 6),
                  width: i == _page ? 20 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == _page
                        ? theme.colorScheme.primary
                        : theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              const Spacer(),
              FilledButton(
                onPressed: !canGoOn || _saving
                    ? null
                    : (_page == _count - 1 ? _finish : _next),
                child: Text(_page == _count - 1 ? 'Bắt đầu săn deal' : 'Tiếp'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _pageBody(ThemeData theme,
          {required String title, String? subtitle, required List<Widget> children}) =>
      ListView(padding: const EdgeInsets.fromLTRB(24, 32, 24, 16), children: [
        Text(title, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
        if (subtitle != null) ...[
          const SizedBox(height: 8),
          Text(subtitle,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
        const SizedBox(height: 24),
        ...children,
      ]);

  Widget _welcome(ThemeData theme) {
    Widget point(IconData icon, String title, String body) => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Icon(icon, color: theme.colorScheme.onPrimaryContainer),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(body, style: theme.textTheme.bodyMedium),
              ]),
            ),
          ]),
        );
    return _pageBody(theme,
        title: 'Deal đồ uống hời,\nkhông cần đi lùng',
        children: [
          point(Icons.travel_explore, 'Gom một chỗ',
              'Ưu đãi từ ví MoMo, ngân hàng, SkyJoy… cập nhật nhiều lần mỗi ngày.'),
          point(Icons.account_balance_wallet_outlined, 'Chỉ deal bạn dùng được',
              'Chọn ví, thẻ bạn có: app ẩn deal bạn không dùng được.'),
          point(Icons.notifications_active_outlined, 'Báo ngay khi hời',
              'Mua 1 tặng 1, miễn phí đồ uống, giảm từ 20k.'),
          const SizedBox(height: 8),
          Text(
            'Săn Deal tổng hợp ưu đãi công khai, không liên kết với các thương hiệu. '
            'Luôn kiểm tra thể lệ ở trang gốc trước khi dùng.',
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ]);
  }

  Widget _brandsPage(ThemeData theme) => _pageBody(theme,
          title: 'Bạn hay uống ở đâu?',
          subtitle: 'Chọn ít nhất một quán. Đổi lại bất cứ lúc nào trong Cài đặt.',
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => setState(() => _brands =
                    _brands.length == Brands.all.length
                        ? {}
                        : Brands.all.map((b) => b.id).toSet()),
                child: Text(_brands.length == Brands.all.length ? 'Bỏ chọn hết' : 'Chọn hết'),
              ),
            ),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final b in Brands.all)
                FilterChip(
                  showCheckmark: false,
                  avatar: CircleAvatar(
                    backgroundColor: Color(b.colorHex),
                    child: _brands.contains(b.id)
                        ? const Icon(Icons.check, size: 14, color: Colors.white)
                        : null,
                  ),
                  label: Text(b.name),
                  selected: _brands.contains(b.id),
                  onSelected: (v) => setState(() => _brands =
                      v ? {..._brands, b.id} : ({..._brands}..remove(b.id))),
                ),
            ]),
          ]);

  Widget _paymentsPage(ThemeData theme) => _pageBody(theme,
          title: 'Bạn có ví, thẻ nào?',
          subtitle: 'Nhiều deal chỉ dùng được khi trả bằng một ví hay thẻ nhất định. '
              'Không chọn gì thì app hiện mọi deal.',
          children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final p in PaymentMethod.values)
                FilterChip(
                  label: Text(p.label),
                  selected: _payments.contains(p),
                  onSelected: (v) => setState(() => _payments =
                      v ? {..._payments, p} : ({..._payments}..remove(p))),
                ),
            ]),
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Báo khi có deal hời mới'),
              subtitle: const Text('Chỉ deal của quán bạn chọn và ví/thẻ bạn có'),
              value: _notify,
              onChanged: (v) => setState(() => _notify = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Gửi thống kê ẩn danh'),
              subtitle: const Text('Báo lỗi và số lần mở deal, giúp app tốt hơn. '
                  'Không gồm thông tin cá nhân.'),
              value: _shareStats,
              onChanged: (v) => setState(() => _shareStats = v),
            ),
          ]);
}
