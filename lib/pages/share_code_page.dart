import 'dart:async';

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

  /// Creates a [ShareCodePage].
  const ShareCodePage({
    super.key,
    required this.group,
    required this.groupService,
    this.vibrationService = const VibrationService(),
    this.onDone,
  });

  @override
  State<ShareCodePage> createState() => _ShareCodePageState();
}

class _ShareCodePageState extends State<ShareCodePage> {
  String? _code;
  String? _error;
  bool _loading = true;
  bool _regenerating = false;

  @override
  void initState() {
    super.initState();
    _loadCode();
  }

  Future<void> _loadCode() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final code = await widget.groupService.joinCodeService
          .ensureGroupCode(widget.group.id);
      if (!mounted) return;
      setState(() {
        _code = code;
        _loading = false;
      });
    } catch (e, st) {
      unawaited(ErrorLogger.log(e, st));
      if (!mounted) return;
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

  Future<void> _shareCode() async {
    final code = _code;
    if (code == null) return;
    unawaited(widget.vibrationService.lightImpact());
    final link = JoinCodeService.shareLink(code);
    await SharePlus.instance.share(ShareParams(
      text: context.l10n.shareCodeShareText(widget.group.name, link),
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

    setState(() => _regenerating = true);
    try {
      final code =
          await widget.groupService.joinCodeService.regenerate(widget.group.id);
      if (!mounted) return;
      setState(() {
        _code = code;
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

  @override
  Widget build(BuildContext context) {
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
