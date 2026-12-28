import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:bible_read/l10n/l10n.dart';

import '../theme/app_theme.dart';
import '../theme/breakpoints.dart';
import 'community/web_page.dart';
import 'app_bottom_sheet.dart';
import 'focus_ring_ink_well.dart';

import '../services/app_check_service.dart';
import '../services/nudge_service.dart';
import '../services/vibration_service.dart';

/// Encouraging preset notes offered in the nudge sheet, in English. A nudge is
/// a soft tap on the shoulder — never a reminder of what someone missed.
///
/// The sheet shows [nudgePresets] — these, in the user's language.
const List<String> kNudgePresets = [
  'Thinking of you today — no pressure, just glad you’re in this with us.',
  'We saved you a seat at the table. Read along whenever you’re ready.',
  'Just a gentle wave hello. The Word keeps — and so do we.',
];

/// The preset notes from [kNudgePresets], translated by [l10n].
List<String> nudgePresets(AppLocalizations l10n) => [
      l10n.nudgePresetThinkingOfYou,
      l10n.nudgePresetSavedYouASeat,
      l10n.nudgePresetGentleWave,
    ];

/// A person a nudge can be sent to. Kept intentionally lightweight so it works
/// for Circle members anywhere in the app.
class NudgePerson {
  /// Display name of the person.
  final String name;

  /// Optional profile photo URL.
  final String? photoUrl;

  /// Creates a [NudgePerson].
  const NudgePerson({required this.name, this.photoUrl});

  /// The person's first name, used in warm confirmation copy.
  String get firstName => name.split(' ').first;
}

/// Opens the friendly nudge bottom sheet for [person]; a centred dialog on the
/// website's wider windows.
///
/// [onSend] performs the actual send (e.g. `nudgeService.nudgeMember`) and
/// returns the [NudgeResult]; the chosen [message] is the sender-side UX note.
Future<void> showNudgeSheet(
  BuildContext context, {
  required NudgePerson person,
  required Future<NudgeResult> Function(String message) onSend,
  VibrationService vibrationService = const VibrationService(),
}) {
  Widget build(BuildContext context) {
    final sheet = _NudgeSheet(
      person: person,
      onSend: onSend,
      vibrationService: vibrationService,
    );
    return Breakpoints.web ? WebControls(child: sheet) : sheet;
  }

  if (Breakpoints.web && Breakpoints.of(context) != ScreenSize.phone) {
    return showDialog<void>(
      context: context,
      barrierColor: AppColors.of(context).scrim,
      builder: (dialogContext) => Dialog(
        backgroundColor: Theme.of(dialogContext).colorScheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.rSheet),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: build(dialogContext),
        ),
      ),
    );
  }
  return showAppSheet<void>(context: context, builder: build);
}

class _NudgeSheet extends StatefulWidget {
  const _NudgeSheet({
    required this.person,
    required this.onSend,
    required this.vibrationService,
  });

  final NudgePerson person;
  final Future<NudgeResult> Function(String message) onSend;
  final VibrationService vibrationService;

  @override
  State<_NudgeSheet> createState() => _NudgeSheetState();
}

class _NudgeSheetState extends State<_NudgeSheet> {
  int _choice = 0;
  bool _sending = false;
  bool _sent = false;
  String? _error;

  String get _message => nudgePresets(context.l10n)[_choice];

  Future<void> _send() async {
    final message = _message;
    if (message.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    unawaited(widget.vibrationService.lightImpact());
    try {
      final result = await widget.onSend(message);
      if (!mounted) return;
      if (result == NudgeResult.alreadySent) {
        setState(() {
          _sending = false;
          _error = context.l10n.nudgeAlreadySent(widget.person.firstName);
        });
        return;
      }
      setState(() {
        _sending = false;
        _sent = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = e is AppCheckRefusedException
            ? context.l10n.appCheckErrorMessage
            : context.l10n.nudgeSendFailed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: !Breakpoints.web
          ? const EdgeInsets.fromLTRB(AppSpacing.gap20, AppSpacing.gap16,
              AppSpacing.gap20, AppSpacing.gap24)
          : Breakpoints.of(context) == ScreenSize.phone
              ? const EdgeInsets.fromLTRB(
                  AppSpacing.gap20, AppSpacing.gap16, AppSpacing.gap20, 28)
              : const EdgeInsets.all(AppSpacing.gap32),
      child: _sent
          ? _buildConfirmation(theme)
          : Breakpoints.web
              ? _buildWebComposer(theme)
              : _buildComposer(theme),
    );
  }

  /// The website's composer: a serif title with a close button, and the
  /// explanation under the send button.
  Widget _buildWebComposer(ThemeData theme) {
    final colorScheme = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      context.l10n.nudgeTitle(widget.person.firstName),
                      style: theme.textTheme.titleLarge
                          ?.copyWith(fontSize: 26, height: 1.2),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.gap4),
                  Text(
                    context.l10n.nudgeSubtitle,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.gap12),
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gap20),
        _buildPresets(theme),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.gap8),
          Semantics(
            liveRegion: true,
            child: Text(
              _error!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colorScheme.error,
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.gap12),
        FilledButton(
          style: WebButtons.filled(context),
          onPressed: _sending ? null : _send,
          child: Text(
            _sending ? context.l10n.nudgeSending : context.l10n.nudgeSend,
          ),
        ),
        const SizedBox(height: AppSpacing.gap16),
        Text(context.l10n.nudgeExplainer, style: theme.textTheme.bodyMedium),
      ],
    );
  }

  Widget _buildConfirmation(ThemeData theme) {
    final colorScheme = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (Breakpoints.web)
          _Avatar(person: widget.person, size: 64)
        else
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colorScheme.primaryContainer,
            ),
            child: Icon(
              Icons.waving_hand_outlined,
              size: 28,
              color: colorScheme.onPrimaryContainer,
            ),
          ),
        const SizedBox(height: AppSpacing.gap12),
        Text(
          context.l10n.nudgeSentTo(widget.person.firstName),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpacing.gap8),
        Text(
          context.l10n.nudgeSentBody,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.gap20),
        if (Breakpoints.web)
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: WebButtons.filled(context),
              onPressed: () => Navigator.of(context).pop(),
              child: Text(context.l10n.nudgeDone),
            ),
          )
        else
          SizedBox(
            height: 48,
            child: FilledButton.tonal(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(context.l10n.nudgeDone),
            ),
          ),
      ],
    );
  }

  Widget _buildComposer(ThemeData theme) {
    final colorScheme = theme.colorScheme;
    final canSend = _message.isNotEmpty && !_sending;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _Avatar(person: widget.person, size: 46),
            const SizedBox(width: AppSpacing.gap12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.nudgeTitle(widget.person.firstName),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    context.l10n.nudgeSubtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.gap16),
        Container(
          padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.gap12, vertical: AppSpacing.gap12),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(AppSpacing.rChip),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.favorite_outline,
                size: 16,
                color: colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.gap8),
              Expanded(
                child: Text(
                  context.l10n.nudgeExplainer,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.gap12),
        _buildPresets(theme),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.gap12),
          Text(
            _error!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.gap20),
        SizedBox(
          height: 50,
          child: FilledButton.icon(
            onPressed: canSend ? _send : null,
            icon: _sending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
// token-exempt: button submitting
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.waving_hand_outlined, size: 18),
            label: Text(
              _sending ? context.l10n.nudgeSending : context.l10n.nudgeSend,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPresets(ThemeData theme) {
    final presets = nudgePresets(context.l10n);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < presets.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.gap8),
            child: _PresetTile(
              text: presets[i],
              selected: _choice == i,
              onTap: () => setState(() => _choice = i),
            ),
          ),
      ],
    );
  }
}

class _PresetTile extends StatelessWidget {
  const _PresetTile({
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final VoidCallback onTap;

  /// The website's tile: a full-size radio row.
  Widget _buildWeb(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final radius = BorderRadius.circular(AppSpacing.rInset);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      child: Material(
        color: selected
            ? colorScheme.primaryContainer
            : colorScheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? colorScheme.primary : colors.border,
            width: 2,
          ),
        ),
        child: FocusRingInkWell(
          onTap: onTap,
          borderRadius: radius,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.gap16,
                vertical: AppSpacing.gap12,
              ),
              child: Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 22,
                    color: selected ? colorScheme.primary : colorScheme.outline,
                  ),
                  const SizedBox(width: AppSpacing.gap12),
                  Expanded(
                    child: Text(
                      text,
                      style: theme.textTheme.bodyLarge?.copyWith(fontSize: 16),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Breakpoints.web) return _buildWeb(context);
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.rInset),
      child: Container(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.gap12, vertical: AppSpacing.gap12),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.of(context).primarySoft
              : colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(AppSpacing.rInset),
          border: Border.all(
            color: selected
                ? AppColors.of(context).primaryLine
                : AppColors.of(context).border,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 20,
              color: selected ? colorScheme.primary : colorScheme.outline,
            ),
            const SizedBox(width: AppSpacing.gap12),
            Expanded(
              child: Text(
                text,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: selected
                          ? colorScheme.onSurface
                          : colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.person, required this.size});

  final NudgePerson person;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    // The website shows an initial, as its lists of people do.
    final Widget fallback = Breakpoints.web && person.name.isNotEmpty
        ? Center(
            child: Text(
              person.name[0].toUpperCase(),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
          )
        : Icon(Icons.person, color: colorScheme.onSurfaceVariant);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colorScheme.surfaceContainerHighest,
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: ClipOval(
        child: person.photoUrl != null
            ? CachedNetworkImage(
                imageUrl: person.photoUrl!,
                fit: BoxFit.cover,
                placeholder: (context, url) => const Icon(Icons.person),
                errorWidget: (context, url, error) => const Icon(Icons.person),
              )
            : fallback,
      ),
    );
  }
}
