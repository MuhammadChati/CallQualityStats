import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../theme/app_theme.dart';
import 'log_call.dart';
import 'pages.dart';

class _Nav {
  const _Nav(this.label, this.icon, this.page);
  final String label;
  final IconData icon;
  final Widget page;
}

const _items = [
  _Nav('Overview', Icons.space_dashboard_outlined, OverviewPage()),
  _Nav('Log a Call', Icons.add_call, LogCallPage()),
  _Nav('Call History', Icons.history_rounded, HistoryPage()),
  _Nav('Coaching & Reviews', Icons.psychology_outlined, CoachingPage()),
  _Nav('Goals', Icons.flag_outlined, GoalsPage()),
  _Nav('Settings', Icons.settings_outlined, SettingsPage()),
];

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int index = 0;
  bool collapsed = false;

  void _go(int i) => setState(() => index = i);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final body = AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position: Tween(begin: const Offset(0, .015), end: Offset.zero).animate(a),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey(index), child: _items[index].page),
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyL, alt: true): () => showLogCall(context),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: wide
              ? null
              : AppBar(
                  backgroundColor: context.surfaces.sidebar,
                  surfaceTintColor: Colors.transparent,
                  title: const _Brand(compact: false),
                  shape: Border(bottom: BorderSide(color: context.surfaces.border)),
                ),
          drawer: wide
              ? null
              : Drawer(
                  backgroundColor: context.surfaces.sidebar,
                  child: SafeArea(child: _Sidebar(index: index, collapsed: false, onTap: (i) {
                    Navigator.pop(context);
                    _go(i);
                  })),
                ),
          floatingActionButton: (!wide && index != 1)
              ? FloatingActionButton.extended(
                  onPressed: () => showLogCall(context),
                  backgroundColor: context.colors.primary,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.add_call),
                  label: const Text('Log a call'),
                )
              : null,
          body: wide
              ? Row(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    width: collapsed ? 76 : 248,
                    decoration: BoxDecoration(
                      color: context.surfaces.sidebar,
                      border: Border(right: BorderSide(color: context.surfaces.border)),
                    ),
                    child: _Sidebar(
                      index: index,
                      collapsed: collapsed,
                      onTap: _go,
                      onToggle: () => setState(() => collapsed = !collapsed),
                    ),
                  ),
                  Expanded(child: body),
                ])
              : body,
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.compact});
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(9)),
          child: const Icon(Icons.graphic_eq_rounded, color: Colors.white, size: 19),
        ),
        if (!compact) ...[
          const SizedBox(width: 10),
          Text('CallProgress', style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ],
      ]);
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.index, required this.collapsed, required this.onTap, this.onToggle});
  final int index;
  final bool collapsed;
  final ValueChanged<int> onTap;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final s = context.surfaces;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: EdgeInsets.only(left: collapsed ? 10 : 6, bottom: 22),
          child: _Brand(compact: collapsed),
        ),
        if (!collapsed)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: FilledButton.icon(
              onPressed: () => showLogCall(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Log a call'),
            ),
          ),
        for (var i = 0; i < _items.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Tooltip(
              message: collapsed ? _items[i].label : '',
              child: Material(
                color: i == index ? context.colors.primaryContainer : Colors.transparent,
                borderRadius: BorderRadius.circular(9),
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => onTap(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    child: Row(children: [
                      Icon(_items[i].icon, size: 19, color: i == index ? context.colors.primary : s.muted),
                      if (!collapsed) ...[
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(_items[i].label,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: i == index ? FontWeight.w600 : FontWeight.w500,
                                color: i == index ? context.colors.onPrimaryContainer : null,
                              )),
                        ),
                      ],
                    ]),
                  ),
                ),
              ),
            ),
          ),
        const Spacer(),
        Row(children: [
          IconButton(
            tooltip: 'Toggle theme',
            onPressed: () => store.setTheme(context.isDark ? ThemeMode.light : ThemeMode.dark),
            icon: Icon(context.isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 19),
          ),
          if (onToggle != null && !collapsed) const Spacer(),
          if (onToggle != null)
            IconButton(
              tooltip: collapsed ? 'Expand' : 'Collapse',
              onPressed: onToggle,
              icon: Icon(collapsed ? Icons.keyboard_double_arrow_right : Icons.keyboard_double_arrow_left, size: 19),
            ),
        ]),
      ]),
    );
  }
}
