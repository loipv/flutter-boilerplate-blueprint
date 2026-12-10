import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:blueprint_app/core/l10n/l10n_extension.dart';
import 'package:blueprint_app/core/utils/app_haptics.dart';
// BEGIN_ADS
import 'package:blueprint_app/features/ads/application/ads_controller.dart';
import 'package:blueprint_app/features/ads/application/app_open_ad_observer.dart';

// END_ADS

class MainScaffold extends ConsumerStatefulWidget {
  const MainScaffold({super.key, required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<MainScaffold> createState() => _MainScaffoldState();
}

class _MainScaffoldState extends ConsumerState<MainScaffold>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fadeController;
  // BEGIN_ADS
  late final AppOpenAdObserver _appOpenObserver;
  // END_ADS

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
      value: 1.0,
    );
    // BEGIN_ADS
    _appOpenObserver = AppOpenAdObserver(
      onResumed: () => ref.read(adsControllerProvider).maybeShowAppOpen(),
    );
    WidgetsBinding.instance.addObserver(_appOpenObserver);
    // Reading the controller starts consent and ad preloading.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(adsControllerProvider);
    });
    // END_ADS
  }

  @override
  void dispose() {
    // BEGIN_ADS
    WidgetsBinding.instance.removeObserver(_appOpenObserver);
    // END_ADS
    _fadeController.dispose();
    super.dispose();
  }

  Future<void> _switchTab(int index) async {
    if (index == widget.navigationShell.currentIndex) {
      widget.navigationShell.goBranch(index, initialLocation: true);
      return;
    }
    await _fadeController.reverse();
    widget.navigationShell.goBranch(index);
    if (mounted) await _fadeController.forward();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FadeTransition(
        opacity: CurvedAnimation(
          parent: _fadeController,
          curve: Curves.easeInOut,
        ),
        child: widget.navigationShell,
      ),
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarThemeData(
          indicatorColor: Theme.of(
            context,
          ).colorScheme.primary.withValues(alpha: 0.12),
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final isSelected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 12,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              color: isSelected
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            );
          }),
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: widget.navigationShell.currentIndex,
          onDestinationSelected: (index) {
            AppHaptics.selectionClick(ref);
            _switchTab(index);
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(LucideIcons.house),
              label: context.l10n.navHome,
            ),
            NavigationDestination(
              icon: const Icon(LucideIcons.compass),
              label: context.l10n.navExplore,
            ),
            NavigationDestination(
              icon: const Icon(LucideIcons.circleUserRound),
              label: context.l10n.navProfile,
            ),
          ],
        ),
      ),
    );
  }
}
