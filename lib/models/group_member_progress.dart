/// Represents the daily reading progress for a group member.
class GroupMemberProgressData {
  /// Unique identifier for the member.
  final String uid;

  /// Display name for the member.
  final String name;

  /// Photo URL for the member (optional).
  final String? photoUrl;

  /// Completion value between 0 and 1 for the day.
  final double completion;

  /// Whether a Reschedule moved this mark here, so that the member has not
  /// shown up on the day itself.
  final bool movedHere;

  const GroupMemberProgressData({
    required this.uid,
    required this.name,
    this.photoUrl,
    required this.completion,
    this.movedHere = false,
  });
}
