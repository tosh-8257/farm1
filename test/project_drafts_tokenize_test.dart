import 'dart:io';

import 'package:farm/admin/pages/monitoring_pages.dart';
import 'package:farm/pages/business/ops/project_logic.dart';
import 'package:farm/pages/business/ops/project_pages.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('clear drafts', () {
    test('only draft status can be deleted', () {
      final list = [
        {'id': 'a', 'status': 'draft'},
        {'id': 'b', 'status': 'submitted'},
        {'id': 'c', 'status': 'funded'},
        {'id': 'd', 'status': 'draft'},
        {'id': 'e', 'status': 'listed'},
        {'id': 'f', 'status': 'more_info_required'},
      ];
      expect(draftProjects(list).map((p) => p['id']), ['a', 'd']);
      for (final s in ['submitted', 'approved', 'listed', 'funded', 'closed', 'more_info_required', 'rejected']) {
        expect(projectCanDiscard(s), isFalse, reason: s);
      }
    });

    test('result message explains skipped drafts', () {
      expect(clearDraftsResult({'cleared': 2, 'skipped': []}), '2 drafts cleared');
      expect(clearDraftsResult({'cleared': 1}), '1 draft cleared');
      expect(
        clearDraftsResult({
          'cleared': 0,
          'skipped': [
            {'id': 'x'}
          ]
        }),
        contains('kept because it is linked'),
      );
    });

    test('list page offers per-draft delete and clear all, both confirmed', () {
      final src = File('lib/pages/business/ops/project_pages.dart').readAsStringSync();
      expect(src, contains("Key('clear-drafts')"));
      expect(src, contains('Clear all drafts?'));
      expect(src, contains('Delete this draft?'));
      expect(src, contains('InvestmentsApi.clearDrafts'));
      final api = File('lib/backend/api_requests/investments_api.dart').readAsStringSync();
      expect(api, contains("'/business/projects/drafts'"));
    });
  });

  group('owner status tracking', () {
    test('uses the server track when present', () {
      final steps = projectTrackSteps({
        'status': 'listed',
        'track': {
          'steps': [
            {'label': 'Draft', 'state': 'done'},
            {'label': 'Listed', 'state': 'current'},
          ],
          'next_step': 'Open for investment.',
        },
      });
      expect(steps.map((s) => s.state), ['done', 'current']);
      expect(projectNextStep({'status': 'listed', 'track': {'next_step': 'Open for investment.'}}), 'Open for investment.');
    });

    test('falls back for every status, never calling a funded project a draft', () {
      expect(projectNextStep({'status': 'funded'}), contains('Target reached'));
      expect(projectNextStep({'status': 'closed'}), contains('milestone'));
      expect(projectNextStep({'status': 'cancelled'}), contains('refunded'));
      expect(projectNextStep({'status': 'rejected', 'review_notes': 'No title deed'}), contains('No title deed'));
      expect(projectNextStep({'status': 'more_info_required', 'review_notes': 'Add plan'}), contains('Add plan'));
      final funded = projectTrackSteps({'status': 'funded'});
      expect(funded.map((s) => s.state).toList(), ['done', 'done', 'done', 'done', 'current', 'todo']);
      final info = projectTrackSteps({'status': 'more_info_required'});
      expect(info[1].label, 'More info needed');
      expect(info[1].state, 'current');
      expect(projectTrackSteps({'status': 'rejected'}).every((s) => s.state == 'todo'), isTrue);
      expect(projectTrackSteps({'status': 'closed'}).every((s) => s.state == 'done'), isTrue);
    });

    test('rejected or cancelled can be copied into a new draft', () {
      expect(projectCanCopy('rejected'), isTrue);
      expect(projectCanCopy('cancelled'), isTrue);
      expect(projectCanCopy('listed'), isFalse);
      expect(projectGapLabel('document:business_plan'), 'Document: business plan');
    });

    testWidgets('tracker renders every step', (t) async {
      await t.pumpWidget(MaterialApp(
        home: Scaffold(body: ProjectTracker(steps: projectTrackSteps({'status': 'approved'}))),
      ));
      for (final l in ['Draft', 'Under review', 'Approved', 'Listed', 'Funded', 'Round closed']) {
        expect(find.text(l), findsOneWidget);
      }
      expect(find.byIcon(Icons.check), findsNWidgets(2));
    });
  });

  group('admin review completes the flow', () {
    test('every live status has an action; reject and request info need a reason', () {
      expect(adminProjectActions['submitted'], containsAll(['approve', 'reject', 'request_info']));
      expect(adminProjectActions['approved'], contains('list'));
      expect(adminProjectActions['listed'], containsAll(['close', 'cancel']));
      expect(adminProjectActions['funded'], containsAll(['close', 'cancel']));
      expect(adminActionNeedsReason('reject'), isTrue);
      expect(adminActionNeedsReason('request_info'), isTrue);
      expect(adminActionNeedsReason('approve'), isFalse);
    });

    test('reserve settles only after the round closed and while some is left', () {
      final p = {
        'status': 'closed',
        'consolidation_fee_at': '2026-12-01T00:00:00Z',
        'consolidation_fee': '150',
        'consolidation_refunded': '0',
        'consolidation_released': '0',
        'consolidation_bought_back': '50',
      };
      expect(consolidationReserveLeft(p), 100);
      expect(adminCanSettleReserve(p), isTrue);
      expect(adminCanSettleReserve({...p, 'consolidation_fee_at': null}), isFalse);
      expect(adminCanSettleReserve({...p, 'consolidation_released': '100'}), isFalse);
      expect(adminCanSettleReserve({...p, 'status': 'listed'}), isFalse);
    });

    test('tokenization queue shows minted, failed retry, income and sell-backs', () {
      expect(tokenizationAdminFilters.keys, containsAll(['requested', 'failed', 'created', 'income', 'buybacks']));
      expect(tokenizationAdminFilters.containsKey('confirmed'), isFalse);
      final src = File('lib/admin/pages/monitoring_pages.dart').readAsStringSync();
      expect(src, contains('Retry mint'));
      expect(src, contains('/milestones/'));
      expect(src, contains('consolidation-refund'));
      expect(src, contains('consolidation-release'));
      expect(src, contains("'funded': 'Funded'"));
    });
  });
}
