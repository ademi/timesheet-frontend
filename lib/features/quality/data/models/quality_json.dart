// Small defensive JSON helpers shared by the FE-5 (audit logistics &
// governance) models. The API may add/omit fields and numerics can arrive as
// int, double or string.

String? qjString(dynamic v) {
  if (v == null) return null;
  final s = v.toString();
  return s.isEmpty ? null : s;
}

int? qjInt(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.trim());
  return null;
}

double? qjDouble(dynamic v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.trim());
  return null;
}

bool? qjBool(dynamic v) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) {
    final s = v.trim().toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0') return false;
  }
  return null;
}

DateTime? qjDate(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  return DateTime.tryParse(v.toString());
}

DateTime qjDateOr(dynamic v, DateTime fallback) => qjDate(v) ?? fallback;

DateTime get qjEpoch => DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

Map<String, dynamic> qjMap(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : const <String, dynamic>{};

List<Map<String, dynamic>> qjMapList(dynamic v) {
  if (v is! List) return const [];
  return v
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList(growable: false);
}

/// `YYYY-MM-DD` for request bodies (local calendar date).
String qjIsoDate(DateTime d) {
  final l = DateTime(d.year, d.month, d.day);
  return '${l.year.toString().padLeft(4, '0')}-'
      '${l.month.toString().padLeft(2, '0')}-'
      '${l.day.toString().padLeft(2, '0')}';
}

/// Strips empty / null values so PATCH/POST bodies stay minimal.
String? qjTrimmed(String? s) {
  final t = s?.trim();
  return (t == null || t.isEmpty) ? null : t;
}
