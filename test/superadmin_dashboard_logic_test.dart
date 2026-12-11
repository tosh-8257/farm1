import 'dart:io';

import 'package:farm/admin/widgets/admin_ui.dart';
import 'package:farm/core/glass.dart';
import 'package:farm/core/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('superadmin dashboard has no hardcoded health percentages', () {
    final src = File('lib/pages/superadmin/superadmin_dashboard_page.dart').readAsStringSync();
    expect(RegExp(r"'9\d\.\d%'").hasMatch(src), isFalse);
    expect(src.contains("system_health'] ?? 98"), isFalse);
    expect(src.contains('system_checks'), isTrue);
    expect(src.contains('FeeRevenueCard'), isTrue);
    expect(src.contains('feeReportFor'), isTrue);
    expect(src.contains('/admin/currency-rates/current'), isTrue);
  });

  test('admin search decoration is readable on dark glass', () {
    final d = adminSearchDecoration('Search');
    expect(d.fillColor, AdminColors.surface);
    expect(AppTheme.contrastRatio(AdminColors.textSecondary, d.fillColor!), greaterThanOrEqualTo(4.5));
    expect(d.hintStyle?.color, AdminColors.textSecondary);
  });

  test('info colour meets AA on obsidian', () {
    expect(AppTheme.contrastRatio(AdminColors.info, FarmGlass.obsidian), greaterThanOrEqualTo(4.5));
  });
}
