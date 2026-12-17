import 'format.dart';

/// Free checks left this month. The server resets the counter lazily on the next check,
/// so if the stored month is old we treat usage as zero.
int? freeChecksLeft(Map<String, dynamic>? user, DateTime nowUtc) {
  final q = user?['quota'];
  if (q is! Map) return null;
  final limit = (q['limit'] as num?)?.toInt() ?? 0;
  final used = q['month'] == monthKeyPk(nowUtc) ? ((q['used'] as num?)?.toInt() ?? 0) : 0;
  final left = limit - used;
  return left < 0 ? 0 : left;
}

int? freeChecksLimit(Map<String, dynamic>? user) {
  final q = user?['quota'];
  if (q is! Map) return null;
  return (q['limit'] as num?)?.toInt();
}
