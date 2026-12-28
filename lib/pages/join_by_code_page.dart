import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseException;
import 'package:firebase_auth/firebase_auth.dart' hide FirebaseException;
import 'package:flutter/material.dart';

import '../services/error_logger.dart';
import '../services/group_service.dart';
import '../services/join_code_service.dart';
import '../services/vibration_service.dart';
import '../widgets/common_styles.dart';
import '../widgets/community/empty_group_state.dart';
import '../widgets/community/web_page.dart';
import '../widgets/join_code_keys.dart';
import '../widgets/sub_header.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import 'main_page.dart';

/// Page to enter a 6-character group join code to preview and join a group.
class JoinByCodePage extends StatefulWidget {
  /// Service used to resolve codes and join the group.
  final GroupService groupService;

  /// Auth used for the joining reader.
  final FirebaseAuth auth;

  /// Haptics for interactions.
  final VibrationService vibrationService;

  /// Header title; "Enter a code" (translated) when null.
  final String? title;

  /// A code to resolve immediately on open (e.g. from an incoming deep link).
  final String? initialCode;

  /// Creates a [JoinByCodePage].
  JoinByCodePage({
    super.key,
    GroupService? groupService,
    FirebaseAuth? auth,
    VibrationService? vibrationService,
    this.initialCode,
    this.title,
  })  : groupService = groupService ?? GroupService(),
        auth = auth ?? FirebaseAuth.instance,
        vibrationService = vibrationService ?? const VibrationService();

  @override
  State<JoinByCodePage> createState() => _JoinByCodePageState();
}

class _JoinByCodePageState extends State<JoinByCodePage> {
  final TextEditingController _controller = TextEditingController();
  JoinCodeMatch? _match;
  String? _error;
  bool _lookingUp = false;
  bool _joining = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialCode;
    if (initial != null && initial.trim().isNotEmpty) {
      _controller.text = initial.trim();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _findCode();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _findCode() async {
    final uid = widget.auth.currentUser?.uid;
    if (uid == null) return;
    unawaited(widget.vibrationService.lightImpact());

    final raw = _controller.text;
    if (raw.trim().isEmpty) {
      setState(() {
        _match = null;
        _error = context.l10n.joinByCodeEmpty;
      });
      return;
    }

    final code =
        JoinCodeService.codeFromText(raw) ?? JoinCodeService.normalize(raw);
    if (code.length != JoinCodeService.codeLength) {
      setState(() {
        _match = null;
        _error = context.l10n.joinByCodeLength;
      });
      return;
    }

    setState(() {
      _lookingUp = true;
      _match = null;
      _error = null;
    });

    try {
      final match =
          await widget.groupService.joinCodeService.resolve(code, uid);
      if (!mounted) return;
      setState(() {
        _lookingUp = false;
        if (match == null) {
          _error = context.l10n.joinByCodeNotFound;
        } else {
          _match = match;
        }
      });
    } catch (e, st) {
      unawaited(ErrorLogger.log(e, st));
      if (!mounted) return;
      setState(() {
        _lookingUp = false;
        _error = context.l10n.joinByCodeError;
      });
    }
  }

  Future<void> _confirmJoin() async {
    final user = widget.auth.currentUser;
    final match = _match;
    if (user == null || match == null || match.isMember) return;
    unawaited(widget.vibrationService.lightImpact());

    setState(() => _joining = true);
    try {
      await widget.groupService.joinGroup(
        groupId: match.group.id,
        uid: user.uid,
        name: user.displayName ?? '',
        photoUrl: user.photoURL,
        joinCode: match.code,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.joinByCodeJoined(match.group.name)),
        ),
      );
      Navigator.of(context).maybePop();
    } catch (e, st) {
      unawaited(ErrorLogger.log(e, st));
      if (!mounted) return;
      setState(() => _joining = false);
      if (e is FirebaseException && e.code == 'permission-denied') {
        // The code was replaced after it was looked up.
        setState(() {
          _match = null;
          _error = context.l10n.joinByCodeNotFound;
        });
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.joinByCodeError)),
      );
    }
  }

  String _memberCountText(int count) =>
      context.l10n.communityMemberCount(count);

  /// The website's layout: the field and the group found in cards, with the
  /// other ways into a group beside them.
  Widget _buildWeb(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final match = _match;
    return WebSubPage(
      backLabel: l10n.communityTitle,
      title: widget.title ?? l10n.joinByCodeTitle,
      side: WebAside(
        title: l10n.webNoCode,
        rows: [
          WebLinkRow(
            title: l10n.communityFindGroup,
            detail: l10n.webFindGroupDetail,
            minHeight: 72,
            onTap: () => EmptyGroupState.openFindGroup(
              context,
              groupService: widget.groupService,
              auth: widget.auth,
              vibrationService: widget.vibrationService,
              replace: true,
            ),
          ),
          WebLinkRow(
            title: l10n.communityCreateGroup,
            detail: l10n.webCreateGroupDetail,
            minHeight: 72,
            onTap: () => EmptyGroupState.openCreateGroup(
              context,
              firestore: widget.groupService.firestore,
              auth: widget.auth,
              groupService: widget.groupService,
              vibrationService: widget.vibrationService,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildWebCodeCard(context),
          if (match != null) ...[
            const SizedBox(height: AppSpacing.gap16),
            KeyedSubtree(
              key: JoinCodeKeys.previewCard,
              child: WebCard(
                padding: const EdgeInsets.all(AppSpacing.gap24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        match.group.name,
                        style: theme.textTheme.titleLarge
                            ?.copyWith(fontSize: 28, height: 1.2),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.gap6),
                    Text(
                      _memberCountText(match.group.memberCount),
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.gap20),
                    if (match.isMember) ...[
                      Text(
                        l10n.joinByCodeAlreadyMember,
                        key: JoinCodeKeys.memberNote,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.gap16),
                      OutlinedButton(
                        style: WebButtons.outlined(context),
                        onPressed: () {
                          Navigator.of(context)
                              .popUntil((route) => route.isFirst);
                          MainPage.requestedTab.value = MainPage.circleTabIndex;
                        },
                        child: Text(l10n.webGoToCircle),
                      ),
                    ] else ...[
                      Text(l10n.webJoinSeenBy,
                          style: theme.textTheme.bodyLarge),
                      const SizedBox(height: AppSpacing.gap20),
                      FilledButton(
                        key: JoinCodeKeys.confirmButton,
                        style: WebButtons.filled(context),
                        onPressed: _joining ? null : _confirmJoin,
                        child: Text(l10n.joinByCodeJoin),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWebCodeCard(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final field = Semantics(
      label: l10n.webGroupCodeLabel,
      child: TextField(
        key: JoinCodeKeys.codeField,
        controller: _controller,
        textCapitalization: TextCapitalization.characters,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _findCode(),
        style: theme.textTheme.titleMedium
            ?.copyWith(fontSize: 26, letterSpacing: 4, height: 1.25),
        decoration: const InputDecoration(
          contentPadding: EdgeInsets.symmetric(
            horizontal: AppSpacing.gap20,
            vertical: AppSpacing.gap16,
          ),
        ),
      ),
    );
    final button = FilledButton(
      key: JoinCodeKeys.findButton,
      style: WebButtons.filled(context, height: 64),
      onPressed: _lookingUp ? null : _findCode,
      child: _lookingUp
          ? SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                // token-exempt: button submitting
                strokeWidth: 2,
                color: colorScheme.onPrimary,
              ),
            )
          : Text(l10n.joinByCodeFind),
    );
    return WebCard(
      padding: const EdgeInsets.all(AppSpacing.gap24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Text(
              l10n.webGroupCodeLabel,
              style: theme.textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: AppSpacing.gap4),
          Text(l10n.webGroupCodeNote, style: theme.textTheme.bodyMedium),
          const SizedBox(height: AppSpacing.gap12),
          if (Breakpoints.of(context) == ScreenSize.phone) ...[
            field,
            const SizedBox(height: AppSpacing.gap12),
            button,
          ] else
            Row(
              children: [
                Expanded(child: field),
                const SizedBox(width: AppSpacing.gap12),
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 140),
                  child: button,
                ),
              ],
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.gap12),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  _error!,
                  key: JoinCodeKeys.errorText,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontSize: 15,
                    color: colorScheme.error,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Breakpoints.web) return _buildWeb(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            SubHeader(
              title: widget.title ?? context.l10n.joinByCodeTitle,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: Container(
                decoration: CommonStyles.backgroundDecoration(colorScheme),
                child: SafeArea(
                  child: _buildForm(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.gap16),
      children: [
        TextField(
          key: JoinCodeKeys.codeField,
          controller: _controller,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _findCode(),
          decoration: InputDecoration(
            labelText: context.l10n.joinByCodeFieldLabel,
            hintText: context.l10n.joinByCodeFieldHint,
          ),
        ),
        const SizedBox(height: AppSpacing.gap16),
        FilledButton(
          key: JoinCodeKeys.findButton,
          onPressed: _lookingUp ? null : _findCode,
          child: _lookingUp
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    // token-exempt: button submitting
                    strokeWidth: 2,
                    color: colorScheme.onPrimary,
                  ),
                )
              : Text(context.l10n.joinByCodeFind),
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.gap12),
          Text(
            _error!,
            key: JoinCodeKeys.errorText,
            style: AppTextStyles.bodySmall(context).copyWith(
              color: colorScheme.error,
            ),
          ),
        ],
        if (_match != null) ...[
          const SizedBox(height: AppSpacing.gap24),
          KeyedSubtree(
            key: JoinCodeKeys.previewCard,
            child: CommonStyles.buildCard(
              context: context,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _match!.group.name,
                    style: AppTextStyles.title(context).copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.gap4),
                  Text(
                    _memberCountText(_match!.group.memberCount),
                    style: AppTextStyles.bodySmall(context).copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (_match!.isMember) ...[
                    const SizedBox(height: AppSpacing.gap12),
                    Text(
                      context.l10n.joinByCodeAlreadyMember,
                      key: JoinCodeKeys.memberNote,
                      style: AppTextStyles.bodySmall(context).copyWith(
                        color: colorScheme.primary,
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: AppSpacing.gap16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: JoinCodeKeys.confirmButton,
                        onPressed: _joining ? null : _confirmJoin,
                        child: Text(context.l10n.joinByCodeJoin),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
