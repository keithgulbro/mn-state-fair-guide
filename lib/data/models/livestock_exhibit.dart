/// An animal exhibit on the fairgrounds — cattle, horses, sheep, etc. —
/// with breed listings, judging schedule, and kid-friendly fun facts.
///
/// Sourced from `assets/data/livestock.json`. One exhibit can live inside
/// a building (`buildingId`) which lets the building sheet surface a
/// "what's happening here" section.
class LivestockExhibit {
  const LivestockExhibit({
    required this.id,
    required this.animalType,
    required this.buildingId,
    required this.description,
    this.breeds = const [],
    this.judgingSchedule = const [],
    this.funFacts = const [],
  });

  final String id;

  /// `cattle` | `horse` | `sheep` | `swine` | `poultry` | `rabbit` |
  /// `goat` | `llama` | `newborn` | `pets` | `horse-breeds`
  final String animalType;
  final String buildingId;
  final String description;
  final List<String> breeds;
  final List<JudgingEntry> judgingSchedule;
  final List<String> funFacts;

  factory LivestockExhibit.fromJson(Map<String, dynamic> j) {
    return LivestockExhibit(
      id: j['id'] as String,
      animalType: (j['animal_type'] as String?) ?? '',
      buildingId: (j['building_id'] as String?) ?? '',
      description: (j['description'] as String?) ?? '',
      breeds: (j['breeds'] as List?)?.cast<String>() ?? const [],
      judgingSchedule: ((j['judging_schedule'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(JudgingEntry.fromJson)
          .toList(growable: false),
      funFacts: (j['fun_facts'] as List?)?.cast<String>() ?? const [],
    );
  }
}

/// One judging block within an exhibit — a named competition that runs
/// across one or more days (e.g. "4-H Beef & Dairy Cattle Show" Aug 27-30).
class JudgingEntry {
  const JudgingEntry({
    required this.eventName,
    this.dates = const [],
  });

  final String eventName;
  final List<DateTime> dates;

  factory JudgingEntry.fromJson(Map<String, dynamic> j) {
    final raw = (j['dates'] as List?) ?? const [];
    final parsed = <DateTime>[];
    for (final d in raw) {
      if (d is String) {
        try {
          parsed.add(DateTime.parse(d));
        } catch (_) {
          // Skip malformed dates rather than crashing the whole exhibit.
        }
      }
    }
    return JudgingEntry(
      eventName: (j['event'] as String?) ?? '',
      dates: parsed,
    );
  }
}
