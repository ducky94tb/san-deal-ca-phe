import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../reminders.dart';
import '../ui.dart';
import '../widgets/used_dialog.dart';

class DealDetailScreen extends StatelessWidget {
  const DealDetailScreen({super.key, required this.deal});

  final Deal deal;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.state(context);
    final theme = Theme.of(context);
    final color = brandColor(deal.brandId);
    final status = statusOf(deal, state.now);

    Widget row(IconData icon, String label, String value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: 12),
            SizedBox(
                width: 110,
                child: Text(label,
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant))),
            Expanded(
                child: Text(value,
                    style: const TextStyle(fontWeight: FontWeight.w600))),
          ]),
        );

    final validity = [
      if (deal.validFrom != null) 'Từ ${formatDate(deal.validFrom!)}',
      if (deal.validTo != null) 'đến ${formatDate(deal.validTo!)}',
    ].join(' ');

    return Scaffold(
      appBar: AppBar(
        title: Text(brandName(deal.brandId)),
        actions: [
          IconButton(
            tooltip: state.isSaved(deal.id) ? 'Bỏ lưu' : 'Lưu deal',
            icon: Icon(state.isSaved(deal.id) ? Icons.bookmark : Icons.bookmark_border),
            onPressed: () => _toggleSaved(context),
          ),
          if (deal.source == DealSource.manual)
            IconButton(
              tooltip: 'Xoá deal',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                await state.removeManual(deal.id);
                if (context.mounted) Navigator.pop(context);
              },
            ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        if (deal.imageUrl != null)
          AspectRatio(
            aspectRatio: 770 / 370,
            child: Image.network(
              deal.imageUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(color: color.withValues(alpha: 0.1)),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, children: [
              Pill(status.label,
                  color: status == DealStatus.active ? Colors.green : Colors.grey),
              if (state.isHotDeal(deal))
                const Pill('Deal hời',
                    color: Color(0xFFE8590C),
                    icon: Icons.local_fire_department,
                    strong: true),
            ]),
            const SizedBox(height: 10),
            Text(dealHeadline(deal),
                style: theme.textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800, color: color)),
            const SizedBox(height: 6),
            Text(deal.title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 16),
            if (deal.codes.isNotEmpty) ...[
              Text('Mã ưu đãi', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              for (final c in deal.codes) _CodeTile(deal: deal, code: c, color: color),
              const SizedBox(height: 10),
            ],
            if (validity.isNotEmpty) row(Icons.event, 'Thời gian', validity),
            if (deal.minOrder != null)
              row(Icons.receipt_long, 'Đơn tối thiểu', formatVnd(deal.minOrder!)),
            row(
              Icons.account_balance_wallet_outlined,
              'Thanh toán',
              deal.payments.isEmpty
                  ? 'Không yêu cầu'
                  : deal.payments.map((p) => p.label).join(' hoặc '),
            ),
            row(Icons.public, 'Nguồn', deal.source.label),
            if (deal.summary.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(deal.summary, style: theme.textTheme.bodyLarge),
            ],
            if (deal.note != null && deal.note!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(deal.note!, style: theme.textTheme.bodyLarge),
            ],
            const SizedBox(height: 20),
            if (deal.url != null)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Xem thể lệ đầy đủ'),
                  onPressed: () {
                    AppScope.telemetryOf(context).sourceOpened(deal);
                    launchUrl(Uri.parse(deal.url!),
                        mode: LaunchMode.externalApplication);
                  },
                ),
              ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Tôi đã dùng'),
                onPressed: () => _markUsed(context),
              ),
            ),
            if (state.timesUsed(deal.id) > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Center(
                  child: Text('Đã dùng ${state.timesUsed(deal.id)} lần',
                      style: theme.textTheme.bodySmall),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              'Thể lệ có thể thay đổi; luôn kiểm tra ở trang gốc trước khi dùng.',
              style: theme.textTheme.bodySmall,
            ),
          ]),
        ),
      ]),
    );
  }
}

extension on DealDetailScreen {
  Future<void> _toggleSaved(BuildContext context) async {
    final state = AppScope.state(context);
    final messenger = ScaffoldMessenger.of(context);
    final reminders = AppScope.remindersOf(context);
    final telemetry = AppScope.telemetryOf(context);
    final saving = !state.isSaved(deal.id);
    await state.toggleSaved(deal);
    if (!saving) return;
    telemetry.dealSaved(deal);
    final remind =
        state.settings.remindSaved && reminderTime(deal, state.now) != null;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(remind
              ? 'Đã lưu. Sẽ nhắc bạn 1 ngày trước hạn.'
              : 'Đã lưu.')));
    if (remind) await reminders?.ensurePermission();
  }

  Future<void> _markUsed(BuildContext context) async {
    final state = AppScope.state(context);
    final messenger = ScaffoldMessenger.of(context);
    final telemetry = AppScope.telemetryOf(context);
    final amount = await showUsedDialog(context, deal);
    if (amount == null) return;
    final entry = await state.addUsed(deal, amount);
    telemetry.dealUsed(deal);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Đã cộng ${formatVnd(amount)}'),
        action: SnackBarAction(
            label: 'Hoàn tác', onPressed: () => state.removeUsed(entry.id)),
      ));
  }
}

class _CodeTile extends StatelessWidget {
  const _CodeTile({required this.deal, required this.code, required this.color});

  final Deal deal;
  final String code;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.only(left: 14),
        decoration: BoxDecoration(
          border: Border.all(color: color.withValues(alpha: 0.5)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(children: [
          Expanded(
            child: Text(code,
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    color: color)),
          ),
          TextButton.icon(
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Sao chép'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              AppScope.telemetryOf(context).codeCopied(deal);
              ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Đã sao chép mã $code')));
            },
          ),
        ]),
      );
}
