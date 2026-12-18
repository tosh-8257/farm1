import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:farm/pages/mkulima/mkulima_computer_page.dart';

void main() {
  testWidgets(
      'MkulimaComputerPage provisions Vultr Linux Desktop when none exists',
      (tester) async {
    var provisioned = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MkulimaComputerPage(
          listComputersFn: () async => {'computers': []},
          provisionComputerFn: ({String? name, String? region}) async {
            provisioned = true;
            return {
              'computer': {
                'id': 'comp-1',
                'name': name ?? 'Mkulima Linux Desktop',
                'status': 'running',
                'region': region ?? 'jnb',
                'cpu_cores': 2,
                'ram_mb': 4096,
                'storage_limit_gb': 20,
                'storage_used_mb': 12,
                'control_mode': 'manual',
              },
              'session': {
                'id': 'sess-1',
                'viewer_url': 'https://102.130.10.20:6080/vnc.html?token=abc',
              },
            };
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Provision Vultr Linux Desktop'), findsOneWidget);
    await tester.tap(find.text('Provision Vultr Linux Desktop'));
    await tester.pumpAndSettle();

    expect(provisioned, isTrue);
    expect(find.text('Running'), findsOneWidget);
  });

  testWidgets(
      'MkulimaComputerPage toggles AI Control <-> Manual Takeover and triggers Emergency Stop',
      (tester) async {
    String? lastMode;
    var emergencyStopped = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MkulimaComputerPage(
          listComputersFn: () async => {
            'computers': [
              {
                'id': 'comp-1',
                'name': 'Kenya Dev Box',
                'status': 'running',
                'region': 'jnb',
                'cpu_cores': 2,
                'ram_mb': 4096,
                'storage_limit_gb': 20,
                'storage_used_mb': 100,
                'control_mode': 'manual',
              },
            ],
          },
          listFilesFn: (_) async => {'files': []},
          setControlModeFn: (_, {required String controlMode}) async {
            lastMode = controlMode;
            return {
              'computer': {
                'id': 'comp-1',
                'name': 'Kenya Dev Box',
                'status': 'running',
                'region': 'jnb',
                'cpu_cores': 2,
                'ram_mb': 4096,
                'storage_limit_gb': 20,
                'storage_used_mb': 100,
                'control_mode': controlMode,
              },
            };
          },
          emergencyStopFn: (_) async {
            emergencyStopped = true;
            return {
              'computer': {
                'id': 'comp-1',
                'name': 'Kenya Dev Box',
                'status': 'stopped',
                'region': 'jnb',
                'cpu_cores': 2,
                'ram_mb': 4096,
                'storage_limit_gb': 20,
                'storage_used_mb': 100,
                'control_mode': 'paused',
              },
            };
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('AI Control'));
    await tester.pumpAndSettle();
    expect(lastMode, 'ai_control');

    await tester.tap(find.text('Emergency Stop'));
    await tester.pumpAndSettle();
    expect(emergencyStopped, isTrue);
    expect(find.text('Stopped'), findsOneWidget);
  });

  testWidgets(
      'MkulimaComputerPage shows suspended banner, Top up FARM Wallet button & preserved persistent files',
      (tester) async {
    var topUpTapped = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        home: MkulimaComputerPage(
          listComputersFn: () async => {
            'computers': [
              {
                'id': 'comp-1',
                'name': 'Kenya Dev Box',
                'status': 'suspended',
                'suspended_reason': 'insufficient_funds',
                'region': 'jnb',
                'cpu_cores': 2,
                'ram_mb': 4096,
                'storage_limit_gb': 20,
                'storage_used_mb': 250,
                'control_mode': 'paused',
              },
            ],
          },
          listFilesFn: (_) async => {
            'files': [
              {
                'id': 'file-1',
                'file_path': '/home/mkulima/workspace/notes.md',
                'size_bytes': 128,
                'preserved_on_suspend': true,
              },
            ],
          },
          onTopUpTap: () => topUpTapped = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Suspended — Files Preserved'), findsOneWidget);
    expect(find.text('Computer Suspended — Low FARM Balance'), findsOneWidget);
    expect(find.text('Top up FARM Wallet'), findsOneWidget);

    await tester.tap(find.text('Top up FARM Wallet'));
    await tester.pumpAndSettle();
    expect(topUpTapped, isTrue);

    // Scroll down to verify persistent file remains intact
    await tester.scrollUntilVisible(
      find.text('/home/mkulima/workspace/notes.md'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('/home/mkulima/workspace/notes.md'), findsOneWidget);
  });
}
