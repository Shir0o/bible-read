import 'package:bible_read/pages/community_page.dart';
import 'package:bible_read/pages/journey_page.dart';
import 'package:bible_read/pages/home_page.dart';
import 'package:bible_read/widgets/nav_glyphs.dart';
import 'package:bible_read/widgets/responsive_scaffold.dart';

import 'package:bible_read/widgets/navigation_menu_scope.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:bible_read/l10n/l10n.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'dart:async';

import 'package:bible_read/pages/welcome_page.dart';
import 'package:bible_read/pages/auth_selection_page.dart';
import 'package:bible_read/pages/login_page.dart'; // Added
import 'package:bible_read/pages/signup_page.dart';
import '../main.dart' show incomingLinkHandler;
import '../widgets/community/invite_welcome.dart';
import 'package:bible_read/widgets/animated_page_route.dart'; // Added
import '../services/app_check_service.dart';
import '../services/circle_service.dart';
import '../services/google_sign_in_factory.dart';
import '../services/group_service.dart';
import '../services/private_user_data_service.dart';
import '../services/reading_status_service.dart';
import '../services/data_cache_service.dart';
import '../services/user_preferences_service.dart';
import '../services/vibration_service.dart';
import '../services/connectivity_service.dart';
import '../services/error_logger.dart';
import '../services/usage_event_service.dart';
import '../services/web_count_service.dart';
import '../theme/breakpoints.dart';
import '../widgets/app_top_bar.dart';
import '../widgets/check_in_calendar_button.dart';
import '../widgets/guest_account_sheet.dart';
import '../widgets/read_through_host.dart';

typedef SendLikeNotification = Future<void> Function({
  required String ownerUid,
  required String likerName,
});

class MainPage extends StatefulWidget {
  /// The Circle tab's index in the bottom navigation.
  static const int circleTabIndex = 1;

  /// The web address of each tab, by index.
  static const List<String> tabPaths = ['/', '/circle', '/path'];

  /// The tab [path] opens; anything unknown, invite links included, is Today.
  static int tabForPath(String path) {
    final index = tabPaths.indexOf(path);
    return index < 0 ? 0 : index;
  }

  /// A tab a notification handler wants shown once a MainPage is listening.
  /// Handlers set this instead of pushing a second app shell over the first.
  static final ValueNotifier<int> requestedTab = ValueNotifier<int>(0);

  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final GoogleSignIn Function() googleSignInProvider;
  final SendLikeNotification? sendLikeNotification;
  final FirebaseMessaging messaging;
  final VibrationService vibrationService;
  final ReadingStatusService? readingStatusService;
  final FirebaseFunctions? functions;

  /// Deletes this device's push token when a reader signs out. Tests pass a
  /// stand-in; the app uses the real messaging token.
  final Future<void> Function()? deleteMessagingToken;

  /// The tab to show first. Used when a notification opens Circle.
  final int initialIndex;

  // Expose onNavigate for testing overrides if needed, though usually not passed
  final bool Function(int)? onNavigate;

  MainPage({
    super.key,
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
    GoogleSignIn Function()? googleSignInProvider,
    FirebaseMessaging? messaging,
    VibrationService? vibrationService,
    this.readingStatusService,
    this.sendLikeNotification,
    this.functions,
    this.deleteMessagingToken,
    this.initialIndex = 0,
    this.onNavigate,
  })  : firestore = firestore ?? FirebaseFirestore.instance,
        auth = auth ?? FirebaseAuth.instance,
        messaging = messaging ?? FirebaseMessaging.instance,
        googleSignInProvider = googleSignInProvider ?? createGoogleSignIn,
        vibrationService = vibrationService ?? const VibrationService();

  @override
  State<MainPage> createState() => MainPageState();
}

class MainPageState extends State<MainPage> {
  static const int _homeIndex = 0;

  int _selectedIndex = _homeIndex;

  // Expose selectedIndex for testing
  @visibleForTesting
  int get selectedIndex => _selectedIndex;

  VibrationService get vibrationService => widget.vibrationService;
  late final GroupService _groupService;
  late final CircleService _circleService;

  late final DataCacheService _cacheService;
  late final ReadingStatusService _readingStatusService;
  late final UserPreferencesService _userPreferencesService;
  late final ConnectivityService _connectivityService;
  late final List<Widget> _pages;
  late final Stream<User?> _authStream;

  List<int> _navigationHistory = [_homeIndex];
  bool _showAuthSelection = false;
  bool _isOfflineGuest = false;

  /// Whether this page has counted, or need not count, a website visitor.
  bool _webVisitSettled = false;
  StreamSubscription<ConnectionStatus>? _connectivitySub;
  StreamSubscription<User?>? _webUserSub;

  /// The navigator inside the shell, so that on the web pages open under its
  /// navigation. Unused in the apps.
  final GlobalKey<NavigatorState> _shellNavigatorKey =
      GlobalKey<NavigatorState>();
  final GlobalKey<HomePageState> _homeKey = GlobalKey<HomePageState>();

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
    _navigationHistory = [_selectedIndex];
    MainPage.requestedTab.addListener(_handleRequestedTab);
    if (MainPage.requestedTab.value != 0) {
      final requested = MainPage.requestedTab.value;
      MainPage.requestedTab.value = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onItemTapped(requested);
      });
    }
    _authStream = widget.auth.authStateChanges();
    _cacheService = DataCacheService();
    _connectivityService = ConnectivityService();
    _connectivitySub = _connectivityService.status.listen((status) {
      if (status == ConnectionStatus.online &&
          _isOfflineGuest &&
          widget.auth.currentUser == null) {
        _promoteOfflineGuest();
      }
    });
    // ... rest of init ...
    _readingStatusService = widget.readingStatusService ??
        ReadingStatusService(
          firestore: widget.firestore,
          auth: widget.auth,
          cache: _cacheService,
        );
    _groupService = GroupService(firestore: widget.firestore);
    _circleService = CircleService(firestore: widget.firestore);
    _userPreferencesService = UserPreferencesService(
      firestore: widget.firestore,
    );

    unawaited(_saveFcmToken());
    unawaited(_recordAppOpen());
    unawaited(widget.vibrationService.warmUp());

    _pages = [
      HomePage(
        key: _homeKey,
        firestore: widget.firestore,
        auth: widget.auth,
        readingStatusService: _readingStatusService,
        userPreferencesService: _userPreferencesService,
        groupService: _groupService,
        googleSignInProvider: widget.googleSignInProvider,
        dateProvider: () => DateTime.now(),
        onOpenJourney: () => _onItemTapped(2),
        onOpenCommunity: () => _onItemTapped(1),
        connectivityService: _connectivityService,
        canAutoOpenCheckIn: () => !incomingLinkHandler.hasInvite,
      ),
      CommunityPage(
        auth: widget.auth,
        firestore: widget.firestore,
        groupService: _groupService,
        circleService: _circleService,
        readingStatusService: _readingStatusService,
        vibrationService: widget.vibrationService,
        onSendLikeNotification: widget.sendLikeNotification ??
            ({required String ownerUid, required String likerName}) async {
              final functions = widget.functions ??
                  FirebaseFunctions.instanceFor(region: 'us-central1');
              await AppCheckService.instance.guard(
                () => functions.httpsCallable('sendLikeNotification').call({
                  'ownerUid': ownerUid,
                  'likerName': likerName,
                }),
              );
            },
        dateProvider: () => DateTime.now(),
      ),
      JourneyPage(
        auth: widget.auth,
        firestore: widget.firestore,
        vibrationService: widget.vibrationService,
        dateProvider: () => DateTime.now(),
      ),
    ];

    if (Breakpoints.web) {
      _handleWebUser(widget.auth.currentUser);
      _webUserSub = widget.auth
          .authStateChanges()
          .listen((user) => setState(() => _handleWebUser(user)));
    }
  }

  /// Shows the tab in the address bar once someone is signed in. Until then
  /// the address stays as it was opened, so an invite link is not lost.
  /// Circle needs an account, so a guest who opens its address lands on Today.
  void _handleWebUser(User? user) {
    if (user == null) return;
    if (user.isAnonymous && _selectedIndex == MainPage.circleTabIndex) {
      _selectedIndex = _homeIndex;
      _navigationHistory = [_homeIndex];
    }
    _updateAddress();
  }

  void _updateAddress() {
    if (!Breakpoints.web) return;
    unawaited(
      SystemNavigator.routeInformationUpdated(
        uri: Uri(path: MainPage.tabPaths[_selectedIndex]),
        replace: true,
      ),
    );
  }

  /// Goes back one step: out of a page opened inside the shell, then through
  /// the tabs visited, then (in a browser) out of the app.
  Future<void> _handleBack() async {
    if (await _shellNavigatorKey.currentState?.maybePop() ?? false) return;
    if (!mounted) return;
    if (_navigationHistory.length <= 1) {
      await SystemNavigator.pop();
      return;
    }
    setState(() {
      _navigationHistory.removeLast();
      _selectedIndex = _navigationHistory.last;
    });
    _updateAddress();
  }

  /// Closes any page open inside the shell, back to the tab itself.
  void _closeShellPages() =>
      _shellNavigatorKey.currentState?.popUntil((route) => route.isFirst);

  void _openCheckIn() {
    final home = _homeKey.currentState;
    if (home != null) {
      home.openCheckInPage();
    } else {
      // Today has not been shown yet. It opens the check-in by itself the
      // first time, unless today is already read.
      _onItemTapped(_homeIndex);
    }
  }

  @override
  void dispose() {
    MainPage.requestedTab.removeListener(_handleRequestedTab);
    _connectivitySub?.cancel();
    _webUserSub?.cancel();
    _connectivityService.dispose();
    super.dispose();
  }

  Future<void> _promoteOfflineGuest() async {
    try {
      await widget.auth.signInAnonymously();
      if (mounted) {
        setState(() {
          _isOfflineGuest = false;
        });
      }
      unawaited(_recordAppOpen());
      unawaited(WebCountService.instance.add(WebCount.guestStarts));
    } catch (_) {
      // Retain offline guest session until network succeeds.
    }
  }

  void _handleRequestedTab() {
    final requested = MainPage.requestedTab.value;
    if (requested == 0) return;
    // Always clear first: a request for the tab we are already on must not
    // leave a stale value that swallows the next request.
    MainPage.requestedTab.value = 0;
    if (requested == _selectedIndex) return;
    if (mounted) _onItemTapped(requested);
  }

  Future<void> _recordAppOpen() async {
    final user = widget.auth.currentUser;
    if (user == null) return;
    await UsageEventService(firestore: widget.firestore).recordAppOpen(
      uid: user.uid,
      date: DateTime.now(),
    );
  }

  Future<void> _saveFcmToken() async {
    // Asking for a token would prompt for notification permission, and the
    // web has no push yet.
    if (kIsWeb) return;
    final user = widget.auth.currentUser;
    if (user == null || user.isAnonymous) return;
    try {
      // ignore: deprecated_member_use
      final token = await widget.messaging.getToken();
      if (token != null) {
        await PrivateUserDataService(firestore: widget.firestore)
            .saveFcmToken(user.uid, token);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error saving FCM token: $e');
      }
    }
  }

  // Expose onItemTapped for testing
  @visibleForTesting
  void onItemTapped(int index) {
    _onItemTapped(index);
  }

  void _onItemTapped(int index) {
    final user = widget.auth.currentUser;
    if (user == null && !_isOfflineGuest) return;
    if (widget.onNavigate != null && !widget.onNavigate!(index)) return;

    final isAnonymous = _isOfflineGuest || (user?.isAnonymous == true);
    if (index == 1 && isAnonymous) {
      unawaited(vibrationService.lightImpact());
      _showGuestAccountSheet(context);
      return;
    }

    unawaited(vibrationService.lightImpact());
    _closeShellPages();
    if (_selectedIndex == index) return;

    setState(() {
      _selectedIndex = index;
      _navigationHistory.add(index);
    });
    _updateAddress();
  }

  // Helper to maintain compatibility if menu expects specific indices,
  // currently menu actions should just be navigation pushes.
  @visibleForTesting
  void navigateFromMenu(int index) {
    _navigateFromMenu(index);
  }

  void _navigateFromMenu(int index) {
    final user = widget.auth.currentUser;
    if (user == null && !_isOfflineGuest) return;
    if (widget.onNavigate != null && !widget.onNavigate!(index)) return;

    final isAnonymous = _isOfflineGuest || (user?.isAnonymous == true);
    if (index == 1 && isAnonymous) {
      unawaited(vibrationService.lightImpact());
      _showGuestAccountSheet(context);
      return;
    }

    unawaited(vibrationService.lightImpact());
    _closeShellPages();

    if (index >= 0 && index < 3) {
      setState(() {
        _selectedIndex = index;
        _navigationHistory.add(index);
      });
      _updateAddress();
    }
  }

  void _showGuestAccountSheet(BuildContext context) {
    showGuestAccountSheet(
      context,
      auth: widget.auth,
      firestore: widget.firestore,
      googleSignInProvider: widget.googleSignInProvider,
      vibrationService: widget.vibrationService,
    );
  }

  @override
  void didUpdateWidget(covariant MainPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.auth != widget.auth) {
      _authStream = widget.auth.authStateChanges();
      _cacheService.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = widget.auth.currentUser;
    // Read here so that this page rebuilds when it becomes the one on show.
    final route = ModalRoute.of(context);

    return StreamBuilder<User?>(
      stream: _authStream,
      initialData: currentUser,
      builder: (context, snapshot) {
        // If we have a user (either from initialData or stream), show the main UI right away.
        // This avoids the stuck-on-loading-screen feeling.
        final user = snapshot.data;

        if (user == null && !_isOfflineGuest) {
          // If the stream is still waiting and we don't have a currentUser yet, show loader.
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(
                  child:
                      CircularProgressIndicator()), // token-exempt: auth-gate splash, no content shape yet
            );
          }

          // Real null user: show Welcome/Auth
          if (_showAuthSelection) {
            return PopScope(
              canPop: false,
              onPopInvokedWithResult: (didPop, result) {
                if (didPop) return;
                // A sign-in message belongs to this screen only.
                ScaffoldMessenger.of(context).clearSnackBars();
                setState(() {
                  _showAuthSelection = false;
                });
              },
              child: AuthSelectionPage(
                auth: widget.auth,
                firestore: widget.firestore,
                googleSignInProvider: widget.googleSignInProvider,
                vibrationService: widget.vibrationService,
                mainPageBuilder: (context) => buildMainPage(context),
              ),
            );
          }
          void openLogin() {
            unawaited(widget.vibrationService.lightImpact());
            Navigator.of(context).push(
              animatedPageRoute(
                LoginPage(
                  auth: widget.auth,
                  firestore: widget.firestore,
                  googleSignInProvider: widget.googleSignInProvider,
                  vibrationService: widget.vibrationService,
                  mainPageBuilder: (context) => buildMainPage(context),
                ),
              ),
            );
          }

          final welcome = WelcomePage(
            onStartReading: _startAsGuest,
            onGetStarted: () {
              if (Breakpoints.web) {
                _openWebSignUp(context);
                return;
              }
              setState(() {
                _showAuthSelection = true;
              });
            },
            onLogin: openLogin,
          );
          if (!Breakpoints.web) return welcome;
          _countWebVisit();

          // A visitor who followed an invite link sees what they were sent.
          return ValueListenableBuilder<String?>(
            valueListenable: incomingLinkHandler.heldCode,
            builder: (context, code, _) => code == null
                ? welcome
                : InviteWelcome(
                    code: code,
                    onCreateAccount: () {
                      unawaited(widget.vibrationService.lightImpact());
                      Navigator.of(context).push(
                        animatedPageRoute(
                          SignupPage(
                            auth: widget.auth,
                            firestore: widget.firestore,
                            googleSignInProvider: widget.googleSignInProvider,
                            vibrationService: widget.vibrationService,
                            mainPageBuilder: (context) =>
                                buildMainPage(context),
                          ),
                        ),
                      );
                    },
                    onLogin: openLogin,
                  ),
          );
        }

        if (user != null &&
            route != null &&
            route.isCurrent &&
            incomingLinkHandler.heldCode.value != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && route.isCurrent) incomingLinkHandler.onSignedIn();
          });
        }

        // We have a user! Show the responsive UI immediately. Someone who signs
        // out later is not a visitor.
        _webVisitSettled = true;
        final colorScheme = Theme.of(context).colorScheme;
        final destinations = [
          NavigationDestination(
            icon: TodayGlyph(color: colorScheme.onSurfaceVariant),
            selectedIcon: TodayGlyph(color: colorScheme.primary),
            label: context.l10n.mainNavToday,
          ),
          NavigationDestination(
            icon: CircleGlyph(color: colorScheme.onSurfaceVariant),
            selectedIcon: CircleGlyph(color: colorScheme.primary),
            label: context.l10n.mainNavCircle,
          ),
          NavigationDestination(
            icon: PathGlyph(color: colorScheme.onSurfaceVariant),
            selectedIcon: PathGlyph(color: colorScheme.primary),
            label: context.l10n.mainNavPath,
          ),
        ];
        return ReadThroughHost(
          auth: widget.auth,
          firestore: widget.firestore,
          vibrationService: widget.vibrationService,
          child: PopScope(
            canPop: !Breakpoints.web && _navigationHistory.length <= 1,
            onPopInvokedWithResult: (didPop, result) {
              if (!didPop) unawaited(_handleBack());
            },
            child: NavigationMenuScope(
              onNavigate: _navigateFromMenu,
              vibrationService: widget.vibrationService,
              auth: widget.auth,
              firestore: widget.firestore,
              deleteMessagingToken: widget.deleteMessagingToken,
              mainPageBuilder: (context) => buildMainPage(context),
              child: ResponsiveScaffold(
                selectedIndex:
                    _selectedIndex >= _pages.length ? 0 : _selectedIndex,
                contentIndex: _selectedIndex,
                onDestinationSelected: _onItemTapped,
                pages: _pages,
                destinations: destinations,
                navigatorKey: Breakpoints.web ? _shellNavigatorKey : null,
                topBarActions: [
                  _TodayCheckInButton(
                    uid: user?.uid,
                    service: _readingStatusService,
                    onPressed: _openCheckIn,
                  ),
                  Builder(
                    builder: (context) => TopBarAccountButton(
                      user: user,
                      onPressed: () {
                        unawaited(widget.vibrationService.lightImpact());
                        _closeShellPages();
                        NavigationMenuScope.of(context).showMenu(
                          _shellNavigatorKey.currentContext ?? context,
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _startAsGuest() async {
    unawaited(widget.vibrationService.lightImpact());
    try {
      await widget.auth.signInAnonymously();
      unawaited(_recordAppOpen());
      unawaited(WebCountService.instance.add(WebCount.guestStarts));
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (mounted) {
        setState(() {
          _isOfflineGuest = true;
        });
      }
    }
  }

  /// Counts a signed-out visitor to the website, once.
  void _countWebVisit() {
    if (_webVisitSettled) return;
    _webVisitSettled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        WebCountService.instance.addOncePerDay(
          incomingLinkHandler.heldCode.value == null
              ? WebCount.visits
              : WebCount.inviteVisits,
        ),
      );
    });
  }

  /// The website's account screen, which also starts a guest.
  void _openWebSignUp(BuildContext context) {
    final navigator = Navigator.of(context);
    navigator.push(
      animatedPageRoute(
        SignupPage(
          auth: widget.auth,
          firestore: widget.firestore,
          googleSignInProvider: widget.googleSignInProvider,
          vibrationService: widget.vibrationService,
          mainPageBuilder: (context) => buildMainPage(context),
          onStartWithoutAccount: () {
            navigator.popUntil((route) => route.isFirst);
            unawaited(_startAsGuest());
          },
        ),
      ),
    );
  }

  Widget buildMainPage(BuildContext context) {
    return MainPage(
      auth: widget.auth,
      firestore: widget.firestore,
      messaging: widget.messaging,
      functions: widget.functions,
      vibrationService: widget.vibrationService,
      googleSignInProvider: widget.googleSignInProvider,
      readingStatusService: widget.readingStatusService,
      sendLikeNotification: widget.sendLikeNotification,
      deleteMessagingToken: widget.deleteMessagingToken,
      onNavigate: widget.onNavigate,
    );
  }
}

/// The top bar's check-in button, kept in step with today's reading.
class _TodayCheckInButton extends StatefulWidget {
  const _TodayCheckInButton({
    required this.uid,
    required this.service,
    required this.onPressed,
  });

  final String? uid;
  final ReadingStatusService service;
  final VoidCallback onPressed;

  @override
  State<_TodayCheckInButton> createState() => _TodayCheckInButtonState();
}

class _TodayCheckInButtonState extends State<_TodayCheckInButton> {
  DateTime? _day;
  Stream<Set<DateTime>>? _readDates;

  @override
  void didUpdateWidget(covariant _TodayCheckInButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) _day = null;
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final uid = widget.uid;
    if (today != _day) {
      _day = today;
      _readDates = uid == null
          ? null
          : widget.service.watchReadDatesForRange(uid, 1, referenceDate: today);
    }
    return StreamBuilder<Set<DateTime>>(
      stream: _readDates,
      builder: (context, snapshot) => CheckInCalendarButton(
        date: today,
        done: snapshot.data?.isNotEmpty ?? false,
        onPressed: widget.onPressed,
      ),
    );
  }
}
