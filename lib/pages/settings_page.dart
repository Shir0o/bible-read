import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';
import 'package:url_launcher/url_launcher.dart';

import '../widgets/skeleton.dart';
import '../widgets/skeleton_loader.dart';
import '../widgets/skeletons/list_rows_skeleton.dart';
import '../models/notification_preferences.dart';
import '../models/user_preferences.dart';
import '../app_version.dart';
import '../legal_links.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import '../services/account_deletion_service.dart';
import '../services/apple_sign_in_service.dart';
import '../services/error_logger.dart';
import '../services/locale_service.dart';
import '../services/notification_preferences_service.dart';
import '../services/private_user_data_service.dart';
import '../services/reminder_service.dart';
import '../services/user_preferences_service.dart';
import '../services/google_sign_in_factory.dart';
import '../services/vibration_service.dart';
import '../services/web_sign_in.dart';
import '../widgets/animated_action_button.dart';
import '../widgets/animated_page_route.dart';
import '../widgets/auth/apple_sign_in_button.dart';
import '../widgets/auth/web_auth.dart';
import '../widgets/common_styles.dart';
import '../widgets/guest_account_sheet.dart';
import '../widgets/sub_header.dart';
import '../widgets/vibration_button.dart';
import '../services/account_linking_service.dart';
import 'login_page.dart';
import 'main_page.dart';
import 'signup_page.dart';
import '../widgets/legal_consent_line.dart';

Future<void> _deleteFirebaseMessagingToken() async {
  if (kIsWeb || Firebase.apps.isEmpty) return;
  await FirebaseMessaging.instance.deleteToken();
}

class SettingsPage extends StatefulWidget {
  final GoogleSignInAccount? user;
  final GoogleSignIn Function() googleSignInProvider;
  final AppleSignInService appleSignInService;
  final AccountLinkingService accountLinkingService;
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final AccountDeletionService accountDeletionService;
  final UserPreferencesService? userPreferencesService;
  final NotificationPreferencesService? notificationPreferencesService;
  final VibrationService vibrationService;
  final Future<void> Function() deleteMessagingToken;
  final Widget Function(BuildContext)? mainPageBuilder;

  factory SettingsPage({
    Key? key,
    GoogleSignInAccount? user,
    GoogleSignIn Function()? googleSignInProvider,
    AppleSignInService? appleSignInService,
    AccountLinkingService? accountLinkingService,
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    AccountDeletionService? accountDeletionService,
    UserPreferencesService? userPreferencesService,
    NotificationPreferencesService? notificationPreferencesService,
    VibrationService? vibrationService,
    Future<void> Function()? deleteMessagingToken,
    Widget Function(BuildContext)? mainPageBuilder,
  }) {
    final authInstance = auth ?? FirebaseAuth.instance;
    final fs = firestore ?? FirebaseFirestore.instance;
    return SettingsPage._(
      key: key,
      user: user,
      googleSignInProvider: googleSignInProvider ?? createGoogleSignIn,
      appleSignInService: appleSignInService ??
          DefaultAppleSignInService(
            auth: authInstance,
            firestore: fs,
          ),
      accountLinkingService: accountLinkingService ??
          AccountLinkingService(
            auth: authInstance,
            firestore: fs,
          ),
      auth: authInstance,
      firestore: fs,
      accountDeletionService:
          accountDeletionService ?? AccountDeletionService(firestore: fs),
      userPreferencesService: userPreferencesService,
      notificationPreferencesService: notificationPreferencesService,
      vibrationService: vibrationService ?? const VibrationService(),
      deleteMessagingToken:
          deleteMessagingToken ?? _deleteFirebaseMessagingToken,
      mainPageBuilder: mainPageBuilder,
    );
  }

  const SettingsPage._({
    super.key,
    this.user,
    required this.googleSignInProvider,
    required this.appleSignInService,
    required this.accountLinkingService,
    required this.auth,
    required this.firestore,
    required this.accountDeletionService,
    this.userPreferencesService,
    this.notificationPreferencesService,
    required this.vibrationService,
    required this.deleteMessagingToken,
    this.mainPageBuilder,
  });

  @override
  State<SettingsPage> createState() => SettingsPageState();
}

class SettingsPageState extends State<SettingsPage> {
  bool _isSigningIn = false;
  bool _isSigningOut = false;

  late final UserPreferencesService _prefsService;
  late final NotificationPreferencesService _notifService;
  UserPreferences _prefs = const UserPreferences();
  NotificationPreferences _notifPrefs = NotificationPreferences();
  bool _reminderEnabled = false;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 7, minute: 0);
  bool _prefsLoading = true;
  StreamSubscription<UserPreferences>? _prefSub;

  @override
  void initState() {
    super.initState();
    _prefsService = widget.userPreferencesService ??
        UserPreferencesService(firestore: widget.firestore);
    _notifService = widget.notificationPreferencesService ??
        NotificationPreferencesService(firestore: widget.firestore);
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final uid = widget.auth.currentUser?.uid;
    if (uid == null) {
      if (mounted) {
        setState(() {
          _prefsLoading = false;
        });
      }
      return;
    }

    _prefSub?.cancel();
    _prefSub = _prefsService.streamPreferences(uid).listen(
      (prefs) {
        if (mounted) {
          setState(() {
            _prefs = prefs;
            _prefsLoading = false;
          });
        }
      },
      onError: (error, stackTrace) {
        ErrorLogger.log(error, stackTrace);
        if (mounted) {
          setState(() {
            _prefsLoading = false;
          });
        }
      },
    );

    try {
      final notifResults = await Future.wait([
        _notifService.fetchPreferences(uid),
        ReminderService().loadSettings(),
      ]);
      if (mounted) {
        setState(() {
          _notifPrefs = notifResults[0] as NotificationPreferences;
          final reminderSettings = notifResults[1] as Map<String, dynamic>;
          _reminderEnabled = reminderSettings['enabled'] as bool;
          _reminderTime = reminderSettings['time'] as TimeOfDay;
        });
      }
    } catch (e, st) {
      ErrorLogger.log(e, st);
    }
  }

  Future<void> _savePreferences(UserPreferences newPrefs) async {
    final uid = widget.auth.currentUser?.uid;
    if (uid == null) return;

    final oldPrefs = _prefs;
    setState(() {
      _prefs = newPrefs;
    });

    try {
      await _prefsService.updatePreferences(uid, newPrefs);
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (mounted) {
        setState(() {
          _prefs = oldPrefs;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.settingsUpdatePreferenceFailed)),
        );
      }
    }
  }

  Future<void> _updatePreference(bool value) async {
    // Setting the toggle manually also resolves the one-time prompt, so it
    // won't pop later when finishing a plan reading.
    await _savePreferences(
      _prefs.copyWith(
        autoMarkPlanRead: value,
        syncPromptAnswered: true,
      ),
    );
  }

  Future<void> _updateUsageMeasurement(bool value) async {
    await _savePreferences(_prefs.copyWith(usageMeasurementEnabled: value));
  }

  Future<void> _toggleNotifPref(NotificationType type, bool value) async {
    final uid = widget.auth.currentUser?.uid;
    if (uid == null) return;
    unawaited(widget.vibrationService.lightImpact());
    final prev = _notifPrefs[type];
    setState(() {
      _notifPrefs = NotificationPreferences(
        values: {..._notifPrefs.values, type: value},
      );
    });
    try {
      await _notifService.updatePreference(uid, type, value);
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (mounted) {
        setState(() {
          _notifPrefs = NotificationPreferences(
            values: {..._notifPrefs.values, type: prev},
          );
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.settingsUpdatePreferencesFailed)),
        );
      }
    }
  }

  Future<void> _toggleReminder(bool value) async {
    unawaited(widget.vibrationService.lightImpact());
    setState(() => _reminderEnabled = value);
    await ReminderService().saveSettings(value, _reminderTime);
  }

  Future<void> _pickReminderTime() async {
    final newTime = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
    );
    if (newTime != null) {
      setState(() => _reminderTime = newTime);
      await ReminderService().saveSettings(_reminderEnabled, newTime);
    }
  }

  @override
  void dispose() {
    _prefSub?.cancel();
    super.dispose();
  }

  Future<void> _handleSignIn() async {
    if (_isSigningIn) return;

    if (mounted) {
      setState(() {
        _isSigningIn = true;
      });
    }
    try {
      if (kIsWeb) {
        await signInWithGooglePopup(
          auth: widget.auth,
          firestore: widget.firestore,
        );
      } else {
        final GoogleSignIn googleSignIn = widget.googleSignInProvider();
        final GoogleSignInAccount account = await googleSignIn.authenticate();

        final GoogleSignInAuthentication auth = account.authentication;
        final credential = GoogleAuthProvider.credential(idToken: auth.idToken);

        final currentUser = widget.auth.currentUser;
        if (currentUser != null && currentUser.isAnonymous) {
          await widget.accountLinkingService.linkCredential(credential);
        } else {
          await widget.auth.signInWithCredential(credential);
        }
      }

      if (mounted) {
        final page = widget.mainPageBuilder?.call(context) ?? MainPage();
        Navigator.of(context, rootNavigator: true)
            .pushReplacement(animatedPageRoute(page));
      }
    } catch (error, st) {
      if (error is GoogleSignInException &&
          error.code == GoogleSignInExceptionCode.canceled) {
        // Android reports some setup errors, such as a missing signing
        // fingerprint, as a cancel, so record these too.
        ErrorLogger.log(error, st);
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(
              SnackBar(content: Text(context.l10n.authSelectionCancelled)));
        }
      } else {
        if (kDebugMode) {
          debugPrint('Sign in failed: $error');
        }
        ErrorLogger.log(error, st);
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(
              SnackBar(content: Text(context.l10n.accountSomethingWentWrong)));
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSigningIn = false;
        });
      }
    }
  }

  Future<void> _handleAppleSignIn() async {
    if (_isSigningIn) return;

    setState(() {
      _isSigningIn = true;
    });

    try {
      final appleCred = await widget.appleSignInService.getCredential();
      if (appleCred != null) {
        final currentUser = widget.auth.currentUser;
        if (currentUser != null && currentUser.isAnonymous) {
          await widget.accountLinkingService.linkCredential(appleCred);
        } else {
          await widget.auth.signInWithCredential(appleCred);
        }
      } else {
        final credential = await widget.appleSignInService.signIn();
        if (credential == null) {
          // Cancelled by user
          return;
        }
      }
      if (mounted) {
        final page = widget.mainPageBuilder?.call(context) ?? MainPage();
        Navigator.of(context, rootNavigator: true)
            .pushReplacement(animatedPageRoute(page));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(
            SnackBar(content: Text(context.l10n.accountSomethingWentWrong)));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSigningIn = false;
        });
      }
    }
  }

  Future<void> _handleSignOut() async {
    if (_isSigningOut) return;

    if (mounted) {
      setState(() {
        _isSigningOut = true;
      });
    }

    final uid = widget.auth.currentUser?.uid;
    if (uid != null) {
      try {
        await PrivateUserDataService(firestore: widget.firestore)
            .clearFcmToken(uid);
      } catch (error, st) {
        ErrorLogger.log(error, st);
      }
    }

    try {
      await widget.deleteMessagingToken();
    } catch (error, st) {
      ErrorLogger.log(error, st);
    }

    await clearSilentSignInFlag();
    // The web never starts the Google plugin, whose sign-out would then hang.
    if (!kIsWeb) {
      final googleSignIn = widget.googleSignInProvider();
      try {
        await googleSignIn.signOut();
        await googleSignIn.disconnect();
      } catch (error, st) {
        if (kDebugMode) {
          debugPrint('Google sign out failed: $error');
        }
        ErrorLogger.log(error, st);
      }
    }

    try {
      await widget.auth.signOut();
    } catch (error, st) {
      if (kDebugMode) {
        debugPrint('Firebase sign out failed: $error');
      }
      ErrorLogger.log(error, st);
    }

    try {
      await widget.accountDeletionService.clearOfflineCache();
    } catch (error, st) {
      ErrorLogger.log(error, st);
    }

    if (mounted) {
      setState(() {
        _isSigningOut = false;
      });
      final page = widget.mainPageBuilder?.call(context) ?? MainPage();
      Navigator.of(context, rootNavigator: true)
          .pushReplacement(animatedPageRoute(page));
    }
  }

  /// A guest on the website deletes their reading; there is no account to name.
  bool get _webGuest =>
      Breakpoints.web && widget.auth.currentUser?.isAnonymous == true;

  Future<void> _confirmDeleteAccount() async {
    final guest = _webGuest;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          guest
              ? context.l10n.webDeleteReadingTitle
              : context.l10n.settingsDeleteDialogTitle,
        ),
        content: Text(
          guest
              ? context.l10n.webDeleteReadingBody
              : context.l10n.settingsDeleteDialogBody,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.l10n.accountCancel),
          ),
          FilledButton(
            style: AppButtonStyles.destructiveFilled(context),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              guest
                  ? context.l10n.webDeleteReadingConfirm
                  : context.l10n.settingsDelete,
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await _handleDeleteAccount();
    }
  }

  Future<void> _launchLegalUrl(String url) async {
    try {
      await launchUrl(Uri.parse(url));
    } catch (e, st) {
      ErrorLogger.log(e, st);
    }
  }

  Future<void> _handleDeleteAccount() async {
    final user = widget.auth.currentUser;
    if (user == null) return;
    final uid = user.uid;

    try {
      // 1. Clean up all server-side personal Firestore data.
      await widget.accountDeletionService.deleteUserData(uid);

      // 2. Delete Firebase Auth user.
      await user.delete();

      // 3. Clear local preferences/reminders and the offline Firestore cache.
      await widget.accountDeletionService.clearLocalState();

      // 4. Sign out from Google if connected.
      await clearSilentSignInFlag();
      if (!kIsWeb) {
        final googleSignIn = widget.googleSignInProvider();
        try {
          await googleSignIn.signOut();
          await googleSignIn.disconnect();
        } catch (_) {}
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.settingsAccountDeleted)),
        );
        final page = widget.mainPageBuilder?.call(context) ?? MainPage();
        Navigator.of(context, rootNavigator: true)
            .pushReplacement(animatedPageRoute(page));
      }
    } on FirebaseAuthException catch (e, st) {
      ErrorLogger.log(e, st);
      if (mounted) {
        if (e.code == 'requires-recent-login') {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.l10n.settingsDeleteRequiresRecentLogin),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.message ?? context.l10n.settingsDeleteFailed),
            ),
          );
        }
      }
    } catch (e, st) {
      ErrorLogger.log(e, st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.settingsDeleteFailed)),
        );
      }
    }
  }

  Widget _rowDivider(ColorScheme colorScheme) {
    // Edge to edge on the website.
    final inset = Breakpoints.web ? 0.0 : AppSpacing.hPadding;
    return Divider(
      height: 1,
      indent: inset,
      endIndent: inset,
      color: colorScheme.outlineVariant,
    );
  }

  Widget _appSettingsCard(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final web = Breakpoints.web;
    return CommonStyles.buildBorderedCard(
      context: context,
      child: Column(
        children: [
          SkeletonLoader(
            loading: _prefsLoading,
            skeleton: const ListRowsSkeleton(
              count: 2,
              showAvatar: false,
            ),
            child: Column(
              children: [
                SwitchListTile(
                  title: Text(context.l10n.settingsAutoMarkTitle),
                  subtitle: Text(context.l10n.settingsAutoMarkBody),
                  value: _prefs.autoMarkPlanRead,
                  onChanged: _updatePreference,
                  // The website keeps Material's white thumb.
                  activeThumbColor: web ? null : colorScheme.primary,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.hPadding,
                    vertical: AppSpacing.gap4,
                  ),
                ),
                _rowDivider(colorScheme),
                SwitchListTile(
                  title: Text(
                    context.l10n.settingsUsageMeasurementTitle,
                  ),
                  subtitle: Text(
                    context.l10n.settingsUsageMeasurementBody,
                  ),
                  value: _prefs.usageMeasurementEnabled,
                  onChanged: _updateUsageMeasurement,
                  // The website keeps Material's white thumb.
                  activeThumbColor: web ? null : colorScheme.primary,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.hPadding,
                    vertical: AppSpacing.gap4,
                  ),
                ),
              ],
            ),
          ),
          if (web) ...[
            _rowDivider(colorScheme),
            _languageRow(context),
          ],
        ],
      ),
    );
  }

  Widget _notificationsCard(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final web = Breakpoints.web;
    return CommonStyles.buildBorderedCard(
      context: context,
      child: Column(
        children: [
          if (!web) ...[
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.hPadding,
              ),
              title: Text(context.l10n.settingsDailyReminder),
              subtitle: Text(
                _reminderEnabled
                    ? context.l10n.settingsReminderAt(
                        _reminderTime.format(context),
                      )
                    : context.l10n.settingsReminderOff,
              ),
              value: _reminderEnabled,
              onChanged: _toggleReminder,
            ),
            if (_reminderEnabled) ...[
              _rowDivider(colorScheme),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.hPadding,
                ),
                title: Text(context.l10n.settingsTime),
                trailing: Text(
                  _reminderTime.format(context),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                onTap: _pickReminderTime,
              ),
            ],
            _rowDivider(colorScheme),
          ],
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.hPadding,
            ),
            title: Text(context.l10n.settingsAmens),
            subtitle: web ? Text(context.l10n.webAmensBody) : null,
            value: _notifPrefs[NotificationType.amen],
            onChanged: (v) => _toggleNotifPref(NotificationType.amen, v),
          ),
          _rowDivider(colorScheme),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.hPadding,
            ),
            title: Text(context.l10n.settingsNudges),
            subtitle: web ? Text(context.l10n.webNudgesBody) : null,
            value: _notifPrefs[NotificationType.nudge],
            onChanged: (v) => _toggleNotifPref(NotificationType.nudge, v),
          ),
          _rowDivider(colorScheme),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.hPadding,
            ),
            title: Text(context.l10n.settingsCallerReminders),
            subtitle: web ? Text(context.l10n.webCallerBody) : null,
            value: _notifPrefs[NotificationType.callerReminder],
            onChanged: (v) =>
                _toggleNotifPref(NotificationType.callerReminder, v),
          ),
          _rowDivider(colorScheme),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.hPadding,
            ),
            title: Text(context.l10n.settingsCatchUpReminders),
            value: _notifPrefs[NotificationType.catchUpReminder],
            onChanged: (v) =>
                _toggleNotifPref(NotificationType.catchUpReminder, v),
          ),
        ],
      ),
    );
  }

  Widget _privacyCard(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final web = Breakpoints.web;
    return CommonStyles.buildBorderedCard(
      context: context,
      child: Column(
        children: [
          ListTile(
            leading: web ? null : const Icon(Icons.privacy_tip_outlined),
            title: Text(context.l10n.signupPrivacyPolicy),
            subtitle: Text(context.l10n.settingsPrivacySubtitle),
            trailing: const Icon(Icons.chevron_right),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.hPadding,
            ),
            onTap: () => _launchLegalUrl(LegalLinks.privacy),
          ),
          _rowDivider(colorScheme),
          ListTile(
            leading: web ? null : const Icon(Icons.description_outlined),
            title: Text(context.l10n.signupTermsOfService),
            subtitle: Text(context.l10n.settingsTermsSubtitle),
            trailing: const Icon(Icons.chevron_right),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.hPadding,
            ),
            onTap: () => _launchLegalUrl(LegalLinks.terms),
          ),
          _rowDivider(colorScheme),
          ListTile(
            leading: web ? null : const Icon(Icons.rule_folder_outlined),
            title: Text(context.l10n.settingsPrivacyChoices),
            subtitle: Text(context.l10n.settingsPrivacyChoicesSubtitle),
            trailing: const Icon(Icons.chevron_right),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.hPadding,
            ),
            onTap: () => _launchLegalUrl(LegalLinks.deleteAccount),
          ),
          _rowDivider(colorScheme),
          ListTile(
            leading: web ? null : const Icon(Icons.help_outline),
            title: Text(context.l10n.settingsSupport),
            subtitle: Text(context.l10n.settingsSupportSubtitle),
            trailing: const Icon(Icons.chevron_right),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.hPadding,
            ),
            onTap: () => _launchLegalUrl(LegalLinks.support),
          ),
        ],
      ),
    );
  }

  Widget _accountCard(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final web = Breakpoints.web;
    return CommonStyles.buildBorderedCard(
      context: context,
      child: ListTile(
        leading: web
            ? null
            : Icon(
                Icons.delete_forever_outlined,
                color: colorScheme.error,
              ),
        title: Text(
          _webGuest
              ? context.l10n.webDeleteReading
              : context.l10n.settingsDeleteAccount,
          style: TextStyle(color: colorScheme.error),
        ),
        subtitle: Text(
          _webGuest
              ? context.l10n.webDeleteReadingSubtitle
              : context.l10n.settingsDeleteAccountSubtitle,
        ),
        trailing: const Icon(Icons.chevron_right),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.hPadding,
        ),
        onTap: () {
          unawaited(widget.vibrationService.lightImpact());
          _confirmDeleteAccount();
        },
      ),
    );
  }

  /// The website's language choice: the browser's, or one of the app's two.
  Widget _languageRow(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ValueListenableBuilder<Locale?>(
      valueListenable: LocaleService.locale,
      builder: (context, chosen, _) {
        Widget choice(String label, Locale? locale) {
          final selected = chosen?.languageCode == locale?.languageCode;
          return Semantics(
            selected: selected,
            child: OutlinedButton(
              style: webButtonStyle(
                context,
                foreground: colors.primary,
                height: 44,
              ).copyWith(
                backgroundColor: WidgetStatePropertyAll(
                  selected
                      ? AppColors.of(context).primarySoft
                      : colors.surfaceContainerLowest,
                ),
              ),
              onPressed: () => unawaited(LocaleService.set(locale)),
              child: Text(label),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.hPadding,
            vertical: AppSpacing.gap12,
          ),
          child: SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.gap16,
              runSpacing: AppSpacing.gap8,
              children: [
                Text(
                  context.l10n.webLanguage,
                  style: theme.textTheme.titleMedium,
                ),
                Wrap(
                  spacing: AppSpacing.gap6,
                  runSpacing: AppSpacing.gap6,
                  children: [
                    choice(context.l10n.webLanguageBrowser, null),
                    choice(
                      context.l10n.webLanguageEnglish,
                      const Locale('en'),
                    ),
                    choice(
                      context.l10n.webLanguageSpanish,
                      const Locale('es'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Opens a full-page account screen, then shows who is signed in now.
  Future<void> _openFullPage(Widget page) async {
    await Navigator.of(context, rootNavigator: true)
        .push(animatedPageRoute(page));
    if (mounted) setState(() {});
  }

  /// The website's invitation to a guest to keep their reading.
  Widget _webGuestCard(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final phone = Breakpoints.of(context) == ScreenSize.phone;

    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.l10n.settingsGuestSession,
          style: theme.textTheme.titleSmall
              ?.copyWith(color: colors.onPrimaryContainer),
        ),
        const SizedBox(height: AppSpacing.gap6),
        Semantics(
          header: true,
          child: Text(
            context.l10n.settingsBackUpTitle,
            style: theme.textTheme.headlineSmall?.copyWith(fontSize: 26),
          ),
        ),
        const SizedBox(height: AppSpacing.gap8),
        Text(context.l10n.settingsBackUpBody, style: theme.textTheme.bodyLarge),
      ],
    );
    final buttons = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        WebSubmitButton(
          label: context.l10n.welcomeCreateAccount,
          onPressed: () => unawaited(
            _openFullPage(
              SignupPage(
                auth: widget.auth,
                firestore: widget.firestore,
                googleSignInProvider: widget.googleSignInProvider,
                appleSignInService: widget.appleSignInService,
                vibrationService: widget.vibrationService,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.gap12),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            style: webButtonStyle(context, foreground: colors.primary),
            onPressed: () => unawaited(
              _openFullPage(
                LoginPage(
                  auth: widget.auth,
                  firestore: widget.firestore,
                  googleSignInProvider: widget.googleSignInProvider,
                  appleSignInService: widget.appleSignInService,
                  vibrationService: widget.vibrationService,
                ),
              ),
            ),
            child: Text(context.l10n.authSelectionLogIn),
          ),
        ),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(AppSpacing.gap24),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(AppSpacing.rCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (phone) ...[
            words,
            const SizedBox(height: AppSpacing.gap16),
            buttons,
          ] else
            Row(
              children: [
                Expanded(child: words),
                const SizedBox(width: AppSpacing.gap24),
                SizedBox(width: 220, child: buttons),
              ],
            ),
          const SizedBox(height: AppSpacing.gap16),
          const LegalConsentLine(textAlign: TextAlign.start),
        ],
      ),
    );
  }

  /// The website's account row: who is signed in, and signing out.
  Widget _webProfileCard(
    BuildContext context, {
    required String name,
    required String email,
    required String? photoUrl,
  }) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return CommonStyles.buildBorderedCard(
      context: context,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.gap20),
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.gap16,
            runSpacing: AppSpacing.gap16,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: CircleAvatar(
                      radius: 28,
                      backgroundColor: colors.surfaceContainerHighest,
                      foregroundImage: photoUrl == null || photoUrl.isEmpty
                          ? null
                          : CachedNetworkImageProvider(photoUrl),
                      child: Text(
                        name.isEmpty ? '?' : name[0].toUpperCase(),
                        style:
                            theme.textTheme.titleMedium?.copyWith(fontSize: 22),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.gap16),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          name,
                          style: theme.textTheme.titleLarge
                              ?.copyWith(fontSize: 22),
                        ),
                        if (email.isNotEmpty)
                          Text(email, style: theme.textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
              OutlinedButton(
                style: webButtonStyle(context, foreground: colors.primary),
                onPressed:
                    _isSigningOut ? null : () => unawaited(_handleSignOut()),
                child: _isSigningOut
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(
                          // token-exempt: button submitting
                          strokeWidth: 2,
                        ),
                      )
                    : Text(context.l10n.settingsSignOut),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The website's layout: two columns of cards on a laptop, one below.
  Widget _buildWeb(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final screen = Breakpoints.of(context);
    final user = widget.auth.currentUser;
    final guest = user?.isAnonymous == true;

    Widget section(String title, Widget card) => Padding(
          padding: const EdgeInsets.only(top: 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 15,
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.gap12),
              card,
            ],
          ),
        );

    final first = [
      section(context.l10n.settingsAppSection, _appSettingsCard(context)),
      // A guest has no notifications to choose between in a browser.
      if (!guest)
        section(
          context.l10n.settingsNotificationsSection,
          _notificationsCard(context),
        ),
    ];
    final second = [
      section(context.l10n.settingsPrivacySection, _privacyCard(context)),
      section(
        context.l10n.settingsAccountSection,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _accountCard(context),
            if (guest)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.gap12),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    style: webLinkStyle(context),
                    onPressed: _isSigningOut
                        ? null
                        : () => unawaited(_handleSignOut()),
                    child: Text(context.l10n.settingsSignOut),
                  ),
                ),
              ),
          ],
        ),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: PageWidth(
            child: ListTileTheme(
              data: ListTileTheme.of(context).copyWith(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.hPadding,
                  vertical: AppSpacing.gap4,
                ),
                minTileHeight: 68,
                titleTextStyle: theme.textTheme.titleMedium,
                subtitleTextStyle: theme.textTheme.bodyMedium,
                iconColor: colors.primary,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (Navigator.of(context).canPop())
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        style: webLinkStyle(context, color: colors.primary),
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.chevron_left),
                        label: Text(context.l10n.subHeaderBackTooltip),
                      ),
                    ),
                  Semantics(
                    header: true,
                    child: Text(
                      context.l10n.appMenuSettings,
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontSize: switch (screen) {
                          ScreenSize.phone => 28,
                          ScreenSize.tablet => 34,
                          ScreenSize.laptop => 42,
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.gap24),
                  if (guest)
                    _webGuestCard(context)
                  else
                    _webProfileCard(
                      context,
                      name: widget.user?.displayName ??
                          user?.displayName ??
                          context.l10n.settingsNoName,
                      email: widget.user?.email ?? user?.email ?? '',
                      photoUrl: widget.user?.photoUrl ?? user?.photoURL,
                    ),
                  if (screen == ScreenSize.laptop)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: first,
                          ),
                        ),
                        const SizedBox(width: 48),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: second,
                          ),
                        ),
                      ],
                    )
                  else ...[
                    ...first,
                    ...second,
                  ],
                  const SizedBox(height: AppSpacing.gap24),
                  Text(
                    'Bible Read · v$appVersion',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Serif section title matching the redesigned design system.
  Widget _sectionTitle(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
            letterSpacing: -0.2,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final googleUser = widget.user;
    final firebaseUser = widget.auth.currentUser;
    final colorScheme = Theme.of(context).colorScheme;
    if (Breakpoints.web && (firebaseUser != null || googleUser != null)) {
      return _buildWeb(context);
    }

    Widget body;
    if (firebaseUser == null && googleUser == null) {
      body = Padding(
        padding: const EdgeInsets.all(AppSpacing.gap24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LegalConsentLine(),
            const SizedBox(height: AppSpacing.gap16),
            if (widget.appleSignInService.isSupported) ...[
              AppleSignInButton(
                service: widget.appleSignInService,
                onPressed: _handleAppleSignIn,
                height: 48,
                cornerRadius: 12,
              ),
              const SizedBox(height: AppSpacing.gap8),
            ],
            AnimatedActionButton(
              onPressed: _handleSignIn,
              isLoading: _isSigningIn,
              child: Text(context.l10n.signupSignInWithGoogle),
            ),
            const SizedBox(height: AppSpacing.gap8),
            VibrationButton(
              vibrationService: widget.vibrationService,
              onPressed: () {
                Navigator.of(context, rootNavigator: true)
                    .push(animatedPageRoute(LoginPage(auth: widget.auth)));
              },
              child: Text(context.l10n.settingsEmailSignIn),
            ),
            const SizedBox(height: AppSpacing.gap8),
            VibrationButton(
              vibrationService: widget.vibrationService,
              onPressed: () {
                Navigator.of(context, rootNavigator: true).push(
                  animatedPageRoute(
                    SignupPage(auth: widget.auth, firestore: widget.firestore),
                  ),
                );
              },
              child: Text(context.l10n.settingsEmailSignUp),
            ),
          ],
        ),
      );
    } else {
      final isAnonymous = firebaseUser?.isAnonymous == true;
      final displayName = googleUser?.displayName ??
          (isAnonymous
              ? context.l10n.settingsGuestReader
              : (firebaseUser?.displayName ?? context.l10n.settingsNoName));
      final email = googleUser?.email ?? firebaseUser?.email ?? '';
      final photoUrl = googleUser?.photoUrl;

      body = Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.hPadding,
          vertical: AppSpacing.gap24,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Sanctuary guest account callout
            if (isAnonymous) ...[
              CommonStyles.buildBorderedCard(
                context: context,
                child: Container(
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(AppSpacing.rCard),
                    border: Border.all(
                      color: colorScheme.primary.withValues(alpha: 0.25),
                      width: 1,
                    ),
                  ),
                  padding: const EdgeInsets.all(AppSpacing.gap20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.gap8),
                            decoration: BoxDecoration(
                              color:
                                  colorScheme.primary.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.cloud_upload_outlined,
                              color: colorScheme.primary,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.gap12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  context.l10n.settingsBackUpTitle,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(
                                        fontFamily: AppTheme.fontSerif,
                                        fontWeight: FontWeight.w500,
                                      ),
                                ),
                                const SizedBox(height: AppSpacing.gap2),
                                Text(
                                  context.l10n.settingsGuestSession,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                        letterSpacing: 0.5,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.gap12),
                      Text(
                        context.l10n.settingsBackUpBody,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              height: 1.45,
                            ),
                      ),
                      const SizedBox(height: AppSpacing.gap16),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                          onPressed: () {
                            unawaited(widget.vibrationService.lightImpact());
                            showGuestAccountSheet(
                              context,
                              auth: widget.auth,
                              firestore: widget.firestore,
                              accountLinkingService:
                                  widget.accountLinkingService,
                              googleSignInProvider: widget.googleSignInProvider,
                              appleSignInService: widget.appleSignInService,
                              vibrationService: widget.vibrationService,
                            );
                          },
                          child: Text(context.l10n.settingsLinkAccount),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.gap24),
            ],

            // Profile / account card
            CommonStyles.buildBorderedCard(
              context: context,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.hPadding,
                  vertical: AppSpacing.gap24,
                ),
                child: Column(
                  children: [
                    if (photoUrl != null && photoUrl.isNotEmpty)
                      Hero(
                        tag: 'profile-avatar',
                        child: CachedNetworkImage(
                          imageUrl: photoUrl,
                          imageBuilder: (context, imageProvider) =>
                              CircleAvatar(
                            backgroundImage: imageProvider,
                            radius: 40,
                          ),
                          placeholder: (context, url) => const Skeleton(
                            width: 80,
                            height: 80,
                            shape: CircleBorder(),
                          ),
                          errorWidget: (context, url, error) =>
                              const CircleAvatar(
                            radius: 40,
                            child: Icon(Icons.person),
                          ),
                        ),
                      )
                    else
                      const CircleAvatar(
                        radius: 40,
                        child: Icon(Icons.person, size: 40),
                      ),
                    const SizedBox(height: AppSpacing.gap12),
                    Text(
                      displayName,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            letterSpacing: -0.2,
                          ),
                    ),
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.gap2),
                      Text(
                        email,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.gap20),
                    // Secondary weight: signing out is not the page's main
                    // action, so it does not get the filled primary style.
                    OutlinedButton.icon(
                      onPressed: _isSigningOut
                          ? null
                          : () {
                              unawaited(widget.vibrationService.lightImpact());
                              unawaited(_handleSignOut());
                            },
                      icon: _isSigningOut
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
// token-exempt: button submitting
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.logout, size: 18),
                      label: Text(context.l10n.settingsSignOut),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.gap24),

            // App settings
            _sectionTitle(context, context.l10n.settingsAppSection),
            const SizedBox(height: AppSpacing.gap12),
            _appSettingsCard(context),
            const SizedBox(height: AppSpacing.gap24),

            // Notifications
            _sectionTitle(context, context.l10n.settingsNotificationsSection),
            const SizedBox(height: AppSpacing.gap12),
            _notificationsCard(context),
            const SizedBox(height: AppSpacing.gap24),

            // Privacy, terms and support
            _sectionTitle(context, context.l10n.settingsPrivacySection),
            const SizedBox(height: AppSpacing.gap12),
            _privacyCard(context),
            const SizedBox(height: AppSpacing.gap24),

            // Account / Danger zone
            _sectionTitle(context, context.l10n.settingsAccountSection),
            const SizedBox(height: AppSpacing.gap12),
            _accountCard(context),
            const SizedBox(height: AppSpacing.gap20),
            Text(
              'Bible Read · v$appVersion',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: colorScheme.outline),
            ),
            const SizedBox(height: AppSpacing.gap24),
          ],
        ),
      );
    }

    return Scaffold(
      body: Container(
        decoration: CommonStyles.backgroundDecoration(colorScheme),
        child: SafeArea(
          child: Column(
            children: [
              SubHeader(
                title: context.l10n.appMenuSettings,
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Expanded(
                child: Center(child: SingleChildScrollView(child: body)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
