/// Top-level information about the fair as a whole — dates, hours,
/// official phone numbers, ticket prices.
class FairInfo {
  const FairInfo({
    required this.year,
    required this.start,
    required this.end,
    required this.dailyHours,
    this.laborDayHours,
    this.adultTicketCents,
    this.kidTicketCents,
    this.seniorTicketCents,
    this.officialUrl = 'https://www.mnstatefair.org/',
    this.lostAndFoundPhone,
    this.firstAidPhone,
    this.notes = const [],
  });

  final int year;
  final DateTime start;
  final DateTime end;

  /// Default hours each day. The fair generally runs 7 AM to 9 PM with
  /// shorter hours on Labor Day; individual vendors may set their own.
  final DailyHours dailyHours;

  /// General-admission hours on the final day (Labor Day), which close
  /// earlier than regular days (7 PM vs 9 PM). Null when not specified.
  final DailyHours? laborDayHours;

  /// Whether [day]'s calendar date falls within the fair, inclusive of the
  /// final day. Compares date-only so any time on the last day counts as
  /// "during the fair" (the [end] DateTime is local midnight of the last day).
  bool coversDate(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final s = DateTime(start.year, start.month, start.day);
    final e = DateTime(end.year, end.month, end.day);
    return !d.isBefore(s) && !d.isAfter(e);
  }

  /// True when [day] is the fair's final (Labor Day) calendar date.
  bool isLastDay(DateTime day) =>
      day.year == end.year && day.month == end.month && day.day == end.day;

  /// The general-admission hours in effect on [day] — Labor Day hours on the
  /// final day when known, otherwise the regular daily hours.
  DailyHours hoursOn(DateTime day) =>
      isLastDay(day) ? (laborDayHours ?? dailyHours) : dailyHours;

  final int? adultTicketCents;
  final int? kidTicketCents;
  final int? seniorTicketCents;
  final String officialUrl;
  final String? lostAndFoundPhone;
  final String? firstAidPhone;
  final List<String> notes;

  /// Sane fallback used before any JSON data has loaded.
  factory FairInfo.fallback() => FairInfo(
        year: 2026,
        start: DateTime(2026, 8, 27),
        end: DateTime(2026, 9, 7),
        dailyHours: const DailyHours(openHour: 7, closeHour: 21),
      );

  factory FairInfo.fromJson(Map<String, dynamic> j) {
    // Accept both flat (year/start/end) and nested (dates.{start,end}).
    final dates = j['dates'] as Map<String, dynamic>?;
    final startStr = (dates?['start'] ?? j['start']) as String?;
    final endStr = (dates?['end'] ?? j['end']) as String?;

    final hours = j['daily_hours'] as Map<String, dynamic>? ??
        _hoursFromGeneralAdmission(j);
    final laborDay = _laborDayHoursFromGeneralAdmission(j);

    // Two shapes are accepted: a flat `admission_prices` map (legacy) and the
    // scraped `tickets.gate_admission_regular` map shipped in fair_info.json.
    final tickets = j['admission_prices'] as Map<String, dynamic>?;
    final gateRegular = (j['tickets'] as Map<String, dynamic>?)?[
        'gate_admission_regular'] as Map<String, dynamic>?;

    return FairInfo(
      year: (j['year'] as int?) ?? 2026,
      start: startStr != null ? DateTime.parse(startStr) : DateTime(2026, 8, 27),
      end: endStr != null ? DateTime.parse(endStr) : DateTime(2026, 9, 7),
      dailyHours: DailyHours.fromJson(hours),
      laborDayHours: laborDay,
      adultTicketCents: _cents((tickets?['adult'] ??
          tickets?['adult_advance'] ??
          gateRegular?['adult_13_to_64'] ??
          j['adult_ticket_price'])),
      kidTicketCents: _cents((tickets?['child'] ??
          tickets?['kid'] ??
          gateRegular?['kids_5_to_12'] ??
          j['kid_ticket_price'])),
      seniorTicketCents: _cents((tickets?['senior'] ??
          gateRegular?['senior_65_plus'] ??
          j['senior_ticket_price'])),
      officialUrl: (j['official_url'] as String?) ??
          (j['official_website'] as String?) ??
          'https://www.mnstatefair.org/',
      lostAndFoundPhone: j['lost_and_found_phone'] as String?,
      firstAidPhone: j['first_aid_phone'] as String?,
      notes: (j['notes'] as List?)?.cast<String>() ?? const [],
    );
  }

  static Map<String, dynamic> _hoursFromGeneralAdmission(
      Map<String, dynamic> j) {
    // Scraper format: hours.general_admission.regular_days = "7:00 AM - 9:00 PM"
    final h = j['hours'] as Map<String, dynamic>?;
    final ga = h?['general_admission'] as Map<String, dynamic>?;
    final regular = ga?['regular_days'] as String?;
    if (regular == null) return const {'open_hour': 7, 'close_hour': 21};
    final parsed = _parseAmPmRange(regular);
    return {'open_hour': parsed.$1, 'close_hour': parsed.$2};
  }

  static DailyHours? _laborDayHoursFromGeneralAdmission(
      Map<String, dynamic> j) {
    final ga = (j['hours'] as Map<String, dynamic>?)?['general_admission']
        as Map<String, dynamic>?;
    final laborDay = ga?['labor_day'] as String?;
    if (laborDay == null) return null;
    final parsed = _parseAmPmRange(laborDay);
    return DailyHours(openHour: parsed.$1, closeHour: parsed.$2);
  }

  /// Parse "7:00 AM - 9:00 PM" → (7, 21). Forgiving; falls back to 7-21.
  static (int, int) _parseAmPmRange(String s) {
    final parts = s.split(RegExp(r'\s*[-–—]\s*'));
    if (parts.length != 2) return (7, 21);
    int parse(String p) {
      final m = RegExp(r'(\d{1,2})(?::(\d{2}))?\s*(AM|PM)?',
              caseSensitive: false)
          .firstMatch(p.trim());
      if (m == null) return 0;
      var hour = int.tryParse(m.group(1) ?? '0') ?? 0;
      final ampm = m.group(3)?.toUpperCase();
      if (ampm == 'PM' && hour < 12) hour += 12;
      if (ampm == 'AM' && hour == 12) hour = 0;
      return hour;
    }
    return (parse(parts[0]), parse(parts[1]));
  }

  static int? _cents(dynamic raw) {
    if (raw is num) return (raw * 100).round();
    if (raw is String) {
      final cleaned = raw.replaceAll(RegExp(r'[^0-9.]'), '');
      final n = double.tryParse(cleaned);
      if (n != null) return (n * 100).round();
    }
    return null;
  }
}

class DailyHours {
  const DailyHours({required this.openHour, required this.closeHour});
  final int openHour;
  final int closeHour;

  bool isOpenAt(DateTime when) {
    final h = when.hour;
    return h >= openHour && h < closeHour;
  }

  factory DailyHours.fromJson(Map<String, dynamic> j) => DailyHours(
        openHour: (j['open_hour'] as num?)?.toInt() ?? 7,
        closeHour: (j['close_hour'] as num?)?.toInt() ?? 21,
      );
}
