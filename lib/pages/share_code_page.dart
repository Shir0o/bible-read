import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../widgets/skeleton.dart';
import '../widgets/skeleton_loader.dart';
import '../models/group.dart';
import '../services/error_logger.dart';
import '../services/group_service.dart';
import '../services/join_code_service.dart';
import '../services/vibration_service.dart';
import '../widgets/common_styles.dart';
import '../widgets/sub_header.dart';
import '../widgets/join_code_keys.dart';
import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import '../widgets/community/web_page.dart';

/// Shows the group's join code so any member can share it, and offers
/// regeneration for a code that has been shared too widely.
class ShareCodePage extends StatefulWidget {
  /// The group whose code is shared.
  final Group group;

  /// Service used to read and rotate the code.
  final GroupService groupService;

  /// Haptics for interactions.
  final VibrationService vibrationService;

  /// Optional callback invoked when finishing the share step.
  final VoidCallback? onDone;

  /// The website's choice of groups to share; [group] is picked first.
  final List<Group> groups;

  /// The website's second column.
  final WidgetBuilder? side;

  /// Names the page the website's back link returns to; Circle when null.
  final String? backLabel;

  /// Creates a [ShareCodePage].
  const ShareCodePage({
    super.key,
    required this.group,
    required this.groupService,
    this.vibrationService = const VibrationService(),
    this.onDone,
    this.groups = const [],
    this.side,
    this.backLabel,
  });

  @override
  State<ShareCodePage> createState() => _ShareCodePageState();
}

class _ShareCodePageState extends State<ShareCodePage> {
  String? _code;
  String? _error;
  bool _loading = true;
  bool _regenerating = false;
  late Group _group = widget.group;

  @override
  void initState() {
    super.initState();
    _loadCode();
  }

  void _pickGroup(Group group) {
    if (group.id == _group.id) return;
    unawaited(widget.vibrationService.lightImpact());
    _group = group;
    _loadCode();
  }

  Future<void> _loadCode() async {
    final groupId = _group.id;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final code =
          await widget.groupService.joinCodeService.ensureGroupCode(groupId);
      if (!mounted || groupId != _group.id) return;
      setState(() {
        _code = code;
        _loading = false;
      });
    } catch (e, st) {
      unawaited(ErrorLogger.log(e, st));
      if (!mounted || groupId != _group.id) return;
      setState(() {
        _error = context.l10n.shareCodeLoadError;
        _loading = false;
      });
    }
  }

  Future<void> _copyCode() async {
    final code = _code;
    if (code == null) return;
    unawaited(widget.vibrationService.lightImpact());
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.shareCodeCopied)),
    );
  }

  Future<void> _copyLink() async {
    final code = _code;
    if (code == null) return;
    unawaited(widget.vibrationService.lightImpact());
    await Clipboard.setData(
      ClipboardData(text: JoinCodeService.shareLink(code)),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.webInviteLinkCopied)),
    );
  }

  Future<void> _shareCode() async {
    final code = _code;
    if (code == null) return;
    unawaited(widget.vibrationService.lightImpact());
    final link = JoinCodeService.shareLink(code);
    await SharePlus.instance.share(ShareParams(
      text: context.l10n.shareCodeShareText(_group.name, link),
    ));
  }

  Future<void> _regenerate() async {
    unawaited(widget.vibrationService.lightImpact());
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.shareCodeRegenerateTitle),
        content: Text(context.l10n.shareCodeRegenerateBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.l10n.shareCodeCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.l10n.shareCodeRegenerateConfirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final groupId = _group.id;
    setState(() => _regenerating = true);
    try {
      final code =
          await widget.groupService.joinCodeService.regenerate(groupId);
      if (!mounted) return;
      setState(() {
        // Another group may have been picked meanwhile.
        if (groupId == _group.id) _code = code;
        _regenerating = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.shareCodeRegenerated),
        ),
      );
    } catch (e, st) {
      unawaited(ErrorLogger.log(e, st));
      if (!mounted) return;
      setState(() => _regenerating = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.shareCodeRegenerateFailed)),
      );
    }
  }

  /// The website's layout: a card with the code as letter tiles.
  Widget _buildWeb(BuildContext context) {
    final l10n = context.l10n;
    final onDone = widget.onDone;
    final side = widget.side;
    return WebSubPage(
      backLabel: onDone == null
          ? widget.backLabel ?? l10n.communityTitle
          : l10n.subHeaderBackTooltip,
      onBack: onDone,
      title: onDone == null ? l10n.communityBringPeopleIn : l10n.shareCodeTitle,
      side: side == null ? null : Builder(builder: side),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.groups.length > 1) ...[
            Wrap(
              spacing: AppSpacing.gap8,
              runSpacing: AppSpacing.gap8,
              children: [
                for (final group in widget.groups)
                  WebChip(
                    label: group.name,
                    selected: group.id == _group.id,
                    fontSize: 15,
                    onTap: () => _pickGroup(group),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.gap16),
          ],
          SkeletonLoader(
            loading: _loading,
            skeleton: const Skeleton(width: double.infinity, height: 360),
            child: _loading ? const SizedBox.shrink() : _buildWebCode(context),
          ),
        ],
      ),
    );
  }

  Widget _buildWebCode(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final error = _error;
    if (error != null) {
      return WebCard(
        padding: const EdgeInsets.all(AppSpacing.gap24),
        child: Column(
          children: [
            Text(
              error,
              style: theme.textTheme.bodyLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.gap12),
            TextButton(
              onPressed: _loadCode,
              child: Text(l10n.shareCodeTryAgain),
            ),
          ],
        ),
      );
    }

    final code = _code!;
    final phone = Breakpoints.of(context) == ScreenSize.phone;
    final onPanel = colorScheme.onPrimary;
    final copyLink = FilledButton(
      key: JoinCodeKeys.shareButton,
      style: WebButtons.filled(context).copyWith(
        // Warm paper, to stand out from the card.
        backgroundColor: WidgetStatePropertyAll(
          Color.alphaBlend(
            AppColors.of(context).accentSoft,
            colorScheme.surfaceContainerLowest,
          ),
        ),
        foregroundColor: WidgetStatePropertyAll(colorScheme.onSurface),
      ),
      onPressed: _copyLink,
      child: Text(l10n.webCopyInviteLink, textAlign: TextAlign.center),
    );
    final copyCode = OutlinedButton(
      key: JoinCodeKeys.copyButton,
      style: WebButtons.onPrimary(context),
      onPressed: _copyCode,
      child: Text(l10n.shareCodeCopy, textAlign: TextAlign.center),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: phone
              ? const EdgeInsets.symmetric(
                  horizontal: AppSpacing.gap20,
                  vertical: AppSpacing.gap24,
                )
              : const EdgeInsets.all(AppSpacing.gap40),
          decoration: BoxDecoration(
            color: colorScheme.primary,
            borderRadius: BorderRadius.circular(AppSpacing.rSheet),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  _group.name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: 28,
                    height: 1.2,
                    color: onPanel,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.gap6),
              Text(
                l10n.webInviteAnyone,
                style: theme.textTheme.bodyLarge
                    ?.copyWith(fontSize: 16, color: onPanel),
              ),
              const SizedBox(height: AppSpacing.gap24),
              _CodeTiles(
                key: JoinCodeKeys.codeText,
                code: code,
                phone: phone,
              ),
              const SizedBox(height: AppSpacing.gap32),
              if (phone) ...[
                copyLink,
                const SizedBox(height: AppSpacing.gap8),
                copyCode,
              ] else
                Row(
                  children: [
                    Expanded(child: copyLink),
                    const SizedBox(width: AppSpacing.gap12),
                    Expanded(child: copyCode),
                  ],
                ),
              const SizedBox(height: AppSpacing.gap16),
              SelectableText(
                JoinCodeService.shareLink(code).replaceFirst('https://', ''),
                style: theme.textTheme.bodyMedium?.copyWith(color: onPanel),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.gap12),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: JoinCodeKeys.regenerateButton,
            style: WebButtons.link(horizontal: AppSpacing.gap4),
            onPressed: _regenerating ? null : _regenerate,
            child: Text(l10n.webNewCode),
          ),
        ),
        if (widget.onDone != null) ...[
          const SizedBox(height: AppSpacing.gap16),
          FilledButton(
            style: WebButtons.filled(context),
            onPressed: widget.onDone,
            child: Text(l10n.shareCodeDone),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Breakpoints.web) return _buildWeb(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            SubHeader(
              title: context.l10n.shareCodeTitle,
              onBack: () {
                if (widget.onDone != null) {
                  widget.onDone!();
                } else {
                  Navigator.of(context).maybePop();
                }
              },
            ),
            Expanded(
              child: Container(
                decoration: CommonStyles.backgroundDecoration(colorScheme),
                child: SafeArea(
                  child: _buildBody(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    return SkeletonLoader(
      loading: _loading,
      skeleton: const _JoinCodeSkeleton(),
      child: _loading ? const SizedBox.shrink() : _buildLoadedBody(context),
    );
  }

  Widget _buildLoadedBody(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _error!,
              style: AppTextStyles.body(context).copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.gap12),
            TextButton(
              onPressed: _loadCode,
              child: Text(context.l10n.shareCodeTryAgain),
            ),
          ],
        ),
      );
    }

    final code = _code!;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.gap16),
      children: [
        CommonStyles.buildCard(
          context: context,
          child: Padding(
            padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.gap24, horizontal: AppSpacing.gap16),
            child: Column(
              children: [
                Text(
                  context.l10n.shareCodeLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.2,
                    color: colorScheme.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.gap16),
                Text(
                  code,
                  key: JoinCodeKeys.codeText,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: 8,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: AppSpacing.gap16),
                Text(
                  context.l10n.shareCodeHint(widget.group.name),
                  style: AppTextStyles.bodySmall(context).copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.gap24),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton.icon(
                      key: JoinCodeKeys.shareButton,
                      onPressed: _shareCode,
                      icon: const Icon(Icons.ios_share_rounded, size: 18),
                      label: Text(context.l10n.shareCodeShareLink),
                    ),
                    const SizedBox(height: AppSpacing.gap8),
                    OutlinedButton.icon(
                      key: JoinCodeKeys.copyButton,
                      onPressed: _copyCode,
                      icon: const Icon(Icons.copy, size: 18),
                      label: Text(context.l10n.shareCodeCopy),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.gap24),
        OutlinedButton.icon(
          key: JoinCodeKeys.regenerateButton,
          onPressed: _regenerating ? null : _regenerate,
          icon: _regenerating
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    // token-exempt: button submitting
                    strokeWidth: 2,
                  ),
                )
              : const Icon(Icons.refresh, size: 18),
          label: Text(context.l10n.shareCodeRegenerate),
        ),
        const SizedBox(height: AppSpacing.gap8),
        Text(
          context.l10n.shareCodeOldStops,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
          textAlign: TextAlign.center,
        ),
        if (widget.onDone != null) ...[
          const SizedBox(height: AppSpacing.gap24),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              onPressed: widget.onDone,
              child: Text(context.l10n.shareCodeDone),
            ),
          ),
        ],
      ],
    );
  }
}

/// The join code as one slightly turned paper tile per letter.
class _CodeTiles extends StatelessWidget {
  const _CodeTiles({super.key, required this.code, required this.phone});

  final String code;
  final bool phone;

  static const _turns = [-2.0, 1.5, -1.0, 2.0, -1.5, 1.0];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Semantics(
      label: context.l10n.webCodeSemantics(code.split('').join(' ')),
      excludeSemantics: true,
      child: Row(
        children: [
          for (var i = 0; i < code.length; i++) ...[
            if (i > 0) SizedBox(width: phone ? 6 : 12),
            Expanded(
              child: Transform.rotate(
                angle: _turns[i % _turns.length] * math.pi / 180,
                child: Container(
                  height: phone ? 60 : 108,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(AppSpacing.rSmall),
                    boxShadow: [
                      BoxShadow(
                        color: colorScheme.shadow.withValues(alpha: 0.28),
                        offset: const Offset(0, 8),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  // The letters shrink rather than break out of a narrow tile.
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      code[i],
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: phone ? 30 : 56,
                        height: 1,
                        color: colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Placeholder shaped like the join-code card.
class _JoinCodeSkeleton extends StatelessWidget {
  const _JoinCodeSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(AppSpacing.gap16),
      children: [
        CommonStyles.buildCard(
          context: context,
          child: const Padding(
            padding: EdgeInsets.symmetric(
                vertical: AppSpacing.gap24, horizontal: AppSpacing.gap16),
            child: Column(
              children: [
                Skeleton(width: 120, height: 12),
                SizedBox(height: AppSpacing.gap16),
                Skeleton(width: 200, height: 32),
                SizedBox(height: AppSpacing.gap16),
                Skeleton(width: double.infinity, height: 12),
                SizedBox(height: AppSpacing.gap24),
                Skeleton(width: double.infinity, height: 40),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
