import 'package:flutter/material.dart';

import '../../ui/ui.dart';
import '../receive/receive_screen.dart';
import '../send/send_screen.dart';
import '../updates/capability_store.dart';
import '../updates/update_center_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({required this.capabilityStore, super.key});

  final CapabilityStore capabilityStore;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _destination = 0;

  late final List<Widget> _screens = <Widget>[
    SendScreen(capabilityStore: widget.capabilityStore),
    ReceiveScreen(capabilityStore: widget.capabilityStore),
    UpdateCenterScreen(
      capabilityStore: widget.capabilityStore,
      onReceiveUpdate: () => setState(() => _destination = 1),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.capabilityStore,
      builder: (BuildContext context, Widget? child) {
        final InstalledCapabilityPack? installed =
            widget.capabilityStore.installed;
        return Scaffold(
          appBar: AppBar(
            toolbarHeight: 68,
            titleSpacing: MediaQuery.sizeOf(context).width < 600 ? 12 : 24,
            title: const _Brand(),
            actions: <Widget>[
              const QrxStatusBadge(
                label: '离线',
                tone: QrxStatusTone.success,
                icon: Icons.cloud_off_outlined,
              ),
              const SizedBox(width: QrxSpacing.xs),
              const _ThemeModeMenu(),
              SizedBox(
                width: MediaQuery.sizeOf(context).width < 600
                    ? QrxSpacing.xs
                    : QrxSpacing.md,
              ),
            ],
          ),
          body: Column(
            children: <Widget>[
              if (installed?.requiresRiskWarning ?? false)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    QrxSpacing.sm,
                    QrxSpacing.xs,
                    QrxSpacing.sm,
                    0,
                  ),
                  child: QrxCapabilityRiskNotice(
                    trust: QrxCapabilityTrust.unsigned,
                    compact: true,
                  ),
                ),
              Expanded(
                child: LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final bool wide = constraints.maxWidth >= 1040;
                    if (!wide) {
                      return IndexedStack(
                        index: _destination,
                        children: _screens,
                      );
                    }
                    return Row(
                      children: <Widget>[
                        NavigationRail(
                          selectedIndex: _destination,
                          labelType: NavigationRailLabelType.all,
                          groupAlignment: -0.75,
                          onDestinationSelected: (int value) {
                            setState(() => _destination = value);
                          },
                          destinations: const <NavigationRailDestination>[
                            NavigationRailDestination(
                              icon: Icon(Icons.upload_outlined),
                              selectedIcon: Icon(Icons.upload_rounded),
                              label: Text('发送'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.qr_code_scanner_outlined),
                              selectedIcon: Icon(Icons.qr_code_scanner_rounded),
                              label: Text('接收'),
                            ),
                            NavigationRailDestination(
                              icon: Icon(Icons.extension_outlined),
                              selectedIcon: Icon(Icons.extension_rounded),
                              label: Text('更新'),
                            ),
                          ],
                        ),
                        const VerticalDivider(),
                        Expanded(
                          child: IndexedStack(
                            index: _destination,
                            children: _screens,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
          bottomNavigationBar: MediaQuery.sizeOf(context).width >= 1040
              ? null
              : NavigationBar(
                  selectedIndex: _destination,
                  onDestinationSelected: (int value) {
                    setState(() => _destination = value);
                  },
                  destinations: const <NavigationDestination>[
                    NavigationDestination(
                      icon: Icon(Icons.upload_outlined),
                      selectedIcon: Icon(Icons.upload_rounded),
                      label: '发送',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.qr_code_scanner_outlined),
                      selectedIcon: Icon(Icons.qr_code_scanner_rounded),
                      label: '接收',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.extension_outlined),
                      selectedIcon: Icon(Icons.extension_rounded),
                      label: '更新',
                    ),
                  ],
                ),
        );
      },
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.primary,
            borderRadius: QrxRadii.control,
          ),
          child: Icon(Icons.qr_code_2_rounded, color: colors.onPrimary),
        ),
        const SizedBox(width: QrxSpacing.sm),
        Text('QRelay', style: Theme.of(context).textTheme.titleLarge),
      ],
    );
  }
}

class _ThemeModeMenu extends StatelessWidget {
  const _ThemeModeMenu();

  @override
  Widget build(BuildContext context) {
    final QrxThemeController controller = context.qrxThemeController;
    final ThemeMode selectedMode = controller.themeMode;

    return PopupMenuButton<ThemeMode>(
      key: const ValueKey<String>('theme-mode-menu'),
      initialValue: selectedMode,
      tooltip: '外观',
      icon: Icon(_themeIcon(selectedMode)),
      onSelected: controller.setThemeMode,
      itemBuilder: (BuildContext context) => <PopupMenuEntry<ThemeMode>>[
        _themeMenuItem(
          mode: ThemeMode.system,
          selectedMode: selectedMode,
          icon: Icons.brightness_auto_rounded,
          label: '跟随系统',
        ),
        _themeMenuItem(
          mode: ThemeMode.light,
          selectedMode: selectedMode,
          icon: Icons.light_mode_rounded,
          label: '浅色',
        ),
        _themeMenuItem(
          mode: ThemeMode.dark,
          selectedMode: selectedMode,
          icon: Icons.dark_mode_rounded,
          label: '深色',
        ),
      ],
    );
  }

  PopupMenuItem<ThemeMode> _themeMenuItem({
    required ThemeMode mode,
    required ThemeMode selectedMode,
    required IconData icon,
    required String label,
  }) {
    final bool selected = mode == selectedMode;
    return PopupMenuItem<ThemeMode>(
      value: mode,
      child: Row(
        children: <Widget>[
          Icon(icon, size: 20),
          const SizedBox(width: QrxSpacing.sm),
          Expanded(child: Text(label)),
          const SizedBox(width: QrxSpacing.md),
          if (selected) const Icon(Icons.check_rounded, size: 18),
        ],
      ),
    );
  }

  IconData _themeIcon(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.system => Icons.brightness_auto_rounded,
      ThemeMode.light => Icons.light_mode_rounded,
      ThemeMode.dark => Icons.dark_mode_rounded,
    };
  }
}
