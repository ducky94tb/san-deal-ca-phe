import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';

import '../ui.dart';
import '../widgets/deal_card.dart';
import 'add_deal_screen.dart';
import 'deal_detail_screen.dart';
import 'settings_screen.dart';

class DealsScreen extends StatelessWidget {
  const DealsScreen({super.key});

  static void openDeal(BuildContext context, Deal d) {
    AppScope.telemetryOf(context).dealOpened(d);
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => DealDetailScreen(deal: d)));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.state(context);
    final s = state.settings;
    final (:current, :ended) = state.visibleDeals();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Săn Deal Cà Phê'),
        actions: [
          IconButton(
            tooltip: 'Cài đặt',
            icon: const Icon(Icons.tune),
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Thêm deal'),
        onPressed: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => const AddDealScreen())),
      ),
      body: RefreshIndicator(
        onRefresh: state.refresh,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 96),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Row(children: [
                FilterChip(
                  avatar: const Icon(Icons.local_fire_department, size: 18),
                  label: const Text('Chỉ deal hời'),
                  selected: s.onlyHot,
                  onSelected: (v) => state.updateSettings(s.copyWith(onlyHot: v)),
                ),
                const SizedBox(width: 8),
                for (final b in Brands.all) ...[
                  FilterChip(
                    label: Text(b.name),
                    selected: s.brands.contains(b.id),
                    selectedColor: Color(b.colorHex).withValues(alpha: 0.18),
                    onSelected: (v) => state.updateSettings(s.copyWith(
                        brands: v ? {...s.brands, b.id} : ({...s.brands}..remove(b.id)))),
                  ),
                  const SizedBox(width: 8),
                ],
              ]),
            ),
            if (state.loading) const LinearProgressIndicator(),
            if (state.usingSample)
              const _Banner(
                icon: Icons.info_outline,
                text: 'Đang hiện dữ liệu mẫu. Kết nối nguồn deal theo README '
                    '(DEALS_URL) để nhận deal mới tự động.',
              ),
            if (state.error != null)
              _Banner(icon: Icons.cloud_off, text: state.error!, warn: true),
            if (state.feed != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Text(
                  '${current.length} deal đang có · cập nhật '
                  '${_ago(state.feed!.generatedAt, state.now)}',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            if (current.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Column(children: [
                  Icon(Icons.coffee_outlined,
                      size: 48, color: theme.colorScheme.outline),
                  const SizedBox(height: 8),
                  Text(
                    s.onlyHot || s.onlyUsable
                        ? 'Chưa có deal phù hợp bộ lọc. Thử tắt "Chỉ deal hời" '
                            'hoặc chọn thêm ví/thẻ trong Cài đặt.'
                        : 'Chưa có deal nào. Kéo xuống để tải lại.',
                    textAlign: TextAlign.center,
                  ),
                ]),
              ),
            for (final d in current)
              DealCard(deal: d, onTap: () => openDeal(context, d)),
            if (ended.isNotEmpty)
              Theme(
                data: theme.copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  title: Text('Đã hoặc có thể đã hết hạn (${ended.length})'),
                  children: [
                    for (final d in ended)
                      DealCard(deal: d, onTap: () => openDeal(context, d)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _ago(DateTime t, DateTime now) {
    final d = now.difference(t.toLocal());
    if (d.inMinutes < 1) return 'vừa xong';
    if (d.inMinutes < 60) return '${d.inMinutes} phút trước';
    if (d.inHours < 24) return '${d.inHours} giờ trước';
    return '${d.inDays} ngày trước';
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text, this.warn = false});

  final IconData icon;
  final String text;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: warn ? scheme.errorContainer : scheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        Icon(icon, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
      ]),
    );
  }
}
