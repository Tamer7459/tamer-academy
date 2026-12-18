import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_localizations.dart';
import '../core/app_theme.dart';
import '../core/breakpoints.dart';
import '../core/design_tokens.dart';
import '../models/app_user.dart';
import '../state/app_state.dart';
import '../services/auth_service.dart';
import '../widgets/notification_bell.dart';
import 'admin/admin_screen.dart';
import 'home/home_screen.dart';
import 'homeworks/my_homeworks_screen.dart';
import 'landing/landing_screen.dart';
import 'profile/profile_screen.dart';

const _kPageIndexKey = 'home_shell_page_index';

class HomeShell extends StatefulWidget {
  final AppUser user;
  const HomeShell({super.key, required this.user});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  bool _loaded = false;
  bool _sidebarCollapsed = false;

  @override
  void initState() {
    super.initState();
    _loadIndex();
  }

  Future<void> _loadIndex() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getInt(_kPageIndexKey) ?? 1;
    const maxIndex = 5;
    if (mounted) {
      setState(() {
        _index = saved.clamp(0, maxIndex);
        _loaded = true;
      });
    }
  }

  void _goTo(int index) async {
    setState(() => _index = index);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kPageIndexKey, index);
  }

  bool get _isWide => MediaQuery.sizeOf(context).width >= Breakpoints.medium;

  List<Widget> _buildPages(AppUser user) {
    return <Widget>[
      LandingScreen(
        loggedIn: true,
        isAdmin: user.isAdmin,
        onEnter: () => _goTo(1),
      ),
      HomeScreen(user: user),
      HomeScreen(user: user, myCoursesOnly: true),
      if (!user.isAdmin) MyHomeworksScreen(user: user),
      ProfileScreen(user: user),
      if (user.isAdmin) AdminScreen(user: user),
    ];
  }

  List<_NavItem> _buildNavItems(AppUser user, String Function(String) t) {
    final items = <_NavItem>[
      _NavItem(
        icon: Icons.public_rounded,
        label: t('site'),
        command: 'cd site',
      ),
      _NavItem(icon: Icons.home_rounded, label: t('home'), command: 'cd home'),
      _NavItem(
        icon: Icons.bookmark_rounded,
        label: t('myCourses'),
        command: 'ls courses',
      ),
    ];
    if (!user.isAdmin) {
      items.add(
        _NavItem(
          icon: Icons.assignment_rounded,
          label: t('myHomeworks'),
          command: 'ls homeworks',
        ),
      );
    }
    items.add(
      _NavItem(
        icon: Icons.person_rounded,
        label: t('profile'),
        command: 'whoami',
      ),
    );
    if (user.isAdmin) {
      items.add(
        _NavItem(
          icon: Icons.admin_panel_settings_rounded,
          label: t('admin'),
          command: 'sudo admin',
        ),
      );
    }
    return items;
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    AppUser user,
    String Function(String) t,
    bool isDark,
  ) {
    final compact = MediaQuery.sizeOf(context).width < 390;
    return AppBar(
      backgroundColor: isDark ? DColorsDark.surface : DColorsLight.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      leading: Builder(
        builder: (scaffoldContext) => IconButton(
          tooltip: t('menu'),
          icon: const Icon(Icons.menu_rounded),
          onPressed: () => Scaffold.of(scaffoldContext).openDrawer(),
        ),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              gradient: DGradients.crimsonGlow,
              borderRadius: DTokens.borderRadiusSm,
            ),
            child: Image.asset(
              'assets/logo.png',
              width: 20,
              height: 20,
              fit: BoxFit.cover,
            ),
          ),
          if (!compact) ...[
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                t('appName'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: isDark ? Colors.white : AppColors.navyText,
                ),
              ),
            ),
          ],
        ],
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(
          height: 1,
          color: (isDark ? DColorsDark.border : DColorsLight.border)
              .withValues(alpha: 0.6),
        ),
      ),
      actions: [
        const NotificationBell(),
        Consumer<AppState>(
          builder: (context, state, _) => IconButton(
            tooltip: t('theme'),
            icon: Icon(
              state.themeMode == ThemeMode.dark
                  ? Icons.light_mode
                  : Icons.dark_mode,
            ),
            onPressed: () => context.read<AppState>().toggleTheme(),
          ),
        ),
        PopupMenuButton<String>(
          tooltip: t('language'),
          icon: const Icon(Icons.language),
          onSelected: (code) => context.read<AppState>().setLanguage(code),
          itemBuilder: (_) => [
            PopupMenuItem(value: 'ar', child: Text(t('arabic'))),
            PopupMenuItem(value: 'en', child: Text(t('english'))),
            PopupMenuItem(value: 'fr', child: Text(t('french'))),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final user = widget.user;
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations)!;
    final t = l10n.t;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pages = _buildPages(user);
    final navItems = _buildNavItems(user, t);

    if (_index >= pages.length) _index = 0;

    if (_isWide) {
      return _buildWide(context, user, t, isDark, pages, navItems);
    }
    return _buildMobile(context, user, t, isDark, pages);
  }

  Widget _buildWide(
    BuildContext context,
    AppUser user,
    String Function(String) t,
    bool isDark,
    List<Widget> pages,
    List<_NavItem> navItems,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedContainer(
          duration: DTokens.durNormal,
          curve: DTokens.curveStandard,
          width: _sidebarCollapsed ? 64 : DTokens.sidebarWidth,
          decoration: BoxDecoration(
            color: isDark ? DColorsDark.surface : DColorsLight.surface,
            border: Border(
              right: BorderSide(
                color: (isDark ? DColorsDark.border : DColorsLight.border)
                    .withValues(alpha: 0.5),
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            bottom: false,
            child: _sidebarColumn(context, user, t, isDark, navItems),
          ),
        ),
        VerticalDivider(
          width: 1,
          color: isDark ? DColorsDark.border : DColorsLight.border,
        ),
        Expanded(
          child: ColoredBox(
            color: Colors.transparent,
            child: SizedBox.expand(
              child: IndexedStack(index: _index, children: pages),
            ),
          ),
        ),
      ],
    );
  }

  Widget _sidebarColumn(
    BuildContext context,
    AppUser user,
    String Function(String) t,
    bool isDark,
    List<_NavItem> navItems,
  ) {
    return Column(
      children: [
        _sidebarHeader(context, user, t, isDark),
        const Divider(height: 1),
        _navList(context, user, t, isDark),
        const Spacer(),
        _sidebarFooter(context, user, t, isDark),
      ],
    );
  }

  Widget _sidebarHeader(
    BuildContext context,
    AppUser user,
    String Function(String) t,
    bool isDark,
  ) {
    final logo = Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        gradient: DGradients.crimsonGlow,
        borderRadius: DTokens.borderRadiusSm,
      ),
      child: Image.asset(
        'assets/logo.png',
        width: 20,
        height: 20,
        fit: BoxFit.cover,
      ),
    );

    if (_sidebarCollapsed) {
      // Collapsed: logo on top, expand button below (no overlap)
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: DTokens.spaceSm),
        child: Column(
          children: [
            logo,
            const SizedBox(height: 2),
            IconButton(
              tooltip: 'Expand',
              icon: const Icon(Icons.chevron_right, size: 18),
              onPressed: () => setState(() => _sidebarCollapsed = false),
              constraints: const BoxConstraints(),
              padding: const EdgeInsets.all(6),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        DTokens.spaceMd,
        DTokens.spaceSm,
        DTokens.spaceSm,
        DTokens.spaceSm,
      ),
      child: Row(
        children: [
          logo,
          const SizedBox(width: DTokens.spaceSm),
          Expanded(
            child: Text(
              'Tamer Academy',
              maxLines: 1,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14,
                fontFamily: DTypography.heading,
                decoration: TextDecoration.none,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            tooltip: 'Collapse',
            icon: const Icon(Icons.chevron_left, size: 18),
            onPressed: () => setState(() => _sidebarCollapsed = true),
            constraints: const BoxConstraints(),
            padding: const EdgeInsets.all(4),
          ),
        ],
      ),
    );
  }

  Widget _navList(
    BuildContext context,
    AppUser user,
    String Function(String) t,
    bool isDark,
  ) {
    final navItems = _buildNavItems(user, t);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: navItems.asMap().entries.map((entry) {
        final i = entry.key;
        final item = entry.value;
        final selected = _index == i;
        return _navItem(context, i, item, selected, user, t, isDark);
      }).toList(),
    );
  }

  Widget _navItem(
    BuildContext context,
    int i,
    _NavItem item,
    bool selected,
    AppUser user,
    String Function(String) t,
    bool isDark,
    {bool closeDrawer = false}
  ) {
    return Tooltip(
      message: _sidebarCollapsed ? item.label : '',
      child: InkWell(
        onTap: () {
          if (closeDrawer) Navigator.of(context).pop();
          _goTo(i);
        },
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: _sidebarCollapsed
                ? DTokens.spaceSm
                : DTokens.spaceSm + 4,
            vertical: _sidebarCollapsed ? DTokens.spaceSm : 6,
          ),
          margin: const EdgeInsets.symmetric(
            horizontal: DTokens.spaceSm,
            vertical: 1,
          ),
          decoration: BoxDecoration(
            color: selected
                ? const Color(0xFFC1232C).withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: DTokens.borderRadiusSm,
            border: selected
                ? Border.all(
                    color: const Color(0xFFC1232C).withValues(alpha: 0.3),
                  )
                : null,
          ),
          child: Row(
            children: [
              Icon(
                item.icon,
                size: 18,
                color: selected
                    ? const Color(0xFFC1232C)
                    : (isDark
                          ? DColorsDark.onSurfaceMuted
                          : DColorsLight.onSurfaceMuted),
              ),
              if (!_sidebarCollapsed) ...[
                const SizedBox(width: DTokens.spaceSm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: selected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: selected
                              ? const Color(0xFFC1232C)
                              : (isDark
                                    ? DColorsDark.onSurface
                                    : DColorsLight.onSurface),
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _sidebarFooter(
    BuildContext context,
    AppUser user,
    String Function(String) t,
    bool isDark,
  ) {
    return Padding(
      padding: const EdgeInsets.all(DTokens.spaceMd),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!_sidebarCollapsed) const Divider(),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [NotificationBell()],
          ),
          Row(
            mainAxisAlignment: _sidebarCollapsed
                ? MainAxisAlignment.center
                : MainAxisAlignment.start,
            children: [
              Consumer<AppState>(
                builder: (context, state, _) => IconButton(
                  tooltip: t('theme'),
                  icon: Icon(
                    state.themeMode == ThemeMode.dark
                        ? Icons.light_mode
                        : Icons.dark_mode,
                    size: 20,
                  ),
                  onPressed: () => context.read<AppState>().toggleTheme(),
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.all(8),
                ),
              ),
              if (!_sidebarCollapsed) ...[
                PopupMenuButton<String>(
                  tooltip: t('language'),
                  icon: const Icon(Icons.language, size: 20),
                  onSelected: (code) =>
                      context.read<AppState>().setLanguage(code),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'ar',
                      child: Text(t('arabic'), textAlign: TextAlign.center),
                    ),
                    PopupMenuItem(
                      value: 'en',
                      child: Text(t('english'), textAlign: TextAlign.center),
                    ),
                    PopupMenuItem(
                      value: 'fr',
                      child: Text(t('french'), textAlign: TextAlign.center),
                    ),
                  ],
                ),
                const Spacer(),
                IconButton(
                  tooltip: t('logout'),
                  icon: const Icon(Icons.logout, size: 20),
                  onPressed: () async {
                    await context.read<AuthService>().logout();
                    if (mounted) _goTo(0);
                  },
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.all(8),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMobile(
    BuildContext context,
    AppUser user,
    String Function(String) t,
    bool isDark,
    List<Widget> pages,
  ) {
    final navItems = _buildNavItems(user, t);
    final isSmallScreen = Breakpoints.isSmall(context);
    return Scaffold(
      appBar: _index == 0 ? null : _buildAppBar(context, user, t, isDark),
      drawer: Drawer(
        width: isSmallScreen
            ? (MediaQuery.sizeOf(context).width * 0.85).clamp(220.0, 300.0)
            : (MediaQuery.sizeOf(context).width * 0.82)
                .clamp(250.0, DTokens.sidebarWidth),
        backgroundColor: isDark ? DColorsDark.surface : DColorsLight.surface,
        child: SafeArea(
          child: Column(
            children: [
              _sidebarHeader(context, user, t, isDark),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    vertical: DTokens.spaceSm,
                  ),
                  children: [
                    for (final entry in navItems.asMap().entries)
                      _navItem(
                        context,
                        entry.key,
                        entry.value,
                        _index == entry.key,
                        user,
                        t,
                        isDark,
                        closeDrawer: true,
                      ),
                  ],
                ),
              ),
              _sidebarFooter(context, user, t, isDark),
            ],
          ),
        ),
      ),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: isDark ? DColorsDark.surface : DColorsLight.surface,
          border: Border(
            top: BorderSide(
              color: (isDark ? DColorsDark.border : DColorsLight.border)
                  .withValues(alpha: 0.65),
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: _goTo,
          height: isSmallScreen ? 56 : 66,
          labelBehavior: isSmallScreen
              ? NavigationDestinationLabelBehavior.onlyShowSelected
              : NavigationDestinationLabelBehavior.onlyShowSelected,
          destinations: [
          NavigationDestination(
            icon: const Icon(Icons.public_outlined),
            selectedIcon: const Icon(Icons.public_rounded),
            label: t('site'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: t('home'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.bookmark_border_rounded),
            selectedIcon: const Icon(Icons.bookmark_rounded),
            label: t('myCourses'),
          ),
          if (!user.isAdmin)
            NavigationDestination(
              icon: Badge(
                isLabelVisible: false,
                child: const Icon(Icons.assignment_outlined),
              ),
              selectedIcon: const Icon(Icons.assignment_rounded),
              label: t('myHomeworks'),
            ),
          NavigationDestination(
            icon: const Icon(Icons.person_outline_rounded),
            selectedIcon: const Icon(Icons.person_rounded),
            label: t('profile'),
          ),
          if (user.isAdmin)
            NavigationDestination(
              icon: const Icon(Icons.admin_panel_settings_outlined),
              selectedIcon: const Icon(Icons.admin_panel_settings_rounded),
              label: t('admin'),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final String label;
  final String command;
  const _NavItem({
    required this.icon,
    required this.label,
    required this.command,
  });
}
