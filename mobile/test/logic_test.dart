// Run with:  flutter test
import 'package:carcheck_app/api/api_client.dart';
import 'package:carcheck_app/models/report.dart';
import 'package:carcheck_app/util/errors.dart';
import 'package:carcheck_app/util/format.dart';
import 'package:carcheck_app/util/quota.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('money formatting', () {
    test('groups digits', () {
      expect(groupDigits(3200000), '3,200,000');
      expect(groupDigits(950), '950');
      expect(pkr(4220000), 'PKR 4,220,000');
    });
    test('lakh and crore', () {
      expect(lakh(4220000), '42.2 lakh');
      expect(lakh(800000), '8.00 lakh');
      expect(lakh(36600000), '3.66 crore');
    });
  });

  group('quota', () {
    test('month key uses Pakistan time (UTC+5)', () {
      expect(monthKeyPk(DateTime.utc(2026, 12, 15, 10)), '2026-12');
      expect(monthKeyPk(DateTime.utc(2026, 12, 31, 20)), '2027-01');
      expect(monthKeyPk(DateTime.utc(2026, 12, 31, 18, 59)), '2026-12');
    });
    test('free checks left this month', () {
      final user = {'quota': {'used': 1, 'limit': 2, 'month': '2026-12'}};
      expect(freeChecksLeft(user, DateTime.utc(2026, 12, 10)), 1);
    });
    test('an old month means the counter has been reset', () {
      final user = {'quota': {'used': 2, 'limit': 2, 'month': '2026-11'}};
      expect(freeChecksLeft(user, DateTime.utc(2026, 12, 10)), 2);
    });
    test('never below zero, null without data', () {
      final user = {'quota': {'used': 5, 'limit': 2, 'month': '2026-12'}};
      expect(freeChecksLeft(user, DateTime.utc(2026, 12, 10)), 0);
      expect(freeChecksLeft(null, DateTime.utc(2026, 12, 10)), isNull);
    });
  });

  group('errors', () {
    test('friendly messages', () {
      expect(friendlyError(ApiException(403, 'QUOTA_EXCEEDED')), contains('free checks'));
      expect(friendlyError(ApiException(0, 'NETWORK')), contains('Cannot reach the server'));
      expect(friendlyError(ApiException(503, 'AI_UNAVAILABLE')), contains('not used'));
      expect(friendlyError(ApiException(400, 'LINK_NOT_FETCHED', 'Paste the text')), 'Paste the text');
      expect(friendlyError(Exception('x')), contains('Something went wrong'));
      expect(friendlyError(ApiException(429, 'SERVER_ERROR')), contains('wait'));
    });
  });

  group('report parsing', () {
    final json = <String, dynamic>{
      '_id': 'abc123',
      'status': 'DONE',
      'createdAt': '2026-12-05T10:00:00.000Z',
      'fields': {'make': 'toyota', 'model': 'wagon r', 'year': 2018, 'mileage': 60000, 'price': 3200000, 'city': 'lahore'},
      'verdict': 'FAIR',
      'priceRange': {'low': 3090000, 'high': 4500000},
      'confidence': 'HIGH',
      'flags': [
        {'title': 'Missing detail: fuel type', 'severity': 'LOW', 'confidence': 'HIGH', 'evidence': 'The listing does not state the fuel type.'}
      ],
      'checklist': [
        {'item': 'Oil leaks under the car', 'group': 'Engine and mechanical', 'done': true}
      ],
      'sellerQuestions': ['Has the car ever been in an accident?'],
      'ownerPoints': {'ask': ['Has the car been repainted?'], 'price': ['Offer around PKR 3,000,000.']},
      'negotiation': {'target': null, 'walkAway': null, 'note': 'Verdict is SUSPICIOUS'},
      'modelInfo': {'trainedOn': '2026-12-05', 'agent': true},
    };

    test('title, range, lists and nulls', () {
      final r = Report.fromJson(json);
      expect(r.title, '2018 Toyota Wagon R');
      expect(r.priceLow, 3090000);
      expect(r.flags.single.severity, 'LOW');
      expect(r.checklist.single.done, isTrue);
      expect(r.negTarget, isNull);
      expect(r.negNote, 'Verdict is SUSPICIOUS');
      expect(r.agentUsed, isTrue);
      expect(r.ownerAsk.single, 'Has the car been repainted?');
      expect(r.ownerPrice.single, 'Offer around PKR 3,000,000.');
      expect(r.condition, isNull);
    });

    test('photo results and the condition price parse', () {
      final r = Report.fromJson({
        '_id': 'x', 'status': 'DONE',
        'fields': {'make': 'honda', 'model': 'civic', 'year': 2016, 'mileage': 1, 'price': 1},
        'findings': [
          {'type': 'engine', 'text': 'Retake', 'confidence': 'LOW', 'status': 'UNCLEAR', 'quality': 'RETAKE', 'issues': []},
          {'type': 'front', 'text': 'Dent', 'confidence': 'HIGH', 'status': 'ISSUE', 'quality': 'GOOD', 'issues': [{'label': 'dent', 'severity': 'MEDIUM'}]},
        ],
        'condition': {'grade': 'C', 'gradeText': 'Fair, with several issues', 'band': {'low': 3500000, 'high': 4300000}, 'priceVerdict': 'ABOVE'},
      });
      expect(r.findings.first.needsRetake, isTrue);
      expect(r.findings.last.issues.single.label, 'dent');
      expect(r.condition!.hasPrice, isTrue);
      expect(r.condition!.bandHigh, 4300000);
      expect(Report.fromJson({'_id': 'y', 'status': 'DONE', 'fields': {'make': 'a', 'model': 'b', 'year': 1, 'mileage': 1, 'price': 1}, 'condition': {'grade': 'NOT_ENOUGH', 'message': 'Add photos'}}).condition!.hasPrice, isFalse);
    });

    test('a list-endpoint report (no details) still parses', () {
      final r = Report.fromJson({'_id': 'x', 'status': 'DONE', 'fields': {'make': 'honda', 'model': 'civic', 'year': 2016, 'mileage': 1, 'price': 1}});
      expect(r.flags, isEmpty);
      expect(r.checklist, isEmpty);
      expect(r.sellerQuestions, isEmpty);
      expect(r.ownerAsk, isEmpty);
      expect(r.verdict, isNull);
    });
  });
}
