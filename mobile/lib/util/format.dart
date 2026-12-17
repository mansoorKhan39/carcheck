/// 3200000 -> 3,200,000
String groupDigits(int n) {
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  final sign = n < 0 ? '-' : '';
  return '$sign$b';
}

String pkr(int n) => 'PKR ${groupDigits(n)}';

/// 4220000 -> 42.2 lakh, 36600000 -> 3.66 crore
String lakh(int n) {
  final v = n / 100000;
  if (v >= 100) return '${(v / 100).toStringAsFixed(2)} crore';
  return '${v.toStringAsFixed(v >= 10 ? 1 : 2)} lakh';
}

String pkrLakh(int n) => '${pkr(n)} (${lakh(n)})';

String titleCase(String s) {
  return s
      .split(' ')
      .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
      .join(' ');
}

const List<String> _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String dateLabel(String? iso) {
  final d = DateTime.tryParse(iso ?? '');
  if (d == null) return '';
  final l = d.toLocal();
  return '${l.day} ${_months[l.month - 1]} ${l.year}';
}

/// Month key in Pakistan time (UTC+5, no daylight saving), same as the server uses for the quota.
String monthKeyPk(DateTime nowUtc) {
  final p = nowUtc.toUtc().add(const Duration(hours: 5));
  return '${p.year}-${p.month.toString().padLeft(2, '0')}';
}
