import 'dart:io';
import 'dart:ui' as ui;

import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../config.dart';
import '../ui.dart';
import '../widgets/savings_card.dart';

String savingsShareText(int month, int total, String link) =>
    'Tháng $month mình tiết kiệm ${formatVnd(total)} nhờ Săn Deal $link';

/// What the user saved, month by month, from deals marked "Tôi đã dùng".
class SavingsScreen extends StatefulWidget {
  const SavingsScreen({super.key});

  @override
  State<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends State<SavingsScreen> {
  final _card = GlobalKey();

  /// Months back from the current one.
  int _back = 0;
  bool _sharing = false;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.state(context);
    final theme = Theme.of(context);
    final n = state.now;
    final m = DateTime(n.year, n.month - _back);
    final (:total, :items) = state.savingsFor(m.year, m.month);

    return Scaffold(
      appBar: AppBar(title: const Text('Tiết kiệm')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        Row(children: [
          IconButton(
            tooltip: 'Tháng trước',
            icon: const Icon(Icons.chevron_left),
            onPressed: () => setState(() => _back++),
          ),
          Expanded(
            child: Text('Tháng ${m.month}/${m.year}',
                textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
          ),
          IconButton(
            tooltip: 'Tháng sau',
            icon: const Icon(Icons.chevron_right),
            onPressed: _back == 0 ? null : () => setState(() => _back--),
          ),
        ]),
        const SizedBox(height: 8),
        RepaintBoundary(
          key: _card,
          child: SavingsCard(
              year: m.year, month: m.month, total: total, count: items.length),
        ),
        if (total > 0) ...[
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            icon: const Icon(Icons.ios_share),
            label: const Text('Chia sẻ'),
            onPressed: _sharing ? null : () => _share(m.month, total),
          ),
        ],
        const SizedBox(height: 16),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Chưa có deal nào được đánh dấu đã dùng trong tháng này.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        for (final u in items)
          Dismissible(
            key: ValueKey(u.id),
            direction: DismissDirection.endToStart,
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.only(right: 16),
              color: theme.colorScheme.errorContainer,
              child: const Icon(Icons.delete_outline),
            ),
            onDismissed: (_) => state.removeUsed(u.id),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(backgroundColor: brandColor(u.brandId), radius: 6),
              title: Text(u.title, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('${brandName(u.brandId)} · ${formatDate(u.usedAt)}'),
              trailing: Text(formatVnd(u.amountVnd),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        if (items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Số tiền do bạn nhập, là ước tính. Vuốt sang trái để xoá.',
                style: theme.textTheme.bodySmall),
          ),
      ]),
    );
  }

  Future<void> _share(int month, int total) async {
    setState(() => _sharing = true);
    final box = context.findRenderObject() as RenderBox?;
    try {
      final boundary =
          _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('${(await getTemporaryDirectory()).path}/san-deal-tiet-kiem.png');
      await file.writeAsBytes(png!.buffer.asUint8List());
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: savingsShareText(month, total, siteUrl),
        // iPad needs an anchor for the share sheet.
        sharePositionOrigin:
            box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ));
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }
}
