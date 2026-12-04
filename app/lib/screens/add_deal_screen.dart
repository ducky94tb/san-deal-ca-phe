import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';

import '../ui.dart';

/// Add a deal seen somewhere the app can't read (Highlands app, ShopeeFood,
/// GrabFood, a bank PDF...). Pasting the promo text fills the form.
class AddDealScreen extends StatefulWidget {
  const AddDealScreen({super.key});

  @override
  State<AddDealScreen> createState() => _AddDealScreenState();
}

class _AddDealScreenState extends State<AddDealScreen> {
  final _form = GlobalKey<FormState>();
  final _paste = TextEditingController();
  final _title = TextEditingController();
  final _amount = TextEditingController();
  final _percent = TextEditingController();
  final _cap = TextEditingController();
  final _minOrder = TextEditingController();
  final _codes = TextEditingController();
  final _url = TextEditingController();
  final _note = TextEditingController();
  String _brand = Brands.highlands.id;
  DealType _type = DealType.bogo;
  DateTime? _validTo;
  Set<PaymentMethod> _payments = {};

  @override
  void dispose() {
    for (final c in [_paste, _title, _amount, _percent, _cap, _minOrder, _codes, _url, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _readPasted() {
    final text = _paste.text.trim();
    if (text.isEmpty) return;
    final lines = text.split('\n').where((l) => l.trim().isNotEmpty).toList();
    final p = parsePromo(title: lines.first, body: lines.skip(1).join('\n'));
    final brands = Brands.detect(text);
    final url = RegExp(r'https?://\S+').firstMatch(text)?[0];
    setState(() {
      if (brands.isNotEmpty) _brand = brands.first.id;
      _type = p.type;
      _title.text = lines.first.trim();
      _amount.text = p.amountOff?.toString() ?? '';
      _percent.text = p.percentOff?.toString() ?? '';
      _cap.text = p.maxDiscount?.toString() ?? '';
      _minOrder.text = p.minOrder?.toString() ?? '';
      _codes.text = p.codes.join(', ');
      _validTo = p.validTo;
      _payments = {...p.payments};
      if (url != null) _url.text = url;
      _note.text = text;
    });
  }

  int? _money(TextEditingController c) {
    final t = c.text.trim();
    if (t.isEmpty) return null;
    return int.tryParse(t.replaceAll(RegExp(r'[.,\s]'), '')) ?? parseVnd(t);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final deal = Deal(
      id: 'manual:${DateTime.now().microsecondsSinceEpoch}',
      brandId: _brand,
      source: DealSource.manual,
      title: _title.text.trim(),
      type: _type,
      amountOff: _type == DealType.amountOff ? _money(_amount) : null,
      percentOff: _type == DealType.percentOff ? int.tryParse(_percent.text.trim()) : null,
      maxDiscount: _type == DealType.percentOff ? _money(_cap) : null,
      minOrder: _money(_minOrder),
      codes: _codes.text
          .split(RegExp(r'[,\s]+'))
          .map((c) => c.trim().toUpperCase())
          .where((c) => c.isNotEmpty)
          .toList(),
      payments: _payments,
      validTo: _validTo,
      url: _url.text.trim().isEmpty ? null : _url.text.trim(),
      note: _note.text.trim(),
      firstSeenAt: DateTime.now(),
    );
    AppScope.telemetryOf(context).manualDealAdded(deal);
    await AppScope.state(context).addManual(deal);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    InputDecoration dec(String label, {String? hint, String? suffix}) =>
        InputDecoration(labelText: label, hintText: hint, suffixText: suffix);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Thêm deal'),
        actions: [TextButton(onPressed: _save, child: const Text('Lưu'))],
      ),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          TextField(
            controller: _paste,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Dán nội dung khuyến mãi (tuỳ chọn)',
              hintText: 'VD: Highlands giảm 35k cho đơn từ 99k, nhập mã HL35, HSD 31/12/2026',
              border: OutlineInputBorder(),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              icon: const Icon(Icons.auto_fix_high),
              label: const Text('Tự điền từ nội dung'),
              onPressed: _readPasted,
            ),
          ),
          DropdownButtonFormField<String>(
            initialValue: _brand,
            decoration: dec('Quán'),
            items: [
              for (final b in Brands.all) DropdownMenuItem(value: b.id, child: Text(b.name)),
            ],
            onChanged: (v) => setState(() => _brand = v!),
          ),
          TextFormField(
            controller: _title,
            decoration: dec('Tiêu đề'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Nhập tiêu đề' : null,
          ),
          DropdownButtonFormField<DealType>(
            initialValue: _type,
            decoration: dec('Loại ưu đãi'),
            items: [
              for (final t in DealType.values) DropdownMenuItem(value: t, child: Text(t.label)),
            ],
            onChanged: (v) => setState(() => _type = v!),
          ),
          if (_type == DealType.amountOff)
            TextFormField(
              controller: _amount,
              keyboardType: TextInputType.number,
              decoration: dec('Số tiền giảm', hint: '35000 hoặc 35k', suffix: 'đ'),
            ),
          if (_type == DealType.percentOff)
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _percent,
                  keyboardType: TextInputType.number,
                  decoration: dec('Giảm', suffix: '%'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _cap,
                  keyboardType: TextInputType.number,
                  decoration: dec('Tối đa', suffix: 'đ'),
                ),
              ),
            ]),
          TextFormField(
            controller: _minOrder,
            keyboardType: TextInputType.number,
            decoration: dec('Đơn tối thiểu', suffix: 'đ'),
          ),
          TextFormField(controller: _codes, decoration: dec('Mã (cách nhau bởi dấu phẩy)')),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event),
            title: Text(_validTo == null ? 'Hạn sử dụng: chưa chọn' : 'HSD: ${formatDate(_validTo!)}'),
            trailing: _validTo == null
                ? null
                : IconButton(icon: const Icon(Icons.clear), onPressed: () => setState(() => _validTo = null)),
            onTap: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: _validTo ?? now,
                firstDate: now.subtract(const Duration(days: 30)),
                lastDate: now.add(const Duration(days: 730)),
              );
              if (picked != null) setState(() => _validTo = picked);
            },
          ),
          const SizedBox(height: 4),
          Text('Cần thanh toán bằng (bỏ trống nếu không yêu cầu)', style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final p in PaymentMethod.values)
              FilterChip(
                label: Text(p.label),
                selected: _payments.contains(p),
                onSelected: (v) => setState(
                    () => _payments = v ? {..._payments, p} : ({..._payments}..remove(p))),
              ),
          ]),
          TextFormField(controller: _url, keyboardType: TextInputType.url, decoration: dec('Link (tuỳ chọn)')),
          TextFormField(controller: _note, minLines: 1, maxLines: 5, decoration: dec('Ghi chú')),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('Lưu deal')),
        ]),
      ),
    );
  }
}
