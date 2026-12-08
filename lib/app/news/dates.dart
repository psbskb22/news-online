const _months = {
  'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6, //
  'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
};

/// Offsets, in minutes, of the zone names feeds use instead of numbers.
const _zones = {
  'GMT': 0, 'UT': 0, 'UTC': 0, 'Z': 0, //
  'EST': -300, 'EDT': -240, 'CST': -360, 'CDT': -300,
  'MST': -420, 'MDT': -360, 'PST': -480, 'PDT': -420,
  'BST': 60, 'CET': 60, 'CEST': 120, 'IST': 330,
};

final _rfc822 = RegExp(
  r'^(?:[A-Za-z]{3},?\s*)?(\d{1,2})\s+([A-Za-z]{3})[A-Za-z]*\s+(\d{2,4})\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s*([+-]\d{2}:?\d{2}|[A-Za-z]{1,4})?',
);

/// Reads a feed's date: RFC 822 as RSS uses ("Tue, 08 Dec 2026 18:37:29
/// +0000") or ISO 8601 as Atom and Dublin Core use. Returns the moment in
/// UTC, or null when [text] is neither.
DateTime? parseFeedDate(String? text) {
  if (text == null) return null;
  final value = text.trim();
  if (value.isEmpty) return null;
  final iso = DateTime.tryParse(value);
  if (iso != null) return iso.toUtc();
  final match = _rfc822.firstMatch(value);
  if (match == null) return null;
  final month = _months[match.group(2)!.toLowerCase()];
  if (month == null) return null;
  var year = int.parse(match.group(3)!);
  if (year < 100) year += 2000;
  final utc = DateTime.utc(
    year,
    month,
    int.parse(match.group(1)!),
    int.parse(match.group(4)!),
    int.parse(match.group(5)!),
    int.parse(match.group(6) ?? '0'),
  );
  return utc.subtract(Duration(minutes: _offsetMinutes(match.group(7))));
}

int _offsetMinutes(String? zone) {
  if (zone == null) return 0;
  if (zone.startsWith('+') || zone.startsWith('-')) {
    final digits = zone.substring(1).replaceAll(':', '');
    final minutes =
        int.parse(digits.substring(0, 2)) * 60 + int.parse(digits.substring(2));
    return zone.startsWith('-') ? -minutes : minutes;
  }
  return _zones[zone.toUpperCase()] ?? 0;
}

/// How long ago [time] was, shortly: "Just now", "5 min ago", "3 h ago",
/// "Yesterday", "4 days ago", or the date.
String timeAgo(DateTime? time, {DateTime? now}) {
  if (time == null) return '';
  final current = now ?? DateTime.now();
  final age = current.difference(time);
  if (age.inMinutes < 1) return 'Just now';
  if (age.inMinutes < 60) return '${age.inMinutes} min ago';
  if (age.inHours < 24) return '${age.inHours} h ago';
  if (age.inDays < 2) return 'Yesterday';
  if (age.inDays < 7) return '${age.inDays} days ago';
  final local = time.toLocal();
  const names = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final date = '${local.day} ${names[local.month - 1]}';
  return local.year == current.year ? date : '$date ${local.year}';
}
