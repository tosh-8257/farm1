import 'admin_data_tabs.dart';
import 'dart:async';
import 'package:farm/core/glass.dart';
import 'package:flutter/material.dart';
import '/admin/widgets/admin_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import '/core/app_theme.dart';
import 'admin_dashboard_page.dart';
import 'support_inbox_page.dart';
import 'user_management_page.dart';
import 'kyc_management_page.dart';
import 'transactions_management_page.dart';
import 'escrow_management_page.dart';
import 'deposits_management_page.dart';
import 'withdrawals_management_page.dart';
import 'notifications_management_page.dart';
import 'merchant_kyb_management_page.dart';
import 'business_review_page.dart';
import 'payouts_page.dart';
import 'travel_review_page.dart';
import 'monitoring_pages.dart';
import 'commerce_admin_page.dart';
import '../services/admin_api_service.dart';
import '/services/auth/auth_service.dart';
import '/core/localization/app_locale_service.dart';
import '../../pages/loginpage/loginpage_widget.dart';
import '../widgets/admin_sidebar.dart';
import '../core/admin_navigation.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  int _pageRevision = 0;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startPeriodicRefresh();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      unawaited(_refreshAdminSession(force: true));
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      _startPeriodicRefresh();
      unawaited(_refreshAdminSession(force: true));
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _refreshTimer?.cancel();
    }
  }

  void _startPeriodicRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (!mounted) return;
      unawaited(_refreshAdminSession());
    });
  }

  Future<void> _refreshAdminSession({bool force = false}) async {
    if (!mounted) return;
    try {
      final token = await AdminApiService.getValidAccessToken(force: force);
      if (token.isNotEmpty && mounted) {
        setState(() {
          _pageRevision += 1;
        });
      }
    } catch (e) {
      debugPrint('[AUTH] Admin refresh unavailable; preserving session: $e');
    }
  }

  final List<_NavItem> _navItems = [
    _NavItem(icon: Icons.dashboard_rounded, label: 'Dashboard'),
    _NavItem(icon: Icons.people_rounded, label: 'Users'),
    _NavItem(icon: Icons.verified_user_rounded, label: 'KYC'),
    _NavItem(icon: Icons.swap_horiz_rounded, label: 'Transactions'),
    _NavItem(icon: Icons.security_rounded, label: 'Escrow'),
    _NavItem(icon: Icons.south_west_rounded, label: 'Deposits'),
    _NavItem(icon: Icons.north_east_rounded, label: 'Withdrawals'),
    _NavItem(icon: Icons.payments_rounded, label: 'Payouts'),
    _NavItem(icon: Icons.campaign_rounded, label: 'Notifications'),
    _NavItem(icon: Icons.support_agent_rounded, label: 'Live Support'),
    _NavItem(icon: Icons.badge_rounded, label: 'Merchant KYB'),
    _NavItem(icon: Icons.business_rounded, label: 'Business KYB'),
    _NavItem(icon: Icons.flight_rounded, label: 'Travel review'),
    _NavItem(icon: Icons.agriculture_rounded, label: 'Projects'),
    _NavItem(icon: Icons.token_rounded, label: 'Tokenization'),
    _NavItem(icon: Icons.monitor_heart_rounded, label: 'Payments monitor'),
    _NavItem(icon: Icons.local_shipping_rounded, label: 'Commerce and Cargo'),
    _NavItem(icon: Icons.fact_check_rounded, label: 'Commerce ops'),
    _NavItem(icon: Icons.query_stats_rounded, label: 'Revenue'),
    _NavItem(icon: Icons.groups_rounded, label: 'Community'),
  ];

  void _goToDashboard() {
    if (_selectedIndex != 0) {
      setState(() => _selectedIndex = 0);
    }
  }

  List<Widget> get _pages => [
    AdminDashboardPage(onGoBack: _goToDashboard),
    UserManagementPage(onGoBack: _goToDashboard),
    KycManagementPage(onGoBack: _goToDashboard),
    TransactionsManagementPage(onGoBack: _goToDashboard),
    EscrowManagementPage(onGoBack: _goToDashboard),
    DepositsManagementPage(onGoBack: _goToDashboard),
    WithdrawalsManagementPage(onGoBack: _goToDashboard),
    PayoutsPage(onGoBack: _goToDashboard),
    NotificationsManagementPage(onGoBack: _goToDashboard),
    SupportInboxPage(onGoBack: _goToDashboard),
    MerchantKybManagementPage(onGoBack: _goToDashboard),
    BusinessReviewPage(onGoBack: _goToDashboard),
    TravelReviewPage(onGoBack: _goToDashboard),
    ProjectsReviewPage(onGoBack: _goToDashboard),
    TokenizationReviewPage(onGoBack: _goToDashboard),
    PaymentsMonitorPage(onGoBack: _goToDashboard),
    CommerceAdminPage(onGoBack: _goToDashboard),
    commerceOpsAdminPage(onGoBack: _goToDashboard),
    revenueAdminPage(onGoBack: _goToDashboard),
    communityAdminPage(onGoBack: _goToDashboard),
  ];

  Widget _buildCurrentPage() {
    final page = _pages[_selectedIndex];
    return KeyedSubtree(
      key: ValueKey('admin-page-$_selectedIndex-$_pageRevision'),
      child: page,
    );
  }

  Future<void> _logout() async {
    await AuthService().logout();
    if (mounted) {
      await AppLocaleService.resetToEnglish(context);
      if (!mounted) return;
      AuthNavigation.replaceAllWithBuilder(context, (_) => LoginpageWidget());
    }
  }

  @override
  Widget build(BuildContext context) {
    // The admin console is always Black Obsidian Glass + Champagne Gold.
    return Theme(
      data: AppTheme.darkTheme(),
      child: Builder(
        builder: (adminContext) {
          final isWide = MediaQuery.of(adminContext).size.width > 700;

          return FarmGlassBackdrop(
            fallback: FarmGlass.obsidian,
            child: Scaffold(
              backgroundColor: Colors.transparent,
              extendBody: !isWide,
              drawer: const AdminSidebar(),
              body: Row(
                children: [
                  if (isWide) _buildSidebar(adminContext),
                  Expanded(
                    child: Column(
                      children: [
                        _buildTopBar(adminContext, isWide),
                        Expanded(
                          child: Padding(
                            // Room for the floating glass nav on mobile.
                            padding: EdgeInsets.only(bottom: isWide ? 0 : 96),
                            child: _buildCurrentPage(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              bottomNavigationBar:
                  isWide ? null : _buildBottomNav(adminContext),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSidebar(BuildContext context) {
    // Glass sidebar rail with a champagne hairline edge.
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
      child: Container(
        key: const ValueKey('admin-glass-sidebar'),
        width: 228,
        decoration: FarmGlass.darkPanel(r: FarmGlass.radius),
        child: Column(
          children: [
            const SizedBox(height: 24),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: FarmGlass.darkPanel(r: 16, emphasis: true),
              child: Row(
                children: [
                  Text(
                    'FΛЯM',
                    style: GoogleFonts.inter(
                      fontWeight: FontWeight.w900,
                      fontSize: 18,
                      color: AppTheme.accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Admin',
                    style: GoogleFonts.plusJakartaSans(
                      color: AdminColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: _navItems.length,
                itemBuilder: (_, i) {
                  final item = _navItems[i];
                  final selected = i == _selectedIndex;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Material(
                      type: MaterialType.transparency,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => setState(() => _selectedIndex = i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: selected
                                ? AppTheme.accent.withValues(alpha: 0.14)
                                : Colors.transparent,
                            border: Border.all(
                              color: selected
                                  ? FarmGlass.champagne.withValues(alpha: 0.55)
                                  : Colors.transparent,
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                item.icon,
                                color: selected
                                    ? AppTheme.accent
                                    : AdminColors.textSecondary,
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  item.label,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                    color: selected
                                        ? AppTheme.accent
                                        : AdminColors.text,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: _logout,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: FarmGlass.darkPanel(r: 14),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.logout_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Logout',
                          style: GoogleFonts.plusJakartaSans(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, bool isWide) {
    return Container(
      height: 60,
      margin: EdgeInsets.fromLTRB(
        12,
        12 + MediaQuery.paddingOf(context).top,
        12,
        4,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: FarmGlass.darkPanel(r: 20),
      child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                isWide ? _navItems[_selectedIndex].label : 'FΛЯM Admin',
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.bold,
                  fontSize: isWide ? 18 : 17,
                  color: AdminColors.text,
                ),
              ),
            ),
            Row(
              children: [
                const Icon(
                  Icons.notifications_none_rounded,
                  color: AdminColors.text,
                ),
                const SizedBox(width: 12),
                Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: _logout,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: FarmGlass.champagne.withValues(alpha: 0.5),
                          width: 0.9,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.logout_rounded,
                            size: 16,
                            color: AdminColors.text,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Logout',
                            style: GoogleFonts.plusJakartaSans(
                              color: AdminColors.text,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppTheme.accent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: FarmGlass.champagne.withValues(alpha: 0.6),
                    ),
                  ),
                  child: const Center(
                    child: Text(
                      'AD',
                      style: TextStyle(
                        color: AppTheme.onAccent,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
      ),
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    // Floating curved glass navigation (scrolls sideways: long admin menu).
    return FloatingGlassNavBar(
      scrollable: true,
      currentIndex: _selectedIndex,
      onTap: (i) => setState(() => _selectedIndex = i),
      items: [
        for (final item in _navItems)
          FarmNavItem(icon: item.icon, label: item.label),
      ],
    );
  }
}

class _NavItem {
  final IconData icon;
  final String label;
  const _NavItem({required this.icon, required this.label});
}
