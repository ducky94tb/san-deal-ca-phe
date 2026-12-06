import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import '../state.dart';
import '../ui.dart';
import 'about_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.state(context);
    final push = AppScope.pushOf(context);
    final s = state.settings;
    final theme = Theme.of(context);

    Future<void> save(Settings next) async {
      await state.updateSettings(next);
      await push.sync(next);
    }

    Widget header(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
          child: Text(text,
              style: theme.textTheme.titleSmall
                  ?.copyWith(color: theme.colorScheme.primary)),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt')),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        header('Ví, thẻ, app bạn đang dùng'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final p in PaymentMethod.values)
              FilterChip(
                label: Text(p.label),
                selected: s.myPayments.contains(p),
                onSelected: (v) => save(s.copyWith(
                    myPayments:
                        v ? {...s.myPayments, p} : ({...s.myPayments}..remove(p)))),
              ),
          ]),
        ),
        SwitchListTile(
          title: const Text('Chỉ hiện deal mình dùng được'),
          subtitle: const Text('Ẩn deal cần ví/thẻ bạn không có'),
          value: s.onlyUsable,
          onChanged: (v) => save(s.copyWith(onlyUsable: v)),
        ),
        header('Thế nào là "deal hời"'),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Text('Luôn tính: miễn phí đồ uống, mua 1 tặng 1. '
              'Với deal giảm tiền: giảm từ mức dưới trở lên (deal giảm % tính theo mức tối đa).'),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: SegmentedButton<int>(
            segments: [
              for (final v in const [20000, 35000, 45000])
                ButtonSegment(value: v, label: Text('≥ ${formatVndShort(v)}')),
            ],
            selected: {s.hotThreshold},
            onSelectionChanged: (v) => save(s.copyWith(hotThreshold: v.first)),
          ),
        ),
        header('Thông báo'),
        SwitchListTile(
          title: const Text('Báo khi có deal hời mới'),
          subtitle: Text(push.available
              ? 'Cho các quán bạn theo dõi và ví/thẻ bạn có (mức ≥ 20k)'
              : 'Chưa kết nối Firebase: xem README, mục "Thông báo đẩy"'),
          value: s.notify,
          onChanged: push.available ? (v) => save(s.copyWith(notify: v)) : null,
        ),
        SwitchListTile(
          title: const Text('Nhắc deal đã lưu sắp hết hạn'),
          subtitle: const Text('Một lần, lúc 9 giờ sáng ngày trước hạn'),
          value: s.remindSaved,
          onChanged: (v) => save(s.copyWith(remindSaved: v)),
        ),
        header('Quán theo dõi'),
        for (final b in Brands.all)
          CheckboxListTile(
            title: Text(b.name),
            secondary: CircleAvatar(backgroundColor: Color(b.colorHex), radius: 8),
            value: s.brands.contains(b.id),
            onChanged: (v) => save(s.copyWith(
                brands: v! ? {...s.brands, b.id} : ({...s.brands}..remove(b.id)))),
          ),
        header('Nguồn dữ liệu'),
        ListTile(
          title: Text('Tự động: ${[
            for (final src in DealSource.values)
              if (src != DealSource.manual && src != DealSource.community) src.label,
          ].join(', ')}'),
          subtitle: Text(dealsUrl.isEmpty ? 'Đang dùng dữ liệu mẫu' : dealsUrl),
        ),
        const ListTile(
          title: Text('Tự thêm'),
          subtitle: Text('App Highlands, ShopeeFood, GrabFood, Techcombank...: '
              'bấm "Thêm deal" và dán nội dung'),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: const Text('Giới thiệu, quyền riêng tư, góp ý'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AboutScreen())),
        ),
      ]),
    );
  }
}
