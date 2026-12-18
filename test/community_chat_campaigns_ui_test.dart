import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:farm/pages/community/community_page.dart';
import 'package:farm/pages/community/community_group_chat_page.dart';
import 'package:farm/pages/community/community_campaigns_marketplace.dart';
import 'package:farm/pages/community/fam_conversion_pages.dart';
import 'package:farm/pages/business/ops/business_campaign_pages.dart';

void main() {
  test('Community navigation includes all 5 required tabs in exact order', () {
    expect(communityTabs, ['Me', 'Members', 'Group Chat', 'Leaderboard', 'Earn']);
  });

  test('Business campaign budget calculator multiplies reward * max participants accurately', () {
    expect(computeCampaignBudgetFam(50, 2000), 100000);
    expect(computeCampaignBudgetFam(12.5, 4), 50);
    expect(computeCampaignBudgetFam(0, 10), 0);
  });

  testWidgets('Group Chat renders online count, pinned notice, messages, and composer', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CommunityGroupChatView(
          initialInfo: const {
            'group': {'name': 'FARM Community', 'pinned_notice': 'Be respectful and stay safe.'},
            'online_count': 14,
          },
          initialMessages: const [
            {
              'id': 'm1',
              'body': 'Hello farmers!',
              'sender': {'display_name': 'Alice', 'role_badge': 'FARM Admin'},
              'reactions': {},
            },
          ],
        ),
      ),
    ));
    expect(find.text('FARM Community'), findsOneWidget);
    expect(find.text('14 online'), findsOneWidget);
    expect(find.text('Hello farmers!'), findsOneWidget);
    expect(find.byKey(const Key('community-chat-composer')), findsOneWidget);
  });

  testWidgets('Official Announcements channel renders read-only official badge', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: CommunityAnnouncementsPage(
        initialAnnouncements: [
          {'id': 'a1', 'title': 'System Upgrade', 'body': 'Scheduled maintenance complete.', 'pinned': true},
        ],
      ),
    ));
    expect(find.text('Official FARM'), findsOneWidget);
    expect(find.text('System Upgrade'), findsOneWidget);
  });

  testWidgets('Earn Campaign Marketplace renders verified business campaign cards', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(children: const [
          CampaignMarketplaceView(initialCampaigns: [
            {
              'id': 'c1',
              'business_name': 'GreenHarvest Ltd',
              'title': 'Try New Seed Catalog',
              'summary': 'Share verified feedback and earn FAM.',
              'category_code': 'product_promotion',
              'reward_per_participant_fam': 50,
              'available_slots': 120,
            },
          ]),
        ]),
      ),
    ));
    expect(find.text('GreenHarvest Ltd'), findsOneWidget);
    expect(find.text('Try New Seed Catalog'), findsOneWidget);
    expect(find.text('50 FAM'), findsOneWidget);
    expect(find.text('120 slots left'), findsOneWidget);
  });

  testWidgets('FAM Conversion screen shows Temporarily unavailable when disabled by default', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: FAMConversionPage(
        initialSummary: {
          'available_to_convert_fam': 75,
          'waiting_for_review_fam': 25,
          'fam_converted_to_farm_coin': 0,
          'conversion': {
            'enabled': false,
            'liquidity_ready': false,
            'paused_reason': 'Disabled until admin configures rate and liquidity.',
          },
        },
      ),
    ));
    expect(find.text('Temporarily unavailable'), findsOneWidget);
    expect(find.text('75 FAM'), findsOneWidget);
    expect(find.text('25 FAM'), findsOneWidget);
  });

  testWidgets('Business Campaign Manager dashboard renders KPI summary & status filters', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: BusinessCampaignDashboardPage(
        initialData: {
          'summary': {
            'total_budget_fam': 5000,
            'reserved_fam': 5000,
            'paid_fam': 500,
            'remaining_budget_fam': 4500,
            'total_participants': 12,
            'submissions_awaiting_review': 2,
          },
          'campaigns': [
            {'id': 'bc1', 'title': 'Harvest Launch', 'status': 'active', 'total_budget_fam': 5000},
          ],
        },
      ),
    ));
    expect(find.text('Campaign Manager'), findsOneWidget);
    expect(find.text('Harvest Launch'), findsOneWidget);
    expect(find.text('5000 FAM'), findsWidgets);
  });
}