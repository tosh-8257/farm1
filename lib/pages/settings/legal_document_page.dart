import 'package:farm/core/glass.dart';
import 'package:flutter/material.dart';
import '/widgets/common/back_chevron.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:easy_localization/easy_localization.dart';

import '/flutter_flow/flutter_flow_theme.dart';

class LegalDocumentPageWidget extends StatelessWidget {
  const LegalDocumentPageWidget({
    required this.title,
    required this.assetPath,
    super.key,
  });

  static const privacyPolicyRouteName = 'PrivacyPolicyPage';
  static const privacyPolicyRoutePath = '/privacyPolicy';
  static const termsRouteName = 'TermsOfServicePage';
  static const termsRoutePath = '/termsOfService';

  final String title;
  final String assetPath;

  @override
  Widget build(BuildContext context) {
    final theme = FlutterFlowTheme.of(context);

    return FarmGlassBackdrop(child: Scaffold(
      backgroundColor: glassScaffoldColor(context, theme.primaryBackground),
      appBar: AppBar(
        leading: const BackChevron(),
        title: Text(title),
        backgroundColor: glassScaffoldColor(context, theme.primaryBackground),
        elevation: 0,
      ),
      body: FutureBuilder<String>(
        future: rootBundle.loadString(assetPath),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('${'common.document_load_failed'.tr()}: $title.'),
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            child: SelectableText(
              snapshot.data ?? '',
              style: theme.bodyMedium.copyWith(height: 1.5),
            ),
          );
        },
      ),
    ));
  }
}
