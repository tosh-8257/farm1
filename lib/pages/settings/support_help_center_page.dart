import 'package:farm/core/glass.dart';
import 'package:flutter/material.dart';
import '/widgets/common/back_chevron.dart';
import 'package:go_router/go_router.dart';
import 'package:easy_localization/easy_localization.dart';
import '/app_state.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/admin/pages/support_inbox_page.dart';

class SupportHelpCenterPageWidget extends StatefulWidget {
  const SupportHelpCenterPageWidget({super.key});

  static String routeName = 'SupportHelpCenterPage';
  static String routePath = '/support';

  @override
  State<SupportHelpCenterPageWidget> createState() =>
      _SupportHelpCenterPageWidgetState();
}

class _SupportHelpCenterPageWidgetState
    extends State<SupportHelpCenterPageWidget> {
  void safeNavigate(String routeName) {
    try {
      context.pushNamed(routeName);
    } catch (e) {
      debugPrint('NAVIGATION ERROR: $e');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${'common.page_not_available'.tr()}: $routeName',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (FFAppState().isAdmin) {
      return const SupportInboxPage();
    }

    return FarmGlassBackdrop(child: Scaffold(
      backgroundColor: glassScaffoldColor(context, FlutterFlowTheme.of(context).primaryBackground),
      appBar: AppBar(
        leading: const BackChevron(),
        backgroundColor: glassScaffoldColor(context, FlutterFlowTheme.of(context).primaryBackground),
        title: Text('common.support_title'.tr()),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'common.support_question'.tr(),
              style: FlutterFlowTheme.of(context).titleMedium,
            ),

            const SizedBox(height: 16),

            // ================= FAQ =================
            ListTile(
              leading: Icon(
                Icons.question_answer_rounded,
                color: FlutterFlowTheme.of(context).primary,
              ),
              title: Text('common.support_faqs'.tr()),
              subtitle: Text(
                'common.support_faqs_description'.tr(),
              ),
              trailing: Icon(
                Icons.chevron_right_rounded,
              ),
              onTap: () {
                safeNavigate('FaqPage');
              },
            ),

            const Divider(),

            // ================= LIVE CHAT =================
            ListTile(
              leading: Icon(
                Icons.chat_rounded,
                color: FlutterFlowTheme.of(context).primary,
              ),
              title: Text('common.support_live_chat'.tr()),
              subtitle: Text(
                'common.support_live_chat_description'.tr(),
              ),
              trailing: Icon(
                Icons.chevron_right_rounded,
              ),
              onTap: () {
                safeNavigate('LiveChatPage');
              },
            ),

            const Divider(),

            // ================= EMAIL SUPPORT =================
            ListTile(
              leading: Icon(
                Icons.email_rounded,
                color: FlutterFlowTheme.of(context).primary,
              ),
              title: Text('common.support_email'.tr()),
              subtitle: Text(
                'common.support_email_description'.tr(),
              ),
              trailing: Icon(
                Icons.chevron_right_rounded,
              ),
              onTap: () {
                safeNavigate('EmailSupportPage');
              },
            ),

            const Divider(),

            const SizedBox(height: 30),

            Center(
              child: Text(
                'common.support_availability'.tr(),
                style: FlutterFlowTheme.of(context).bodySmall,
              ),
            ),
          ],
        ),
      ),
    ));
  }
}
