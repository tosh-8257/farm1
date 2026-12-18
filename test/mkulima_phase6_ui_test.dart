import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:farm/pages/mkulima/mkulima_automations_page.dart';
import 'package:farm/pages/mkulima/mkulima_admin_dashboard_page.dart';

void main() {
  testWidgets(
      'MkulimaAutomationsPage renders low-balance top-up banner, runs automation, and shows Mkulima Usage Fees run history',
      (tester) async {
    var ranId = '';
    var topUpTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MkulimaAutomationsPage(
          onTopUpTap: () => topUpTapped = true,
          listAgentsFn: () async => {'agents': []},
          listAutomationsFn: () async => {
            'automations': [
              {
                'id': 'auto-1',
                'name': 'Daily Maize Brief',
                'trigger_type': 'schedule',
                'cron_expression': 'daily',
                'prompt': 'Summarize Nairobi maize prices.',
                'status': 'active',
              },
              {
                'id': 'auto-2',
                'name': 'Deposit Alert Agent',
                'trigger_type': 'event',
                'event_type': 'deposit_received',
                'prompt': 'Reconcile incoming deposit.',
                'status': 'paused_low_balance',
              },
            ],
          },
          runAutomationFn: (id) async {
            ranId = id;
            return {
              'automation': {
                'id': id,
                'name': 'Daily Maize Brief',
                'trigger_type': 'schedule',
                'cron_expression': 'daily',
                'prompt': 'Summarize Nairobi maize prices.',
                'status': 'active',
              },
              'run': {
                'id': 'run-1',
                'status': 'completed',
                'billing_description': 'Mkulima Usage Fees',
                'billing_display_label': 'Mkulima Usage Fees — KSh 4.80',
                'output_summary': 'Maize averaged KSh 3,400.',
              },
            };
          },
          listRunsFn: (_) async => {
            'runs': [
              {
                'id': 'run-1',
                'status': 'completed',
                'billing_description': 'Mkulima Usage Fees',
                'billing_display_label': 'Mkulima Usage Fees — KSh 4.80',
                'output_summary': 'Maize averaged KSh 3,400.',
              },
            ],
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Daily Maize Brief'), findsOneWidget);
    expect(find.text('Deposit Alert Agent'), findsOneWidget);
    expect(find.text('Paused — Top up FARM Wallet'), findsOneWidget);
    expect(find.text('Top up FARM Wallet'), findsOneWidget);

    await tester.tap(find.text('Top up FARM Wallet'));
    await tester.pumpAndSettle();
    expect(topUpTapped, isTrue);

    await tester.tap(find.text('Run Now').first);
    await tester.pumpAndSettle();
    expect(ranId, 'auto-1');

    await tester.tap(find.text('History').first);
    await tester.pumpAndSettle();
    expect(find.text('Mkulima Usage Fees — KSh 4.80'), findsOneWidget);
  });

  testWidgets('MkulimaAutomationsPage creates a new automation from sheet',
      (tester) async {
    var createdName = '';

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MkulimaAutomationsPage(
          listAgentsFn: () async => {'agents': []},
          listAutomationsFn: () async => {'automations': []},
          createAutomationFn: ({
            required String name,
            required String prompt,
            String triggerType = 'schedule',
            String? cronExpression,
            String? eventType,
            String? agentId,
          }) async {
            createdName = name;
            return {
              'id': 'auto-new',
              'name': name,
              'prompt': prompt,
              'trigger_type': triggerType,
              'cron_expression': cronExpression ?? 'daily',
              'status': 'active',
            };
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No automations yet'), findsOneWidget);
    await tester.tap(find.text('New Automation'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Weekly FX Digest');
    await tester.enterText(
        find.byType(TextField).at(1), 'Summarize USD/KES rate movements.');
    await tester.tap(find.text('Save Automation'));
    await tester.pumpAndSettle();

    expect(createdName, 'Weekly FX Digest');
    expect(find.text('Weekly FX Digest'), findsOneWidget);
  });

  testWidgets('MkulimaAdminDashboardPage blocks non-admin users gracefully',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MkulimaAdminDashboardPage(isAdminOverride: false),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Admin access required'), findsOneWidget);
  });

  testWidgets(
      'MkulimaAdminDashboardPage renders Overview KPIs, Finance, Pricing & resolves System Alerts for admins',
      (tester) async {
    var resolvedId = '';

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MkulimaAdminDashboardPage(
          isAdminOverride: true,
          overviewFn: () async => {
            'users': {'total_users': 128},
            'agents': {'active_agents': 15},
            'automations': {'active_automations': 9, 'failure_rate_pct': 1.5},
            'computers': {'active_computers': 2, 'total_computers': 5},
            'finance_internal': {
              'total_customer_usage_farm': 1200,
              'internal_provider_cost_farm': 1000,
              'internal_service_fee_farm': 200,
              'gross_margin_farm': 200,
              'gross_margin_pct': 16.67,
            },
            'alerts': {'open_alerts': 1, 'critical_alerts': 0},
          },
          financeFn: () async => {
            'summary': {
              'total_provider_cost_usd': 7.5,
              'total_provider_cost_farm': 1000,
              'total_service_fee_farm': 200,
              'gross_margin_pct': 16.67,
            },
            'by_provider': [
              {
                'provider': 'xai',
                'count': 40,
                'provider_cost_farm': 800,
                'service_fee_farm': 160,
                'customer_charge_farm': 960,
              },
            ],
          },
          pricingFn: () async => {
            'pricing': [
              {
                'model_key': 'xai:grok-4.3',
                'provider': 'xai',
                'model': 'grok-4.3',
                'input_per_million_usd': 3,
                'output_per_million_usd': 15,
                'service_fee_rate': 0.2,
              },
            ],
          },
          monitoringFn: () async => {
            'status': 'healthy',
            'services': {
              'postgresql': {'status': 'up', 'latency_ms': 4},
              'grok_ai': {'status': 'ready'},
              'vultr_computers': {'status': 'unconfigured'},
            },
          },
          alertsFn: () async => {
            'alerts': [
              {
                'id': 'alert-1',
                'severity': 'warning',
                'title': 'Automation circuit breaker tripped',
                'message': 'Paused after 3 failures.',
              },
            ],
          },
          acknowledgeAlertFn: (_) async => {'alert': {}},
          resolveAlertFn: (id) async {
            resolvedId = id;
            return {'alert': {}};
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('128'), findsOneWidget);
    expect(find.text('KSh 200'), findsOneWidget);

    await tester.tap(find.text('Monitoring & Alerts'));
    await tester.pumpAndSettle();
    expect(find.text('HEALTHY'), findsOneWidget);
    expect(find.text('Automation circuit breaker tripped'), findsOneWidget);

    await tester.tap(find.text('Resolve'));
    await tester.pumpAndSettle();
    expect(resolvedId, 'alert-1');
    expect(find.text('No open system alerts.'), findsOneWidget);
  });
}
