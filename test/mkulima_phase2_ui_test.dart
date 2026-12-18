import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:farm/pages/mkulima/mkulima_agents_page.dart';
import 'package:farm/pages/mkulima/mkulima_chat_page.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: ThemeData.dark(),
      home: child,
    );

final _sampleAgents = <Map<String, dynamic>>[
  {
    'id': 'a-research',
    'slug': 'research',
    'name': 'Research Agent',
    'description': 'Deep research and market intelligence.',
    'icon': 'search',
    'is_built_in': true,
    'is_available': true,
  },
  {
    'id': 'a-finance',
    'slug': 'finance',
    'name': 'Finance Agent',
    'description': 'Financial modelling and budgeting.',
    'icon': 'account_balance',
    'is_built_in': true,
    'is_available': true,
  },
  {
    'id': 'a-custom',
    'slug': 'agri-pricing',
    'name': 'Agri Pricing Bot',
    'description': 'Kenyan fresh produce pricing assistant.',
    'icon': 'smart_toy',
    'is_built_in': false,
    'is_available': true,
  },
];

void main() {
  testWidgets(
    'Typing @ opens MkulimaMentionSelector, adds multiple agent chips, and renders attributed responses',
    (tester) async {
      List<String>? capturedIds;
      await tester.pumpWidget(
        _wrap(
          MkulimaChatPage(
            loadUsage: () async => {
              'available_balance_farm': 500.0,
              'today_usage_fees_farm': 0.0,
            },
            loadConversations: () async => const [],
            loadAgents: ({String? search}) async => _sampleAgents,
            orchestrateChat: ({
              required String message,
              String? conversationId,
              String? idempotencyKey,
              List<String>? mentionedAgentIds,
              List<String>? mentionedHandles,
              bool background = false,
            }) async {
              capturedIds = mentionedAgentIds;
              return {
                'conversation_id': 'conv-multi',
                'title': 'Business analysis',
                'reply': 'Combined analysis',
                'tasks': const [],
                'active_tasks': const [],
                'agent_responses': [
                  {
                    'task_id': 't1',
                    'agent_id': 'a-research',
                    'agent_slug': 'research',
                    'agent_name': 'Research Agent',
                    'agent_icon': 'search',
                    'status': 'completed',
                    'reply': 'Market demand in Nairobi is strong.',
                    'billing': {
                      'display_label': 'Mkulima Usage Fees — KSh 1.20',
                    },
                  },
                  {
                    'task_id': 't2',
                    'agent_id': 'a-finance',
                    'agent_slug': 'finance',
                    'agent_name': 'Finance Agent',
                    'agent_icon': 'account_balance',
                    'status': 'completed',
                    'reply': 'Projected gross margin is 38%.',
                    'billing': {
                      'display_label': 'Mkulima Usage Fees — KSh 1.15',
                    },
                  },
                ],
              };
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Type @res to trigger autocomplete overlay
      await tester.enterText(find.byType(TextField), '@res');
      await tester.pumpAndSettle();
      expect(find.text('Tag one or more Mkulima agents'), findsOneWidget);
      expect(find.text('Research Agent'), findsOneWidget);

      // Select Research Agent -> adds @research chip
      await tester.tap(find.text('Research Agent'));
      await tester.pumpAndSettle();
      expect(find.text('@research'), findsOneWidget);

      // Type @fin and select Finance Agent -> multi-agent chips
      await tester.enterText(find.byType(TextField), '@fin');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Finance Agent'));
      await tester.pumpAndSettle();
      expect(find.text('@research'), findsOneWidget);
      expect(find.text('@finance'), findsOneWidget);

      // Send prompt with both agents tagged
      await tester.enterText(
        find.byType(TextField),
        'Analyse this business opportunity',
      );
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pumpAndSettle();

      expect(capturedIds, equals(['a-research', 'a-finance']));
      expect(find.text('Market demand in Nairobi is strong.'), findsOneWidget);
      expect(find.text('Projected gross margin is 38%.'), findsOneWidget);
      expect(find.text('Mkulima Usage Fees — KSh 1.20'), findsOneWidget);
    },
  );

  testWidgets(
    'Composer stays unlocked while tasks are running, and Cancel / Retry buttons work',
    (tester) async {
      String? canceledId;
      String? retriedId;
      int sendCount = 0;

      await tester.pumpWidget(
        _wrap(
          MkulimaChatPage(
            initialConversationId: 'conv-bg',
            loadUsage: () async => {'available_balance_farm': 200.0},
            loadConversations: () async => const [],
            loadConversation: (_) async => {
              'id': 'conv-bg',
              'title': 'Continuous Chat',
              'messages': [
                {'role': 'user', 'content': '@research Deep dive'},
              ],
            },
            loadAgents: ({String? search}) async => _sampleAgents,
            loadTasks: ({String? conversationId, String? status}) async => [
              {
                'id': 'task-run-1',
                'agent_name': 'Research Agent',
                'agent_slug': 'research',
                'status': 'running',
                'progress': 45,
                'status_message': 'Research Agent is working...',
              },
              {
                'id': 'task-fail-2',
                'agent_name': 'Finance Agent',
                'agent_slug': 'finance',
                'status': 'failed',
                'progress': 25,
                'error_message': 'Temporary timeout',
              },
            ],
            orchestrateChat: ({
              required String message,
              String? conversationId,
              String? idempotencyKey,
              List<String>? mentionedAgentIds,
              List<String>? mentionedHandles,
              bool background = false,
            }) async {
              sendCount++;
              return {
                'conversation_id': 'conv-bg',
                'reply': 'Task is still running at 45%.',
                'tasks': const [],
                'active_tasks': [
                  {
                    'id': 'task-run-1',
                    'agent_name': 'Research Agent',
                    'agent_slug': 'research',
                    'status': 'running',
                    'progress': 45,
                    'status_message': 'Research Agent is working...',
                  },
                ],
                'agent_responses': const [],
              };
            },
            cancelTask: (id) async {
              canceledId = id;
              return {
                'id': id,
                'agent_name': 'Research Agent',
                'agent_slug': 'research',
                'status': 'canceled',
                'progress': 45,
                'status_message': 'Canceled by user',
              };
            },
            continueTask: (id, {String? prompt}) async {
              retriedId = id;
              return {
                'task': {
                  'id': id,
                  'agent_name': 'Finance Agent',
                  'agent_slug': 'finance',
                  'status': 'completed',
                  'progress': 100,
                },
                'response': {
                  'agent_name': 'Finance Agent',
                  'agent_slug': 'finance',
                  'agent_icon': 'account_balance',
                  'reply': 'Retry succeeded cleanly.',
                },
              };
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Running & failed task cards render
      expect(find.text('Running'), findsOneWidget);
      expect(find.text('Failed'), findsOneWidget);

      // Composer is NEVER locked while tasks are running
      final tf = tester.widget<TextField>(find.byType(TextField));
      expect(tf.enabled, isTrue);

      await tester.enterText(find.byType(TextField), 'What is the status?');
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      await tester.pumpAndSettle();
      expect(sendCount, 1);
      expect(find.text('Task is still running at 45%.'), findsOneWidget);

      // Cancel running task
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(canceledId, 'task-run-1');

      // Retry failed task
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(retriedId, 'task-fail-2');
      expect(find.text('Retry succeeded cleanly.'), findsOneWidget);
    },
  );

  testWidgets(
    'MkulimaAgentsPage lists built-in & custom agents and MkulimaAgentEditorPage creates & tests custom agent',
    (tester) async {
      Map<String, dynamic>? createdBody;

      await tester.pumpWidget(
        _wrap(
          MkulimaAgentsPage(
            loadAgents: ({String? search}) async => _sampleAgents,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Your Custom Agents'), findsOneWidget);
      expect(find.text('Agri Pricing Bot'), findsOneWidget);
      expect(find.text('Research Agent'), findsOneWidget);
      expect(find.text('Chat with @research'), findsOneWidget);

      // Test MkulimaAgentEditorPage directly
      await tester.pumpWidget(
        _wrap(
          MkulimaAgentEditorPage(
            existingAgent: {
              'id': 'a-custom',
              'name': 'Agri Pricing Bot',
              'slug': 'agri-pricing',
              'description': 'Kenyan fresh produce pricing assistant.',
              'system_instructions': 'Analyze produce margins in KES.',
              'supported_tools': ['budgeting'],
              'is_available': true,
            },
            updateAgent: (id, body) async {
              createdBody = body;
              return {'id': id, ...body};
            },
            testAgent: (id, {required String prompt, String? idempotencyKey}) async => {
              'reply': 'Avocado crate margin is KSh 650.',
              'billing': {
                'display_label': 'Mkulima Usage Fees — KSh 0.90',
              },
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Edit Custom Agent'), findsOneWidget);
      expect(find.text('Permitted Tools (Backend-Enforced)'), findsOneWidget);

      // Scroll down to Test Agent card inside editor
      await tester.scrollUntilVisible(
        find.text('Run Test'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final testFields = find.byType(TextField);
      await tester.enterText(testFields.last, 'Check avocado margin');
      await tester.tap(find.text('Run Test'));
      await tester.pumpAndSettle();

      expect(find.text('Avocado crate margin is KSh 650.'), findsOneWidget);
      expect(find.text('Mkulima Usage Fees — KSh 0.90'), findsOneWidget);

      // Save edits
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(createdBody?['name'], 'Agri Pricing Bot');
    },
  );
}
