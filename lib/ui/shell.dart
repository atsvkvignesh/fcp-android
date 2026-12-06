import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../core/access.dart';
import '../core/prefs.dart';
import '../core/firebase_config.dart';
import '../core/session.dart';
import '../features/account/account_page.dart';
import '../features/admin/users_page.dart';
import '../features/ec/ec_module.dart';
import '../features/home/daily_message.dart';
import '../features/home/dashboard_page.dart';
import '../features/soon/coming_soon_page.dart';
import 'kit.dart';
import 'theme.dart';

/// The frame around every page: navy side bar on computers and tablets, a drawer on phones.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  /// kept when the screen is redrawn for light/dark
  static String _last = FcpFirebase.demoParam('page') ?? 'home';
  String current = _last;

  void go(String key) => setState(() => current = _last = key);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) DailyMessage.showIfNew(context);
    });
  }

  List<Module> _modules(UserProfile me) =>
      [for (final m in Module.values) if (me.isAdmin || me.hasAny(m)) m];

  String _title(UserProfile me) {
    if (current == 'home') return 'Dashboard';
    if (current == 'users') return 'Users & access';
    if (current == 'account') return 'My account';
    final m = Module.values.where((m) => m.key == current);
    return m.isEmpty ? 'Dashboard' : m.first.title;
  }

  Widget _page(UserProfile me) {
    if (current == 'users' && me.isAdmin) return const UsersPage();
    if (current == 'account') return const AccountPage();
    for (final m in _modules(me)) {
      if (m.key != current) continue;
      if (m == Module.ec) return const EcModulePage();
      return ComingSoonPage(module: m);
    }
    return DashboardPage(onOpen: go);
  }

  @override
  Widget build(BuildContext context) {
    final me = Scope.me(context);
    final w = MediaQuery.sizeOf(context).width;
    final page = KeyedSubtree(key: ValueKey(current), child: _page(me));
    if (w < 760) {
      return Scaffold(
        appBar: AppBar(
          title: Text(_title(me)),
          shape: Border(bottom: BorderSide(color: Fcp.line)),
          actions: [_UserMenu(onAccount: () => go('account')), const SizedBox(width: 8)],
        ),
        drawer: Drawer(
          backgroundColor: Fcp.navy,
          shape: const RoundedRectangleBorder(),
          child: SafeArea(
            child: _SideBar(
              me: me,
              modules: _modules(me),
              current: current,
              expanded: true,
              onPick: (k) {
                Navigator.of(context).pop();
                go(k);
              },
            ),
          ),
        ),
        body: page,
      );
    }
    final expanded = w >= 1100;
    return Scaffold(
      body: Row(children: [
        _SideBar(me: me, modules: _modules(me), current: current, expanded: expanded, onPick: go),
        Expanded(
          child: Column(children: [
            _TopBar(title: _title(me), onAccount: () => go('account')),
            Expanded(child: page),
          ]),
        ),
      ]),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, required this.onAccount});
  final String title;
  final VoidCallback onAccount;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 24),
      decoration: BoxDecoration(color: Fcp.surface, border: Border(bottom: BorderSide(color: Fcp.line))),
      child: Row(children: [
        Text('Fibro Coir', style: TextStyle(color: Fcp.muted, fontSize: 14)),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Icon(Icons.chevron_right, size: 18, color: Fcp.faint),
        ),
        Text(title, style: TextStyle(color: Fcp.text, fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(width: 12),
        const Tag.warn('Test build ${FcpFirebase.build}'),
        const Spacer(),
        _UserMenu(onAccount: onAccount),
      ]),
    );
  }
}

class _UserMenu extends StatelessWidget {
  const _UserMenu({required this.onAccount});
  final VoidCallback onAccount;

  @override
  Widget build(BuildContext context) {
    final me = Scope.me(context);
    return PopupMenuButton<String>(
      tooltip: 'Account',
      offset: const Offset(0, 44),
      onSelected: (v) {
        if (v == 'account') onAccount();
        if (v == 'look') {
          final next = Fcp.dark ? 'light' : 'dark';
          Prefs.setTheme(next);
          themeChoice.value = next;
        }
        if (v == 'out') Auth.signOut();
      },
      itemBuilder: (c) => [
        PopupMenuItem(
          enabled: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(me.name, style: TextStyle(fontWeight: FontWeight.w600, color: Fcp.text)),
            Text('@${me.username} · ${me.isAdmin ? 'Admin' : 'Staff'}', style: TextStyle(fontSize: 12, color: Fcp.muted)),
          ]),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(value: 'account', child: Text('My account')),
        PopupMenuItem(value: 'look', child: Text(Fcp.dark ? 'Light colours' : 'Dark colours')),
        const PopupMenuItem(value: 'out', child: Text('Sign out')),
      ],
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Avatar(me.initials, size: 34),
      ),
    );
  }
}

class _SideBar extends StatelessWidget {
  const _SideBar({
    required this.me,
    required this.modules,
    required this.current,
    required this.expanded,
    required this.onPick,
  });

  final UserProfile me;
  final List<Module> modules;
  final String current;
  final bool expanded;
  final void Function(String) onPick;

  @override
  Widget build(BuildContext context) {
    Widget section(String s) => expanded
        ? Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 16, 6),
            child: Text(s, style: TextStyle(color: Fcp.navyMuted, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
          )
        : const SizedBox(height: 14);
    return Container(
      width: expanded ? 252 : 76,
      color: Fcp.navy,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          height: 60,
          padding: EdgeInsets.symmetric(horizontal: expanded ? 18 : 0),
          alignment: expanded ? Alignment.centerLeft : Alignment.center,
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Fcp.navyActive))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Fcp.brand, borderRadius: BorderRadius.circular(8)),
              child: Text('FC', style: TextStyle(color: Fcp.navy, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
            if (expanded) ...[
              const SizedBox(width: 10),
              Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Fibro Coir', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
                Text('Operations', style: TextStyle(color: Fcp.navyMuted, fontSize: 11.5)),
              ]),
            ],
          ]),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.only(bottom: 12), children: [
            section('MAIN'),
            _Item(icon: Icons.dashboard_outlined, label: 'Dashboard', active: current == 'home', expanded: expanded, onTap: () => onPick('home')),
            section('MODULES'),
            for (final m in modules)
              _Item(
                icon: m.icon,
                label: m.title,
                active: current == m.key,
                expanded: expanded,
                badge: m.ready ? null : 'Soon',
                onTap: () => onPick(m.key),
              ),
            if (me.isAdmin) ...[
              section('ADMIN'),
              _Item(
                  icon: Icons.manage_accounts_outlined,
                  label: 'Users & access',
                  active: current == 'users',
                  expanded: expanded,
                  onTap: () => onPick('users')),
            ],
          ]),
        ),
        InkWell(
          onTap: () => onPick('account'),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: expanded ? 16 : 0, vertical: 14),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: Fcp.navyActive))),
            child: Row(mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center, children: [
              Avatar(me.initials, size: 34, dark: true),
              if (expanded) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(me.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13.5)),
                    Text('${me.isAdmin ? 'Admin' : 'Staff'} · build ${FcpFirebase.build}', style: TextStyle(color: Fcp.navyMuted, fontSize: 12)),
                  ]),
                ),
                IconButton(
                  tooltip: 'Sign out',
                  onPressed: Auth.signOut,
                  icon: Icon(Icons.logout, size: 18, color: Fcp.navyText),
                ),
              ],
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.icon,
    required this.label,
    required this.active,
    required this.expanded,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool expanded;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final color = active ? Colors.white : Fcp.navyText;
    final item = Padding(
      padding: EdgeInsets.symmetric(horizontal: expanded ? 10 : 12, vertical: 2),
      child: Material(
        color: active ? Fcp.navyActive : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          hoverColor: Fcp.navyHover,
          onTap: onTap,
          child: Container(
            height: 42,
            padding: EdgeInsets.symmetric(horizontal: expanded ? 12 : 0),
            child: Row(mainAxisAlignment: expanded ? MainAxisAlignment.start : MainAxisAlignment.center, children: [
              Icon(icon, size: 20, color: active ? Colors.white : Fcp.navyText),
              if (expanded) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: color, fontSize: 14, fontWeight: active ? FontWeight.w600 : FontWeight.w500)),
                ),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: Fcp.navyActive, borderRadius: BorderRadius.circular(10)),
                    child: Text(badge!, style: TextStyle(color: Fcp.navyMuted, fontSize: 10.5, fontWeight: FontWeight.w600)),
                  ),
              ],
            ]),
          ),
        ),
      ),
    );
    return expanded ? item : Tooltip(message: label, child: item);
  }
}
