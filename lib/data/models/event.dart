import 'package:latlong2/latlong.dart';

import 'lat_lng_point.dart';

/// A scheduled event: a concert, parade, animal judging, contest, demo,
/// or "special day" (Seniors Day, Military Appreciation Day, etc).
class FairEvent {
  const FairEvent({
    required this.id,
    required this.name,
    required this.category,
    required this.start,
    required this.end,
    required this.description,
    this.buildingId,
    this.location,
    this.locationDescription,
    this.ticketed = false,
    this.ticketUrl,
    this.priceRange,
    this.imageUrl,
    this.tags = const [],
    this.sensoryTags = const [],
    this.recurrence,
    this.recurrenceEnd,
  });

  final String id;
  final String name;

  /// `concert` | `parade` | `competition` | `judging` | `demo` | `contest`
  /// | `special_day` | `kids` | `food` | `livestock` | `agriculture`
  final String category;
  final DateTime start;
  final DateTime end;
  final String description;
  final String? buildingId;
  final LatLng? location;
  final String? locationDescription;
  final bool ticketed;
  final String? ticketUrl;
  final String? priceRange;
  final String? imageUrl;
  final List<String> tags;

  /// Sensory-load preview, surfaced on event rows so noise-sensitive,
  /// strobe-sensitive, or crowd-averse fairgoers can skip an event before
  /// committing. Canonical values:
  ///
  ///   * `noise`  — sustained loud audio (concerts, the parade)
  ///   * `strobe` — flashing or rapidly-changing lights
  ///   * `crowd`  — high crowd density expected
  ///   * `smoke`  — fog / haze / smoke machines
  ///   * `pyro`   — pyrotechnics, fireworks, on-stage flames
  ///
  /// Unknown values are tolerated by the UI (rendered as-is, lowercased)
  /// so future tags can roll out without an app update.
  final List<String> sensoryTags;

  /// Recurrence rule. Currently only `daily` is supported — a single record
  /// that repeats at the same time every day through [recurrenceEnd]
  /// (inclusive). Null for one-off events.
  final String? recurrence;

  /// Last calendar date a `daily` recurrence runs (inclusive). Null for
  /// one-off events.
  final DateTime? recurrenceEnd;

  Duration get duration => end.difference(start);

  bool occursOn(DateTime day) {
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    // Daily-recurring events repeat at the same time every day from their
    // start date through recurrenceEnd (inclusive), not just on the seed day.
    if (recurrence == 'daily' && recurrenceEnd != null) {
      final firstDay = DateTime(start.year, start.month, start.day);
      final lastDay = DateTime(
          recurrenceEnd!.year, recurrenceEnd!.month, recurrenceEnd!.day);
      return !dayStart.isBefore(firstDay) && !dayStart.isAfter(lastDay);
    }
    return start.isBefore(dayEnd) && end.isAfter(dayStart);
  }

  bool isLiveAt(DateTime when) =>
      !when.isBefore(start) && when.isBefore(end);

  factory FairEvent.fromJson(Map<String, dynamic> j) {
    final start = _parseDateTime(j, 'start', 'start_time');
    final end = _parseDateTime(j, 'end', 'end_time', fallback: start);
    final tickStr = (j['free_or_ticketed'] as String?)?.toLowerCase();
    return FairEvent(
      id: j['id'] as String,
      name: j['name'] as String,
      category: (j['category'] as String?) ?? 'other',
      start: start,
      end: end,
      description: (j['description'] as String?) ?? '',
      buildingId: (j['building_id'] ?? j['location_building_id']) as String?,
      location: latLngFromJson(j['location']),
      locationDescription: j['location_description'] as String?,
      ticketed: (j['ticketed'] as bool?) ??
          (tickStr == 'ticketed' || tickStr == 'paid'),
      ticketUrl: j['ticket_url'] as String?,
      priceRange: j['ticket_price_range'] as String?,
      imageUrl: j['image_url'] as String?,
      tags: (j['tags'] as List?)?.cast<String>() ?? const [],
      sensoryTags: (j['sensory_tags'] as List?)?.cast<String>() ?? const [],
      recurrence: j['recurrence'] as String?,
      recurrenceEnd: _parseDateOnly(j['recurrence_end'] as String?),
    );
  }

  static DateTime? _parseDateOnly(String? s) {
    if (s == null) return null;
    try {
      return DateTime.parse(s);
    } catch (_) {
      return null;
    }
  }

  /// Parses either a full ISO `start`/`end` value or, falling back, the
  /// `date` + `start_time`/`end_time` (HH:mm) pair used by the scraper.
  static DateTime _parseDateTime(
    Map<String, dynamic> j,
    String isoKey,
    String timeKey, {
    DateTime? fallback,
  }) {
    final iso = j[isoKey];
    if (iso is String && iso.contains('T')) {
      return DateTime.parse(iso).toLocal();
    }
    final dateStr = j['date'] as String?;
    final timeStr = j[timeKey] as String?;
    if (dateStr != null && timeStr != null) {
      // Normalise time to HH:mm:ss for DateTime.parse.
      final t = timeStr.length == 5 ? '$timeStr:00' : timeStr;
      try {
        return DateTime.parse('${dateStr}T$t');
      } catch (_) {}
    }
    if (dateStr != null) {
      try {
        return DateTime.parse(dateStr);
      } catch (_) {}
    }
    return fallback ?? DateTime(2026, 8, 27, 9);
  }
}
