import 'package:flutter/material.dart';

import '/pages/business/ops/ops_ui.dart';
import '/pages/ecosystem/ecosystem_flows.dart';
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
  MerchantArea('Dashboard', 'Sales overview, QR collection, and recent sales.'),
  MerchantArea('Sales history', 'Payments already collected. Receipts open from each row.'),
  MerchantArea('QR collection', 'The same QR. Payments still credit your personal FARM balance.'),
  MerchantArea('Profile and verification', 'Account and identity status.'),
  MerchantArea('Notifications', 'Payment alerts.'),
  MerchantArea('Help', 'Support and questions.'),
  MerchantArea('Dropshipping, cargo, supplier', 'Shown only when this server has those routes.'),
];

class MerchantPortalPage extends StatelessWidget {
  const MerchantPortalPage({super.key, this.previewFlags});
  final EcosystemFlags? previewFlags;

  @override
  Widget build(BuildContext context) {
    final areas = <(MerchantArea, IconData, Widget)>[
      (merchantPortalAreas[0], Icons.dashboard_outlined, const MerchantDashboardWidget()),
      (merchantPortalAreas[1], Icons.receipt_long_outlined, const MerchantSalesWidget()),
      (
        const MerchantArea('Dropshipping sales', 'Orders, commission, and seller net from this server.'),
        Icons.insights_outlined,
        const DropshipSalesPage(),
      ),
      (merchantPortalAreas[2], Icons.qr_code_2_rounded, const MerchantDashboardWidget()),
      (merchantPortalAreas[3], Icons.verified_user_outlined, const ProfileSettingsWidget()),
      (merchantPortalAreas[4], Icons.notifications_none_rounded, const UserNotificationsPageWidget()),
      (merchantPortalAreas[5], Icons.help_outline_rounded, const SupportHelpCenterPageWidget()),
    ];
    return BizScaffold(
      title: 'Merchant Portal',
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 24), children: [
        Text(
          'QR sales still settle to your personal wallet. Fees are unchanged.',
          style: TextStyle(color: mutedColor(context)),
        ),
        const SizedBox(height: 16),
        Text('Tools', style: TextStyle(fontWeight: FontWeight.w700, color: fgColor(context))),
        const SizedBox(height: 10),
        BizToolGrid(tiles: [
          for (final area in areas)
            BizToolTile(
              icon: area.$2,
              label: area.$1.title,
              semanticHint: area.$1.detail,
              onTap: () => pushPage(context, area.$3),
            ),
        ]),
        const SizedBox(height: 20),
        EcosystemTools(preview: previewFlags),
      ]),
    );
  }
}
