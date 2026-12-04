import 'dart:async';

import 'package:flutter_application/core/services/auto_wallpaper_service.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:flutter_application/app/routes/app_routes.dart';
import 'package:flutter_application/app/theme/app_colors.dart';
import 'package:flutter_application/app/theme/app_text.dart';
import 'package:flutter_application/app/theme/app_theme.dart';
import 'package:flutter_application/app/theme/app_theme_data.dart';
import 'package:flutter_application/core/services/app_state.dart';
import 'package:flutter_application/core/services/notification_service.dart';
import 'package:flutter_application/core/widgets/app_widgets.dart';
import 'package:flutter_application/features/calendar/presentation/screens/calendar_screen.dart';
import 'package:flutter_application/features/calendar/presentation/screens/event_detail_screen.dart';
import 'package:flutter_application/features/dashboard/presentation/screens/home_screen.dart';
import 'package:flutter_application/features/lock_screen/presentation/screens/lock_screen.dart';
import 'package:flutter_application/features/settings_screen/presentation/screens/onboarding_screen.dart';
import 'package:flutter_application/features/settings_screen/presentation/screens/settings_screen.dart';
import 'package:flutter_application/features/todo/presentation/screens/task_detail_screen.dart';
import 'package:flutter_application/features/todo/presentation/screens/todo_screen.dart';
import 'package:flutter_application/features/vip/presentation/screens/vip_screen.dart';
import 'package:flutter_application/core/utils/strings.dart';
import 'package:flutter_application/features/note/presentation/screens/note_edit_screen.dart';

class SuperCalendarApp extends StatefulWidget {
  const SuperCalendarApp({super.key, required this.state});

  /// Already-loaded application state.
  final AppState state;

  @override
  State<SuperCalendarApp> createState() => _SuperCalendarAppState();
}

class _SuperCalendarAppState extends State<SuperCalendarApp>
    with WidgetsBindingObserver {
  AppState get _app => widget.state;
  Timer? _wallpaperRefresh;
  int? _wallpaperRevision;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _app.themeRevision.addListener(_onThemeChanged);
    if (supportsDailyWallpaper) _app.addListener(_queueWallpaperRefresh);
    unawaited(_initNotifications());
    unawaited(_syncWallpaper(catchUp: true));
  }

  @override
  void didUpdateWidget(SuperCalendarApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state == _app) return;
    oldWidget.state.themeRevision.removeListener(_onThemeChanged);
    _app.themeRevision.addListener(_onThemeChanged);
    if (!supportsDailyWallpaper) return;
    oldWidget.state.removeListener(_queueWallpaperRefresh);
    _app.addListener(_queueWallpaperRefresh);
    _wallpaperRefresh?.cancel();
    _wallpaperRevision = null;
    unawaited(_syncWallpaper(catchUp: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _app.themeRevision.removeListener(_onThemeChanged);
    _app.removeListener(_queueWallpaperRefresh);
    _wallpaperRefresh?.cancel();
    super.dispose();
  }

  void _queueWallpaperRefresh() {
    _wallpaperRefresh?.cancel();
    _wallpaperRefresh = Timer(const Duration(milliseconds: 400), () {
      unawaited(_syncWallpaper());
    });
  }

  Future<void> _syncWallpaper({bool catchUp = false}) async {
    if (!mounted || !supportsDailyWallpaper) return;
    final app = _app;
    final revision = AutoWallpaperService.contentRevision(app);
    if (!catchUp && revision == _wallpaperRevision) return;
    try {
      // The Android worker reads its own snapshot from the local database.
      await app.flush();
    } catch (error) {
      debugPrint('Could not save planner data for wallpaper: $error');
      return;
    }
    if (!mounted || app != _app) return;
    if (revision != AutoWallpaperService.contentRevision(app)) {
      _queueWallpaperRefresh();
      return;
    }
    _wallpaperRevision = revision;
    await AutoWallpaperService.catchUp(contentRevision: revision);
  }

  Future<void> _initNotifications() async {
    await _app.notifications.init(
      onOpen: (target) => unawaited(_openTarget(target)),
      onDataChanged: () => unawaited(_reloadPlanner()),
    );
    final launch = await _app.notifications.launchTarget();
    if (launch != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(_openTarget(launch)),
      );
    }
  }

  /// Opens the screen a tapped notification points at.
  Future<void> _openTarget(NotificationTarget target) async {
    await _reloadPlanner();
    if (!mounted) return;
    final navigator = rootNavigatorKey.currentState;
    if (navigator == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_openTarget(target));
      });
      return;
    }
    Widget? page;
    switch (target.type) {
      case NotificationTarget.event:
        final event = _app.events.byId(target.id);
        if (event != null) {
          final occurrence = target.occurrenceDate == null
              ? event
              : event.resolvedOccurrenceOn(target.occurrenceDate!);
          if (occurrence != null) page = EventDetailScreen(event: occurrence);
        }
      case NotificationTarget.task:
        final task = _app.tasks.byId(target.id);
        if (task != null) page = TaskDetailScreen(task: task);
      case NotificationTarget.quickNote:
        page = const NoteEditScreen(quick: true);
      case NotificationTarget.schedule:
        page = const CalendarScreen();
      case NotificationTarget.lockScreen:
        // The lock screen notification opens the next event of the day, or
        // the lock screen layout when nothing is left on the schedule.
        final next = _app
            .visibleCalendarEventsOn(_app.today)
            .where((e) => e.endTime.isAfter(_app.now))
            .firstOrNull;
        page = next == null
            ? const LockScreen()
            : EventDetailScreen(event: next);
    }
    if (page == null) return;
    final destination = page;
    navigator.push(MaterialPageRoute<void>(builder: (_) => destination));
  }

  Future<void> _reloadPlanner() async {
    try {
      await _app.reloadFromDisk();
    } catch (error) {
      debugPrint('Could not reload planner: $error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // A notification action may have changed data while we were away.
    unawaited(_reloadPlanner().then((_) => _syncWallpaper(catchUp: true)));
    unawaited(_app.refreshSystemCalendar());
  }

  @override
  void didChangePlatformBrightness() {
    if (_app.themeMode == ThemeMode.system) _app.applyTheme();
  }

  void _onThemeChanged() {
    if (!mounted) return;
    // Colors are read from AppTheme rather than through an InheritedWidget,
    // so every element (const ones included) has to be asked to rebuild.
    void rebuild(Element element) {
      element.markNeedsBuild();
      element.visitChildren(rebuild);
    }

    setState(() {});
    (context as Element).visitChildren(rebuild);
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _app,
      child: MaterialApp(
        title: 'SuperCalendar',
        debugShowCheckedModeBanner: false,
        navigatorKey: rootNavigatorKey,
        theme: buildAppTheme(),
        builder: (context, child) => ColoredBox(
          color: AppColors.background,
          child: ScreenBackground(imagePath: AppTheme.current.backgroundPhoto, child: child ?? const SizedBox.shrink()),
        ),
        home: _app.settings.onboarded
            ? const AppShell()
            : OnboardingScreen(
                onDone: () => rootNavigatorKey.currentState?.pushReplacement(
                  MaterialPageRoute<void>(builder: (_) => const AppShell()),
                ),
              ),
      ),
    );
  }
}

/// Hosts the five tabs and the bottom navigation.
class AppShell extends StatelessWidget {
  const AppShell({super.key});

  static const _roots = <Widget>[
    HomeScreen(),
    CalendarScreen(),
    TodoScreen(),
    VipScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final dark = AppTheme.palette.dark;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final navigator = tabNavigatorKeys[app.tab].currentState;
        if (navigator != null && navigator.canPop()) {
          unawaited(navigator.maybePop());
        } else if (app.tab != AppTab.home) {
          app.setTab(AppTab.home);
        } else {
          SystemNavigator.pop();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
            .copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: AppColors.surface,
              systemNavigationBarIconBrightness: dark
                  ? Brightness.light
                  : Brightness.dark,
            ),
        child: Scaffold(
          body: Column(
            children: [
              if (app.hasWriteFailures)
                MaterialBanner(
                  content: Text(tr('Some changes could not be saved')),
                  actions: [
                    TextButton(
                      onPressed: () async {
                        try {
                          await app.retryWrites();
                        } catch (_) {
                          if (context.mounted) {
                            showAppSnack(
                              context,
                              'Could not save changes. Please try again.',
                            );
                          }
                        }
                      },
                      child: Text(tr('Try again')),
                    ),
                  ],
                ),
              Expanded(
                child: IndexedStack(
                  index: app.tab,
                  children: [
                    for (var i = 0; i < _roots.length; i++)
                      Navigator(
                        key: tabNavigatorKeys[i],
                        onGenerateRoute: (_) =>
                            MaterialPageRoute<void>(builder: (_) => _roots[i]),
                      ),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: _BottomNavigation(
            index: app.tab,
            onTap: app.setTab,
          ),
        ),
      ),
    );
  }
}

class _BottomNavigation extends StatelessWidget {
  const _BottomNavigation({required this.index, required this.onTap});

  final int index;
  final ValueChanged<int> onTap;

  static const _items = [
    (LucideIcons.house, 'Home'),
    (LucideIcons.calendarDays, 'Calendar'),
    (LucideIcons.circleCheckBig, 'To-do'),
    (LucideIcons.gem, 'VIP'),
    (LucideIcons.settings, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: 36,
                          height: 28,
                          decoration: BoxDecoration(
                            color: i == index
                                ? AppColors.primarySoft
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            _items[i].$1,
                            size: 17,
                            color: i == index
                                ? AppColors.primary
                                : AppColors.muted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tr(_items[i].$2),
                          style: AppText.s(
                            10,
                            color: i == index
                                ? AppColors.primary
                                : AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
