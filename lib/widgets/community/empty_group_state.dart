import 'package:cloud_firestore/cloud_firestore.dart';
import '../common_styles.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../skeleton_loader.dart';
import '../skeletons/list_rows_skeleton.dart';
import '../../l10n/bible_books.dart';
import '../../l10n/l10n.dart';
import '../../models/group.dart';
import '../../pages/create_plan_page.dart';
import '../../pages/join_by_code_page.dart';
import '../../services/group_service.dart';
import '../../services/vibration_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/breakpoints.dart';
import 'web_page.dart';
import '../app_bottom_sheet.dart';
import '../find_group_card.dart';
import '../focus_ring_ink_well.dart';
import '../nav_glyphs.dart';

/// The empty state for Circle when the reader has no active groups.
///
/// Follows `design/circle-path-second-pass/Main.dc.html`:
/// - Card on surfaceContainerLowest / #FFFDFA with 22px rounded corners and border.
/// - 64x64 circle icon tinted with primary color (10% opacity) containing [CircleGlyph].
/// - "No one here yet" serif title.
/// - "Your Circle is your Friends and everyone you share a group with."
/// - Three clear action paths:
///   1. "Have a code?" -> [JoinByCodePage]
///   2. "Find a group" -> Browse public groups sheet
///   3. "Create a group" -> [CreatePlanPage]
class EmptyGroupState extends StatelessWidget {
  final FirebaseAuth? auth;
  final FirebaseFirestore? firestore;
  final GroupService? groupService;
  final VibrationService? vibrationService;

  const EmptyGroupState({
    super.key,
    this.auth,
    this.firestore,
    this.groupService,
    this.vibrationService,
  });

  GroupService get _groupService => groupService ?? GroupService();
  FirebaseAuth get _auth => auth ?? FirebaseAuth.instance;
  FirebaseFirestore get _firestore => firestore ?? FirebaseFirestore.instance;
  VibrationService get _vibrationService =>
      vibrationService ?? const VibrationService();

  void _onHaveCode(BuildContext context) => openHaveCode(
        context,
        groupService: _groupService,
        auth: _auth,
        vibrationService: _vibrationService,
      );

  void _onFindGroup(BuildContext context) => openFindGroup(
        context,
        groupService: _groupService,
        auth: _auth,
        vibrationService: _vibrationService,
      );

  void _onCreateGroup(BuildContext context) => openCreateGroup(
        context,
        firestore: _firestore,
        auth: _auth,
        groupService: _groupService,
        vibrationService: _vibrationService,
      );

  /// Opens the combined add side (ADR-0012 V4). Shared with Circle's Invite
  /// sheet. [replace] takes the place of the current page, so that going back
  /// from one of the website's sibling pages returns to Circle.
  static void openHaveCode(
    BuildContext context, {
    required GroupService groupService,
    required FirebaseAuth auth,
    required VibrationService vibrationService,
    bool replace = false,
  }) {
    vibrationService.lightImpact();
    _open(
      context,
      JoinByCodePage(
        groupService: groupService,
        auth: auth,
        vibrationService: vibrationService,
      ),
      replace: replace,
    );
  }

  static void _open(
    BuildContext context,
    Widget page, {
    required bool replace,
  }) {
    final navigator = Navigator.of(context);
    final route = MaterialPageRoute<void>(builder: (_) => page);
    if (replace) {
      navigator.pushReplacement(route);
    } else {
      navigator.push(route);
    }
  }

  /// Opens the public-group browse sheet, a page on the website. Shared with
  /// Circle's Invite sheet.
  static void openFindGroup(
    BuildContext context, {
    required GroupService groupService,
    required FirebaseAuth auth,
    required VibrationService vibrationService,
    bool replace = false,
  }) {
    vibrationService.lightImpact();
    if (Breakpoints.web) {
      _open(
        context,
        _FindGroupSheetContent(
          groupService: groupService,
          auth: auth,
          vibrationService: vibrationService,
        ),
        replace: replace,
      );
      return;
    }
    showAppSheet(
      context: context,
      fullHeight: true,
      builder: (sheetContext) => _FindGroupSheetContent(
        groupService: groupService,
        auth: auth,
        vibrationService: vibrationService,
      ),
    );
  }

  /// Opens [CreatePlanPage] on "With a group". Shared with Circle's Invite
  /// sheet.
  static void openCreateGroup(
    BuildContext context, {
    required FirebaseFirestore firestore,
    required FirebaseAuth auth,
    required GroupService groupService,
    required VibrationService vibrationService,
  }) {
    vibrationService.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CreatePlanPage(
          firestore: firestore,
          auth: auth,
          vibrationService: vibrationService,
          groupService: groupService,
          initialAudience: PlanAudience.group,
        ),
      ),
    );
  }

  /// The website's empty Circle: what a Circle is, then the three ways in as
  /// cards, side by side on a laptop.
  Widget _buildWeb(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;
    final size = Breakpoints.of(context);
    final (heroPadding, titleSize, gap) = switch (size) {
      ScreenSize.phone => (
          const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
          30.0,
          14.0,
        ),
      ScreenSize.tablet => (const EdgeInsets.all(40), 40.0, 16.0),
      ScreenSize.laptop => (const EdgeInsets.all(56), 48.0, 24.0),
    };
    final cards = [
      _WayIn(
        icon: Icons.vpn_key_outlined,
        title: l10n.communityHaveCode,
        detail: l10n.webEmptyCodeDetail,
        onTap: () => _onHaveCode(context),
      ),
      _WayIn(
        icon: Icons.search_rounded,
        title: l10n.communityFindGroup,
        detail: l10n.emptyGroupFindSubtitle,
        onTap: () => _onFindGroup(context),
      ),
      _WayIn(
        icon: Icons.add_rounded,
        title: l10n.communityCreateGroup,
        detail: l10n.webEmptyCreateDetail,
        onTap: () => _onCreateGroup(context),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: heroPadding,
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(AppSpacing.rCard),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.emptyGroupTitle,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontSize: titleSize,
                    height: 1.15,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.gap12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Text(
                  l10n.webEmptyCircleBody,
                  style: theme.textTheme.bodyLarge?.copyWith(fontSize: 16),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: size == ScreenSize.laptop ? 24 : 16),
        if (size == ScreenSize.laptop)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, card) in cards.indexed) ...[
                  if (i > 0) SizedBox(width: gap),
                  Expanded(child: card),
                ],
              ],
            ),
          )
        else
          for (final (i, card) in cards.indexed) ...[
            if (i > 0) SizedBox(height: gap),
            card,
          ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (Breakpoints.web) return _buildWeb(context);
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = AppColors.of(context);

    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(AppSpacing.rCard),
        border: Border.all(color: appColors.border, width: 1),
      ),
      padding: const EdgeInsets.fromLTRB(AppSpacing.gap24, AppSpacing.gap32,
          AppSpacing.gap24, AppSpacing.gap24),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: CircleGlyph(
              color: colorScheme.primary,
              size: 32,
            ),
          ),
          const SizedBox(height: AppSpacing.gap20),
          Text(
            context.l10n.emptyGroupTitle,
            style: Theme.of(context).textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.gap8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 250),
            child: Text(
              context.l10n.emptyGroupBody,
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.gap24),
          SizedBox(
            width: double.infinity,
            height: AppSpacing.buttonHeight,
            child: FilledButton(
              onPressed: () => _onHaveCode(context),
              child: Text(context.l10n.communityHaveCode),
            ),
          ),
          const SizedBox(height: AppSpacing.gap8),
          SizedBox(
            width: double.infinity,
            height: AppSpacing.buttonHeight,
            child: OutlinedButton(
              onPressed: () => _onFindGroup(context),
              child: Text(context.l10n.communityFindGroup),
            ),
          ),
          const SizedBox(height: AppSpacing.gap8),
          ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: double.infinity,
              minHeight: AppSpacing.buttonHeight,
            ),
            child: TextButton(
              onPressed: () => _onCreateGroup(context),
              style: AppButtonStyles.mutedText(context),
              child: Text(context.l10n.communityCreateGroup),
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the website's cards into a group.
class _WayIn extends StatelessWidget {
  const _WayIn({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      child: WebCard(
        child: FocusRingInkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppSpacing.rCard),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.gap24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.of(context).primarySoft,
                    borderRadius: BorderRadius.circular(AppSpacing.rChip),
                  ),
                  child: Icon(
                    icon,
                    size: AppSpacing.iconMd,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(height: AppSpacing.gap16),
                Text(
                  title,
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontSize: 22, height: 1.25),
                ),
                const SizedBox(height: AppSpacing.gap6),
                Text(
                  detail,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FindGroupSheetContent extends StatefulWidget {
  final GroupService groupService;
  final FirebaseAuth auth;
  final VibrationService vibrationService;

  const _FindGroupSheetContent({
    required this.groupService,
    required this.auth,
    required this.vibrationService,
  });

  @override
  State<_FindGroupSheetContent> createState() => _FindGroupSheetContentState();
}

class _FindGroupSheetContentState extends State<_FindGroupSheetContent> {
  GroupService get groupService => widget.groupService;
  FirebaseAuth get auth => widget.auth;
  VibrationService get vibrationService => widget.vibrationService;

  /// What the website's search field holds.
  String _query = '';

  @override
  Widget build(BuildContext context) {
    if (Breakpoints.web) return _buildWebPage(context);
    final colorScheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.gap20, vertical: AppSpacing.gap12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.communityFindGroup,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.gap4),
          Text(
            context.l10n.emptyGroupFindSubtitle,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: AppSpacing.gap16),
          Expanded(
            child: StreamBuilder<List<Group>>(
              stream: groupService.allGroups(),
              builder: (context, snapshot) {
                final waiting =
                    snapshot.connectionState == ConnectionState.waiting;
                return SkeletonLoader(
                  loading: waiting,
                  skeleton: const ListRowsSkeleton(),
                  child: waiting
                      ? const SizedBox.shrink()
                      : _buildGroups(context, snapshot.data ?? []),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _readingSummary(BuildContext context, Group group) {
    final l10n = context.l10n;
    final books = group.planConfig?.books ?? const <String>[];
    if (books.isEmpty) return l10n.communityReadingPlanDefault;
    final first = context.bibleRef(books.first);
    if (books.length == 1) return l10n.communityReadingBook(first);
    return l10n.communityReadingBookMore(first, books.length - 1);
  }

  Widget _buildGroups(BuildContext context, List<Group> allGroups) {
    final colorScheme = Theme.of(context).colorScheme;
    final groups = allGroups.where((g) => g.isPublic).toList();

    if (groups.isEmpty) {
      return Center(
        child: Text(
          context.l10n.emptyGroupNoPublic,
          style: TextStyle(color: colorScheme.onSurfaceVariant),
        ),
      );
    }

    return ListView.builder(
      itemCount: groups.length,
      itemBuilder: (context, index) {
        final group = groups[index];
        return FindGroupCard(
          group: group,
          readingSummary: _readingSummary(context, group),
          onTap: () => _join(context, group),
        );
      },
    );
  }

  Future<void> _join(BuildContext context, Group group) async {
    vibrationService.lightImpact();
    final user = auth.currentUser;
    if (user == null) return;
    await groupService.joinGroup(
      groupId: group.id,
      uid: user.uid,
      name: user.displayName ?? '',
      photoUrl: user.photoURL,
      isPublic: group.isPublic,
    );
    if (context.mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.joinByCodeJoined(group.name))),
      );
    }
  }

  /// The website's page: a search field over a grid of public groups.
  Widget _buildWebPage(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return WebSubPage(
      backLabel: l10n.communityTitle,
      title: l10n.communityFindGroup,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.webFindGroupIntro,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontSize: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.gap16),
                TextField(
                  key: const Key('find-group-search'),
                  textInputAction: TextInputAction.search,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: l10n.webFindGroupSearch,
                    prefixIcon: const Icon(Icons.search),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.gap24),
          SizedBox(
            width: double.infinity,
            child: StreamBuilder<List<Group>>(
              stream: groupService.allGroups(),
              builder: (context, snapshot) {
                final waiting =
                    snapshot.connectionState == ConnectionState.waiting;
                return SkeletonLoader(
                  loading: waiting,
                  skeleton: const ListRowsSkeleton(),
                  child: waiting
                      ? const SizedBox.shrink()
                      : _buildWebGrid(context, snapshot.data ?? []),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpacing.gap24),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.gap4,
            children: [
              Text(
                l10n.webHaveCodeInstead,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              TextButton(
                style: WebButtons.link(horizontal: AppSpacing.gap8),
                onPressed: () => EmptyGroupState.openHaveCode(
                  context,
                  groupService: groupService,
                  auth: auth,
                  vibrationService: vibrationService,
                  replace: true,
                ),
                child: Text(l10n.joinByCodeTitle),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWebGrid(BuildContext context, List<Group> allGroups) {
    final theme = Theme.of(context);
    final query = _query.trim().toLowerCase();
    final public = allGroups.where((g) => g.isPublic).toList();
    final groups =
        public.where((g) => g.name.toLowerCase().contains(query)).toList();

    if (groups.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.gap24),
        child: Text(
          public.isEmpty
              ? context.l10n.emptyGroupNoPublic
              : context.l10n.webFindGroupNoMatch,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final (columns, gap) = switch (Breakpoints.of(context)) {
      ScreenSize.phone => (1, 14.0),
      ScreenSize.tablet => (2, 16.0),
      ScreenSize.laptop => (3, 20.0),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var start = 0; start < groups.length; start += columns) ...[
          if (start > 0) SizedBox(height: gap),
          // Cards in a row share the height of the tallest one.
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < columns; i++) ...[
                  if (i > 0) SizedBox(width: gap),
                  Expanded(
                    child: start + i < groups.length
                        ? _webGroupCard(context, groups[start + i])
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _webGroupCard(BuildContext context, Group group) {
    final theme = Theme.of(context);
    final dim = theme.textTheme.bodyLarge?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return WebCard(
      padding: const EdgeInsets.all(AppSpacing.gap24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              group.name,
              style: theme.textTheme.titleLarge
                  ?.copyWith(fontSize: 22, height: 1.25),
            ),
          ),
          const SizedBox(height: AppSpacing.gap6),
          Text(_readingSummary(context, group), style: dim),
          const SizedBox(height: AppSpacing.gap2),
          Text(
            context.l10n.communityMemberCount(group.memberCount),
            style: theme.textTheme.bodyMedium,
          ),
          const Spacer(),
          const SizedBox(height: AppSpacing.gap16),
          OutlinedButton(
            key: ValueKey('join_${group.id}'),
            style: WebButtons.outlined(context),
            onPressed: () => _join(context, group),
            child: Text(context.l10n.joinByCodeJoin),
          ),
        ],
      ),
    );
  }
}
