import 'package:flutter/foundation.dart';

import '../api/api_client.dart';
import '../models/report.dart';
import '../util/errors.dart';

class ReportsState extends ChangeNotifier {
  ReportsState(this.api);

  final ApiClient api;
  List<Report> items = [];
  bool loading = false;
  String? error;

  Future<void> load() async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      final r = await api.get('/reports');
      items = asList(r['reports'], Report.fromJson);
    } catch (e) {
      error = friendlyError(e);
    }
    loading = false;
    notifyListeners();
  }

  /// Creates a report. The server does the whole analysis inside this request, so allow it time.
  Future<Report> create(Map<String, dynamic> fields) async {
    final r = await api.post('/reports', body: fields, timeout: const Duration(seconds: 120));
    final report = Report.fromJson(r);
    items = [report, ...items];
    notifyListeners();
    return report;
  }

  Future<Report> fetch(String id) async => Report.fromJson(await api.get('/reports/$id'));

  Future<void> remove(String id) async {
    await api.delete('/reports/$id');
    items = items.where((r) => r.id != id).toList();
    notifyListeners();
  }

  void clear() {
    items = [];
    error = null;
    notifyListeners();
  }
}
