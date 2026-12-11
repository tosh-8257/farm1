import 'package:farm/core/glass.dart';
import 'package:flutter/material.dart';
import '/widgets/common/back_chevron.dart';
// Removed unused import
import '/backend/services/api_service.dart';
import '/flutter_flow/flutter_flow_util.dart';

class RequestMoneyWidget extends StatefulWidget {
  const RequestMoneyWidget({super.key});

  static const routeName = 'RequestMoney';

  @override
  State<RequestMoneyWidget> createState() => _RequestMoneyWidgetState();
}

class _RequestMoneyWidgetState extends State<RequestMoneyWidget> {
  final _recipientCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _recipientCtrl.dispose();
    _amountCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final recipient = _recipientCtrl.text.trim();
    final amount = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    final desc = _descCtrl.text.trim();
    if (recipient.isEmpty || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('common.all_fields_required'.tr())));
      return;
    }

    try {
      setState(() => _submitting = true);
      final expiresAt = DateTime.now()
          .toUtc()
          .add(const Duration(hours: 12))
          .toIso8601String();
      await ApiService.request(
        method: 'POST',
        path: '/payment-requests/request',
        body: {
          'recipient_identifier': recipient,
          'amount': amount,
          'description': desc,
          'expires_at': expiresAt,
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('common.request_created'.tr())),
      );
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('common.failed'.tr())),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FarmGlassBackdrop(child: Scaffold(
      appBar: AppBar(
        leading: const BackChevron(),
        title: Text('common.request_money'.tr()),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
              controller: _recipientCtrl,
              decoration: InputDecoration(labelText: 'common.recipient'.tr()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'common.amount'.tr()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              decoration: InputDecoration(labelText: 'common.description'.tr()),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text('common.send'.tr()),
              ),
            ),
          ],
        ),
      ),
    ));
  }
}
