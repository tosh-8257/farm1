import 'package:flutter/material.dart';

import '/backend/api_requests/business_ops_api.dart';
import '/backend/api_requests/onchain_withdraw_api.dart';
import '/pages/business/ops/ops_ui.dart';
import 'onchain_withdraw_form.dart';

/// Personal on-chain withdrawal: FARM balance -> ALGO, FARM or USDC on Algorand.
class OnchainWithdrawPage extends StatelessWidget {
  const OnchainWithdrawPage({super.key, this.available});
  final double? available;

  static String routeName = 'onchainWithdraw';
  static String routePath = '/withdraw-onchain';

  @override
  Widget build(BuildContext context) => BizScaffold(
        title: 'Withdraw crypto',
        body: OnchainWithdrawForm(
          available: available,
          submit: OnchainWithdrawApi.create,
          onSubmitted: (res) {
            Navigator.of(context).pushReplacement(MaterialPageRoute(
              builder: (_) => OnchainWithdrawStatusPage(initial: res),
            ));
          },
        ),
      );
}

/// Business payout on chain, from the business wallet (Owner/Finance + PIN).
class BusinessOnchainPayoutPage extends StatelessWidget {
  const BusinessOnchainPayoutPage({super.key});

  @override
  Widget build(BuildContext context) => BizScaffold(
        title: 'On-chain payout',
        body: OnchainWithdrawForm(
          business: true,
          submit: (body) => BusinessOpsApi.requestPayout({
            'amount': body['amount'],
            'method': 'ONCHAIN',
            'crypto_currency': body['asset'],
            'crypto_address': body['address'],
            'idempotency_key': body['idempotency_key'],
            if (body['pin'] != null) 'pin': body['pin'],
            if (body['biometric_auth'] == true) 'biometric_auth': true,
            if (body['device_fingerprint'] != null) 'device_fingerprint': body['device_fingerprint'],
          }),
          onSubmitted: (res) {
            final onchain = res['onchain'] is Map ? Map<String, dynamic>.from(res['onchain'] as Map) : <String, dynamic>{};
            Navigator.of(context).pushReplacement(MaterialPageRoute(
              builder: (_) => OnchainWithdrawStatusPage(
                poll: false,
                initial: {
                  'reference': res['reference'],
                  'status': '${res['status'] ?? 'queued'}'.toLowerCase() == 'processing'
                      ? 'queued'
                      : res['status'],
                  'amount_farm': res['amount'],
                  'fee_farm': res['fee'],
                  ...onchain,
                },
              ),
            ));
          },
        ),
      );
}
