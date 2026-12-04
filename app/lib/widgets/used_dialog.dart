import 'package:deal_core/deal_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Asks how much using [deal] saved, prefilled with [estimatedSaving].
/// Returns the amount in VND, or null when cancelled.
Future<int?> showUsedDialog(BuildContext context, Deal deal) =>
    showDialog<int>(context: context, builder: (_) => _UsedDialog(deal));

class _UsedDialog extends StatefulWidget {
  const _UsedDialog(this.deal);

  final Deal deal;

  @override
  State<_UsedDialog> createState() => _UsedDialogState();
}

class _UsedDialogState extends State<_UsedDialog> {
  late final _field = TextEditingController(
      text: switch (estimatedSaving(widget.deal)) {
    final v? => groupThousands(v),
    null => '',
  });

  int? get _amount => int.tryParse(_field.text.replaceAll('.', ''));

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Bạn tiết kiệm được bao nhiêu?'),
        content: TextField(
          controller: _field,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [_ThousandsFormatter()],
          decoration: const InputDecoration(
            labelText: 'Số tiền (ước tính, sửa nếu khác)',
            suffixText: 'đ',
          ),
          onChanged: (_) => setState(() {}),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Huỷ'),
          ),
          TextButton(
            onPressed: _amount == null ? null : () => Navigator.pop(context, _amount),
            child: const Text('Lưu'),
          ),
        ],
      );
}

/// 45000 -> "45.000".
String groupThousands(int v) =>
    v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => '.');

/// Keeps digits only and shows them as "12.000".
class _ThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue next) {
    final digits = next.text.replaceAll(RegExp(r'\D'), '');
    // Cap at 9 digits: no drink deal saves a billion đồng.
    final v = int.tryParse(digits.length > 9 ? digits.substring(0, 9) : digits);
    final text = v == null ? '' : groupThousands(v);
    return TextEditingValue(
        text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}
