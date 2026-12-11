import 'package:flutter/material.dart';

import '/pages/business/ops/ops_ui.dart';
import '/pages/business_intelligence/business_intelligence_page.dart';
import '/pages/ecosystem/ecosystem_logic.dart';
import '/pages/ecosystem/ecosystem_pages.dart';
import '/pages/merchant_dashboard/merchant_dashboard_widget.dart';
import '/pages/merchant_sales/merchant_sales_widget.dart';
import '/pages/notifications/user_notifications_page_widget.dart';
import '/pages/profile_settings/profile_settings_widget.dart';
import '/pages/settings/support_help_center_page.dart';

/// Merchant Portal areas. Existing QR, sales, and settlement screens stay
/// as they are. QR collection still credits the owner's personal balance.
class MerchantArea {
  const MerchantArea(this.title, this.detail);
  final String title;
  final String detail;
}

const merchantPortalAreas = <MerchantArea>[
  MerchantArea('Dashboard', 'Sales overview, weekly performance, and recent sales.'),
  MerchantArea('Sales history', 'Payments already collected. Receipts open from each row.'),
  MerchantArea('QR collection', 'In Commerce and Cargo. The same QR; payments still credit your personal FARM balance.'),
  MerchantArea('Profile and verification', 'Account and identity status.'),
  MerchantArea('Notifications', 'Payment alerts.'),
  MerchantArea('Help', 'Support and questions.'),
  MerchantArea('Commerce and Cargo', 'QR Collection, Dropshipping, Supplier Management, Store Integrations, Logistics, and Financial Operations. Dropshipping, cargo, and supplier modules show only when this server has those routes.'),
  MerchantArea('Business Intelligence', 'Your sales records and reports. No registered business needed.'),
];

/// Merchant Portal navigation. The old "Tools" grouping is gone: sales,
/// Business Intelligence and account items are grouped by purpose, and QR
/// collection now lives in Commerce and Cargo. Merchant Portal stays separate
/// from Business Accounts; no business registration is needed.
class MerchantPortalPage extends StatelessWidget {
  const MerchantPortalPage({super.key, this.previewFlags});
  final EcosystemFlags? previewFlags;

  @override
  Widget build(BuildContext context) {
    final sales = <(MerchantArea, IconData, Widget Function())>[
      (merchantPortalAreas[0], Icons.dashboard_outlined, () => const MerchantDashboardWidget()),
      (merchantPortalAreas[1], Icons.receipt_long_outlined, () => const MerchantSalesWidget()),
      (merchantPortalAreas[7], Icons.insights_outlined, () => const BusinessIntelligencePage(scope: BiScope.merchant)),
    ];
    final account = <(MerchantArea, IconData, Widget Function())>[
      (merchantPortalAreas[3], Icons.verified_user_outlined, () => const ProfileSettingsWidget()),
      (merchantPortalAreas[4], Icons.notifications_none_rounded, () => const UserNotificationsPageWidget()),
      (merchantPortalAreas[5], Icons.help_outline_rounded, () => const SupportHelpCenterPageWidget()),
    ];
    Widget group(String title, List<(MerchantArea, IconData, Widget Function())> items) =>
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fgColor(context))),
          const SizedBox(height: 10),
          BizToolGrid(tiles: [
            for (final area in items)
              BizToolTile(
                icon: area.$2,
                label: area.$1.title,
                semanticHint: area.$1.detail,
                onTap: () => pushPage(context, area.$3()),
              ),
          ]),
          const SizedBox(height: 20),
        ]);
    return BizScaffold(
      title: 'Merchant Portal',
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        Text(
          'QR sales still settle to your personal wallet. Fees are unchanged.',
          style: TextStyle(color: mutedColor(context)),
        ),
        const SizedBox(height: 16),
        group('Sales', sales),
        EcosystemTools(preview: previewFlags, includeQrCollection: true),
        group('Account', account),
      ]),
    );
  }
}
