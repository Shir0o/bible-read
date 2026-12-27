import 'package:cloud_firestore/cloud_firestore.dart';

import 'group_call_schedule.dart';
import 'group_plan_config.dart';

/// Represents a Bible reading group.
class Group {
  /// Document id of the group.
  final String id;

  /// Display name of the group.
  final String name;

  /// UID of the user who owns the group.
  final String ownerUid;

  /// Number of members currently in the group.
  final int memberCount;

  /// Whether the group is public and visible in search results.
  final bool isPublic;

  /// Persisted plan configuration. Null for groups created before
  /// `planConfig` was stored; callers should fall back to inference from the
  /// materialised schedule when absent.
  final GroupPlanDraft? planConfig;

  /// Weekly roster of callers for the Group's reading call, by weekday.
  final GroupCallSchedule callSchedule;

  /// Lifecycle fields (#776): an archived group is shelved for every member
  /// but keeps its schedule and history; a soft-deleted group sits in the
  /// Recently Deleted hub for 30 days before purge, restorable to the state
  /// recorded in [preDeleteState] ('active' or 'archived').
  final bool isArchived;
  final DateTime? archivedAt;
  final DateTime? deletedAt;
  final DateTime? deleteAfter;
  final String? preDeleteState;

  /// Creates a [Group].
  const Group({
    required this.id,
    required this.name,
    required this.ownerUid,
    this.memberCount = 0,
    this.isPublic = false,
    this.planConfig,
    this.callSchedule = GroupCallSchedule.empty,
    this.isArchived = false,
    this.archivedAt,
    this.deletedAt,
    this.deleteAfter,
    this.preDeleteState,
  });

  /// Reads a [Group] from a Firestore document.
  factory Group.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final configData = data['planConfig'];
    final planConfig = configData is Map<String, dynamic>
        ? GroupPlanDraft.fromMap(configData)
        : null;
    final callSchedule = GroupCallSchedule.fromMap(data['callSchedule']);
    return Group(
      id: doc.id,
      name: data['name'] as String? ?? '',
      ownerUid: data['ownerUid'] as String? ?? '',
      memberCount: (data['memberCount'] as num?)?.toInt() ?? 0,
      isPublic: data['isPublic'] as bool? ?? false,
      planConfig: planConfig,
      callSchedule: callSchedule,
      isArchived: data['isArchived'] as bool? ?? false,
      archivedAt: (data['archivedAt'] as Timestamp?)?.toDate(),
      deletedAt: (data['deletedAt'] as Timestamp?)?.toDate(),
      deleteAfter: (data['deleteAfter'] as Timestamp?)?.toDate(),
      preDeleteState: data['preDeleteState'] as String?,
    );
  }

  /// Serializes this group for Firestore.
  Map<String, dynamic> toFirestore() => {
        'name': name,
        'ownerUid': ownerUid,
        'memberCount': memberCount,
        'isPublic': isPublic,
        if (callSchedule.isNotEmpty) 'callSchedule': callSchedule.toMap(),
      };

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is Group &&
        other.id == id &&
        other.name == name &&
        other.ownerUid == ownerUid &&
        other.memberCount == memberCount &&
        other.isPublic == isPublic &&
        other.planConfig == planConfig &&
        other.callSchedule == callSchedule &&
        other.isArchived == isArchived &&
        other.deletedAt == deletedAt;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        name.hashCode ^
        ownerUid.hashCode ^
        memberCount.hashCode ^
        isPublic.hashCode ^
        planConfig.hashCode ^
        callSchedule.hashCode ^
        isArchived.hashCode ^
        deletedAt.hashCode;
  }
}
