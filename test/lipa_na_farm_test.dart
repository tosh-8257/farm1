import 'package:farm/pages/lipa_na_farm/lipa_na_farm_logic.dart';
import 'package:farm/pages/lipa_na_farm/lipa_na_farm_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Lipa na FARM logic', () {
    test('module flag comes only from platform status', () {
      expect(lipaEnabledFromStatus(null), isFalse);
      expect(
        lipaEnabledFromStatus({
          'data': {
            'modules': [
              {'id': 'lipa_na_farm', 'enabled': false},
            ],
          },
        }),
        isFalse,
      );
      expect(
        lipaEnabledFromStatus({
          'data': {
            'modules': [
              {'id': 'lipa_na_farm', 'enabled': true},
            ],
          },
        }),
        isTrue,
      );
    });

    test('validates till, paybill and mobile fields', () {
      expect(
        validateLipa(kind: LipaKind.till, number: '247247', amount: '100'),
        isNull,
      );
      expect(
        validateLipa(kind: LipaKind.till, number: '12', amount: '100'),
        'Enter a valid till number',
      );
      expect(
        validateLipa(kind: LipaKind.paybill, number: '888880', amount: '100'),
        'Enter the paybill account number',
      );
      expect(
        validateLipa(
          kind: LipaKind.paybill,
          number: '888880',
          account: 'INV-1',
          amount: '100',
        ),
        isNull,
      );
      expect(
        validateLipa(
          kind: LipaKind.mobile,
          number: '+254 712 345 678',
          amount: '100',
        ),
        isNull,
      );
      expect(
        validateLipa(kind: LipaKind.mobile, number: '12345', amount: '100'),
        'Enter a valid Kenyan mobile number',
      );
      expect(
        validateLipa(kind: LipaKind.till, number: '247247', amount: '5'),
        'Minimum payment is KES 10',
      );
      expect(
        validateLipa(kind: LipaKind.till, number: '247247', amount: '300000'),
        'Maximum payment is KES 250,000',
      );
    });

    test('normalises Kenyan numbers and previews the 1.5% fee', () {
      expect(normalizeKenyanMobile('254712345678'), '0712345678');
      expect(normalizeKenyanMobile('0112345678'), '0112345678');
      final p = previewFee(1000, 150);
      expect(p.fee, 15);
      expect(p.total, 1015);
      expect(kes(250000), '250,000');
      expect(kes(1015.5), '1,015.50');
    });

    test('labels targets and statuses', () {
      expect(
        lipaTarget({'kind': 'till', 'destination': '247247'}),
        'Till 247247',
      );
      expect(
        lipaTarget({
          'kind': 'paybill',
          'destination': '888880',
          'account_reference': 'A1',
        }),
        'Paybill 888880 · Acc A1',
      );
      expect(lipaStatusLabel('refunded'), 'Not sent, refunded');
      expect(lipaIdempotencyKey(), startsWith('lnf-'));
      expect(lipaIdempotencyKey().length, greaterThanOrEqualTo(8));
    });
  });

  group('Lipa na FARM widgets', () {
    testWidgets('Home shortcut is hidden while the module is off', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: LipaNaFarmButton(preview: false)),
        ),
      );
      expect(find.text('Lipa na FARM'), findsNothing);
    });

    testWidgets('Home shortcut shows when the module is on', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: LipaNaFarmButton(preview: true)),
        ),
      );
      expect(find.text('Lipa na FARM'), findsOneWidget);
    });

    testWidgets('pay screen has Till, Paybill and Mobile tabs', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: LipaNaFarmPage(loadRecents: false)),
      );
      expect(find.text('Till'), findsOneWidget);
      expect(find.text('Paybill'), findsOneWidget);
      expect(find.text('Mobile'), findsOneWidget);
      expect(find.byKey(const Key('lipa-account')), findsNothing);
      await tester.tap(find.text('Paybill'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('lipa-account')), findsOneWidget);
      await tester.tap(find.byKey(const Key('lipa-continue')));
      await tester.pump();
      expect(find.text('Enter a valid paybill number'), findsOneWidget);
    });

    testWidgets('confirmation shows recipient name, fee and total', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: LipaConfirmSheet(
              quote: {
                'kind': 'till',
                'destination': '247247',
                'recipient_name': 'Mama Mboga',
                'name_verified': true,
                'amount': 1000,
                'fee': 15,
                'total': 1015,
                'fee_bps': 150,
              },
            ),
          ),
        ),
      );
      expect(find.text('Mama Mboga'), findsOneWidget);
      expect(find.text('Fee (1.5%)'), findsOneWidget);
      expect(find.text('15 FARM'), findsOneWidget);
      expect(find.text('1,015 FARM'), findsOneWidget);
    });
  });
}
