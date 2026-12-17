import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers/app_providers.dart';
import 'core/theme/app_colors.dart';
import 'core/theme/app_motion.dart';
import 'core/theme/app_theme.dart';
import 'features/body/body_screen.dart';
import 'features/history/history_screen.dart';
import 'features/nutrition/nutrition_screen.dart';
import 'features/plan/plan_screen.dart';
import 'features/progress/progress_screen.dart';
import 'features/splash/splash_screen.dart';
import 'features/today/today_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarBrightness: Brightness.dark,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const ProviderScope(child: PplTrackerApp()));
}

class PplTrackerApp extends StatelessWidget {
  const PplTrackerApp({super.key, this.skipSplash = false});

  final bool skipSplash;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PPL Tracker',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: skipSplash
          ? const MainShell()
          : const SplashScreen(nextScreen: MainShell()),
    );
  }
}

class MainShell extends ConsumerWidget {
  const MainShell({super.key});

  static const List<Widget> _tabs = [
    TodayScreen(),
    HistoryScreen(),
    NutritionScreen(),
    ProgressScreen(),
    BodyScreen(),
    PlanScreen(),
  ];

  static const List<_NavItemData> _navItems = [
    _NavItemData(
      label: 'Today',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
    ),
    _NavItemData(
      label: 'History',
      icon: Icons.calendar_today_outlined,
      activeIcon: Icons.calendar_today,
    ),
    _NavItemData(
      label: 'Nutrition',
      icon: Icons.restaurant_outlined,
      activeIcon: Icons.restaurant,
    ),
    _NavItemData(
      label: 'Progress',
      icon: Icons.bar_chart_outlined,
      activeIcon: Icons.bar_chart_rounded,
    ),
    _NavItemData(
      label: 'Body',
      icon: Icons.accessibility_new_outlined,
      activeIcon: Icons.accessibility_new_rounded,
    ),
    _NavItemData(
      label: 'Plan',
      icon: Icons.layers_outlined,
      activeIcon: Icons.layers,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(bottomTabIndexProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: IndexedStack(index: index, children: _tabs),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.cardBackground,
          border: Border(top: BorderSide(color: AppColors.border, width: 0.8)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 60,
            child: Row(
              children: List.generate(_navItems.length, (i) {
                final item = _navItems[i];
                final active = i == index;
                return Expanded(
                  child: InkWell(
                    onTap: () =>
                        ref.read(bottomTabIndexProvider.notifier).state = i,
                    child: AnimatedContainer(
                      duration: AppMotion.effective(
                        context,
                        AppMotion.smallTransition,
                      ),
                      curve: AppMotion.easeOut,
                      margin: const EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? AppColors.primaryOrange.withValues(alpha: 0.10)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: AppMotion.effective(
                              context,
                              AppMotion.smallTransition,
                            ),
                            curve: AppMotion.easeOut,
                            height: 2.5,
                            width: active ? 18 : 0,
                            margin: const EdgeInsets.only(bottom: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primaryOrange,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          AnimatedScale(
                            scale: active ? 1.06 : 1.0,
                            duration: AppMotion.effective(
                              context,
                              AppMotion.smallTransition,
                            ),
                            curve: AppMotion.easeOut,
                            child: Icon(
                              active ? item.activeIcon : item.icon,
                              size: 20,
                              color: active
                                  ? AppColors.primaryOrange
                                  : AppColors.mutedText,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                item.label,
                                maxLines: 1,
                                style: TextStyle(
                                  color: active
                                      ? AppColors.primaryOrange
                                      : AppColors.mutedText,
                                  fontSize: 10.5,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItemData {
  const _NavItemData({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
}
