import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:farm/pages/mkulima/mkulima_phase3_widgets.dart';
import 'package:farm/pages/mkulima/mkulima_voice_call_page.dart';
import 'package:farm/pages/mkulima/mkulima_workspace_page.dart';

void main() {
  testWidgets(
      'MkulimaCallButton opens MkulimaVoiceCallPage with mute, speaker, transcript, low-balance banner & end call',
      (tester) async {
    var endedCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: MkulimaCallButton(
                onPressed: () => Navigator.of(ctx).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MkulimaVoiceCallPage(
                      conversationId: 'conv-1',
                      initialLowBalanceWarning: true,
                      initialWarningMessage:
                          'Low FARM Wallet balance — top up soon.',
                      startSessionFn: ({String? conversationId}) async => {
                        'session': {'id': 'vs-1', 'status': 'active'},
                        'conversation_context': [
                          {'role': 'user', 'content': 'Previous chat context'},
                        ],
                      },
                      endSessionFn: (
                        String sid, {
                        required int durationSeconds,
                        required List<Map<String, dynamic>> transcript,
                      }) async {
                        endedCalled = true;
                        return {
                          'session': {'id': sid, 'status': 'ended'},
                          'billing': {
                            'display_label': 'Mkulima Usage Fees — KSh 8.50',
                          },
                        };
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('mkulima_call_button')), findsOneWidget);
    await tester.tap(find.byKey(const Key('mkulima_call_button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Identity, connected status, low-balance warning banner
    expect(find.text('Call Mkulima'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.byKey(const Key('voice_low_balance_banner')), findsOneWidget);

    // Mute / Unmute toggle
    expect(find.text('Mute'), findsOneWidget);
    await tester.tap(find.byKey(const Key('voice_mute_button')));
    await tester.pump();
    expect(find.text('Unmute'), findsOneWidget);

    // Speaker toggle
    expect(find.text('Speaker'), findsOneWidget);
    await tester.tap(find.byKey(const Key('voice_speaker_button')));
    await tester.pump();
    expect(find.text('Earpiece'), findsOneWidget);

    // Live transcript toggle shows preserved conversation context
    await tester.tap(find.byKey(const Key('voice_transcript_button')));
    await tester.pump();
    expect(find.byKey(const Key('voice_transcript_panel')), findsOneWidget);
    expect(find.textContaining('Previous chat context'), findsOneWidget);

    // End call settles session & displays strictly Mkulima Usage Fees
    await tester.tap(find.byKey(const Key('voice_end_button')));
    await tester.pump();
    expect(endedCalled, isTrue);
    expect(find.text('Call Ended'), findsOneWidget);
    expect(find.text('Mkulima Usage Fees — KSh 8.50'), findsOneWidget);
  });

  testWidgets('MkulimaWorkspacePage renders Documents, Images and Videos tabs',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MkulimaWorkspacePage(
          loadFilesFn: () async => [
            {
              'id': 'f-1',
              'filename': 'farm_budget.csv',
              'mime_type': 'text/csv',
              'size_bytes': 2048,
              'extracted_text': 'item,amount\nSeeds,5000',
            },
          ],
          loadGenerationsFn: () async => [
            {
              'id': 'g-img-1',
              'media_type': 'image',
              'prompt': 'Sunrise over Kenyan tea farm',
              'status': 'completed',
              'output_url': null,
            },
            {
              'id': 'g-vid-1',
              'media_type': 'video',
              'prompt': 'Drone flyover of green valley',
              'status': 'processing',
              'output_url': null,
            },
          ],
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('farm_budget.csv'), findsOneWidget);
    expect(find.text('Analyze with Mkulima'), findsOneWidget);

    // Switch to Images tab
    await tester.tap(find.text('Images'));
    await tester.pumpAndSettle();
    expect(find.text('Sunrise over Kenyan tea farm'), findsOneWidget);

    // Switch to Videos tab
    await tester.tap(find.text('Videos'));
    await tester.pumpAndSettle();
    expect(find.text('Drone flyover of green valley'), findsOneWidget);
    expect(find.text('Status: processing'), findsOneWidget);
  });

  testWidgets(
      'MkulimaSearchResultsCard distinguishes live Web & X sources from generated summary',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: Scaffold(
          body: MkulimaSearchResultsCard(
            mode: 'both',
            answer: 'Central Bank of Kenya held rates steady.',
            receiptLabel: 'Mkulima Usage Fees — KSh 1.20',
            sources: const [
              {
                'title': 'Central Bank of Kenya',
                'url': 'https://www.centralbank.go.ke/rates',
                'snippet': 'Official MPC statement',
                'sourceType': 'web',
              },
              {
                'title': '@CBKKenya',
                'url': 'https://x.com/CBKKenya/status/123',
                'snippet': 'Public X announcement',
                'sourceType': 'x',
              },
            ],
          ),
        ),
      ),
    );

    expect(find.text('Live Web & X Search'), findsOneWidget);
    expect(find.text('Generated Summary'), findsOneWidget);
    expect(find.text('Verified Live Sources'), findsOneWidget);
    expect(find.text('WEB'), findsOneWidget);
    expect(find.text('X'), findsOneWidget);
    expect(find.text('Central Bank of Kenya'), findsOneWidget);
    expect(find.text('@CBKKenya'), findsOneWidget);
    expect(find.text('Mkulima Usage Fees — KSh 1.20'), findsOneWidget);
  });
}
