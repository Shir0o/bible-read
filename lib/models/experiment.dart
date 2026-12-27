/// A remote switch for one experiment, stored at `experiments/{id}` in
/// Firestore so it can be turned on and off without an app release.
class Experiment {
  /// Experiment identifier matching the switch document id.
  final String id;

  /// Whether the experiment is on. Only a strict `true` in the switch
  /// document turns it on; anything missing or malformed is off.
  final bool enabled;

  /// First day of the experiment (`YYYY-MM-DD`), recorded so results can be
  /// compared with the baseline.
  final DateTime? startDate;

  /// Last day of the experiment (`YYYY-MM-DD`), or null while it is running.
  final DateTime? endDate;

  const Experiment({
    required this.id,
    this.enabled = false,
    this.startDate,
    this.endDate,
  });

  /// Reads a switch from Firestore data. Missing or malformed data resolves
  /// to an off switch.
  factory Experiment.fromFirestore(String id, Map<String, dynamic>? data) {
    return Experiment(
      id: id,
      enabled: data?['enabled'] == true,
      startDate: _parseDate(data?['startDate']),
      endDate: _parseDate(data?['endDate']),
    );
  }
}

final RegExp _datePattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

DateTime? _parseDate(Object? value) {
  if (value is! String) return null;
  final match = _datePattern.firstMatch(value.trim());
  if (match == null) return null;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final date = DateTime.utc(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return null;
  return date;
}
