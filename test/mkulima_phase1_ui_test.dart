import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:farm/backend/api_requests/mkulima_api.dart';
import 'package:farm/backend/services/api_service.dart';
import 'package:farm/pages/mkulima/mkulima_billing_page.dart';
import 'package:farm/pages/mkulima/mkulima_chat_page.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: ThemeData.dark(),
      home: child,
    );

void main() {
  testWidgets('MkulimaChatPage shows Phase 1 welcome heading and streams reply', (tester) async {
    await tester.pumpWidget(
      _wrap(
        MkulimaChatPage(
          loadUsage: () async => {
            'available_balance_farm': 250.50,
            'today_usage_fees_farm': 12.00,
          },
          loadConversations: () async => [
            {'id': 'c1', 'title': 'Maize budget'},
          ],
          streamChat: ({
            required String message,
            String? conversationId,
            String? idempotencyKey,
            String? language,
          }) async* {
            yield const MkulimaStreamEvent(
              type: 'meta',
              data: {'conversation_id': 'c-new', 'title': 'Hello Mkulima'},
            );
            yield const MkulimaStreamEvent(type: 'delta', content: 'Habari ');
            yield const MkulimaStreamEvent(type: 'delta', content: 'Anthony!');
            yield const MkulimaStreamEvent(
              type: 'done',
              data: {
                'conversation_id': 'c-new',
                'reply': 'Habari Anthony!',
                'billing': {
                  'id': 'b1',
                  'receipt_number': 'MKU-20261218-ABCD1234',
                  'description': 'Mkulima Usage Fees',
                  'display_label': 'Mkulima Usage Fees — KSh 1.09',
                  'amount_farm': 1.09,
                  'status': 'settled',
                  'refund_status': 'none',
                },
              },
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('What are we building today?'), findsOneWidget);
    expect(find.text('KSh 250.50'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Hello Mkulima');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Habari Anthony!'), findsOneWidget);
    expect(find.text('Mkulima Usage Fees — KSh 1.09'), findsOneWidget);
  });

  testWidgets('MkulimaChatPage shows MkulimaInsufficientBalanceDialog on 402', (tester) async {
    await tester.pumpWidget(
      _wrap(
        MkulimaChatPage(
          loadUsage: () async => {'available_balance_farm': 0.0, 'today_usage_fees_farm': 0.0},
          loadConversations: () async => const [],
          streamChat: ({
            required String message,
            String? conversationId,
            String? idempotencyKey,
            String? language,
          }) async* {
            throw const ApiServiceException(
              statusCode: 402,
              code: 'MKULIMA_INSUFFICIENT_BALANCE',
              message: 'Your FARM balance is too low to use Mkulima right now.',
              data: {'available_balance_farm': 0.0, 'required_farm': 5.0},
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Hi');
    await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Top Up FARM Wallet'), findsOneWidget);
    expect(find.text('Top up FARM Wallet'), findsOneWidget);
  });

  testWidgets('MkulimaBillingPage displays ONLY Mkulima Usage Fees and saves spending limits', (tester) async {
    double? savedDaily;
    await tester.pumpWidget(
      _wrap(
        MkulimaBillingPage(
          loadUsage: () async => {
            'available_balance_farm': 500.0,
            'reserved_balance_farm': 0.0,
            'today_usage_fees_farm': 12.0,
            'month_usage_fees_farm': 45.0,
            'limits': {
              'per_operation_limit_farm': 10.0,
              'daily_limit_farm': 50.0,
              'monthly_limit_farm': 500.0,
            },
          },
          loadHistory: () async => [
            {
              'id': 'rec-1',
              'receipt_number': 'MKU-20261218-0001',
              'description': 'Mkulima Usage Fees',
              'display_label': 'Mkulima Usage Fees — KSh 12.00',
              'amount_farm': 12.0,
              'status': 'settled',
              'refund_status': 'none',
              'created_at': '2026-12-18T01:00:00Z',
            },
          ],
          loadReceipt: (id) async => {
            'id': id,
            'receipt_number': 'MKU-20261218-0001',
            'description': 'Mkulima Usage Fees',
            'display_label': 'Mkulima Usage Fees — KSh 12.00',
            'amount_farm': 12.0,
            'status': 'settled',
            'refund_status': 'none',
            'created_at': '2026-12-18T01:00:00Z',
          },
          saveLimits: ({
            double? perOperationLimitFarm,
            double? dailyLimitFarm,
            double? monthlyLimitFarm,
            bool clearPerOperation = false,
            bool clearDaily = false,
            bool clearMonthly = false,
          }) async {
            savedDaily = dailyLimitFarm;
            return {
              'per_operation_limit_farm': perOperationLimitFarm,
              'daily_limit_farm': dailyLimitFarm,
              'monthly_limit_farm': monthlyLimitFarm,
            };
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Mkulima Usage Fees — KSh 12.00'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Mkulima Usage Fees — KSh 12.00'), findsOneWidget);
    // Customer UI must NEVER expose provider cost, Grok cost, 20% markup, or margin
    expect(find.textContaining('20%'), findsNothing);
    expect(find.textContaining('Grok'), findsNothing);
    expect(find.textContaining('markup'), findsNothing);
    expect(find.textContaining('margin'), findsNothing);
    expect(find.textContaining('provider cost'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Save Spending Limits'),
      -300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(find.byType(TextField).at(1), '75');
    await tester.tap(find.text('Save Spending Limits'));
    await tester.pumpAndSettle();
    expect(savedDaily, 75.0);
  });
}
