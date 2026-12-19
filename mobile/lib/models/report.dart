import '../util/format.dart';

int? asInt(dynamic v) {
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

String asStr(dynamic v) => v?.toString() ?? '';

String? nz(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

Map<String, dynamic> asMap(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

List<T> asList<T>(dynamic v, T Function(Map<String, dynamic>) build) {
  if (v is! List) return <T>[];
  return v.whereType<Map>().map((m) => build(Map<String, dynamic>.from(m))).toList();
}

class CarFields {
  CarFields({
    required this.make,
    required this.model,
    required this.year,
    required this.mileage,
    required this.price,
    this.city,
    this.fuel,
    this.transmission,
    this.engineCc,
    this.ncp = false,
  });

  final String make;
  final String model;
  final int year;
  final int mileage;
  final int price;
  final String? city;
  final String? fuel;
  final String? transmission;
  final int? engineCc;
  final bool ncp; // the seller says the car is NCP (non-customs-paid)

  factory CarFields.fromJson(Map<String, dynamic> j) => CarFields(
        make: asStr(j['make']),
        model: asStr(j['model']),
        year: asInt(j['year']) ?? 0,
        mileage: asInt(j['mileage']) ?? 0,
        price: asInt(j['price']) ?? 0,
        city: nz(j['city']),
        fuel: nz(j['fuel']),
        transmission: nz(j['transmission']),
        engineCc: asInt(j['engineCc']),
        ncp: j['ncp'] == true,
      );
}

class Flag {
  Flag({required this.title, required this.severity, required this.confidence, required this.evidence});

  final String title;
  final String severity;
  final String confidence;
  final String evidence;

  factory Flag.fromJson(Map<String, dynamic> j) => Flag(
        title: asStr(j['title']),
        severity: asStr(j['severity']),
        confidence: asStr(j['confidence']),
        evidence: asStr(j['evidence']),
      );
}

class Comparable {
  Comparable({required this.year, required this.mileage, required this.city, required this.price});

  final int year;
  final int mileage;
  final String city;
  final int price;

  factory Comparable.fromJson(Map<String, dynamic> j) => Comparable(
        year: asInt(j['year']) ?? 0,
        mileage: asInt(j['mileage']) ?? 0,
        city: asStr(j['city']),
        price: asInt(j['price']) ?? 0,
      );
}

class ChecklistItem {
  ChecklistItem({required this.item, required this.group, required this.done});

  final String item;
  final String group;
  bool done;

  factory ChecklistItem.fromJson(Map<String, dynamic> j) => ChecklistItem(
        item: asStr(j['item']),
        group: asStr(j['group']),
        done: j['done'] == true,
      );
}

/// One short result of a photo check (the photo itself is never stored).
class Finding {
  Finding({required this.type, required this.text, required this.confidence, this.status = 'UNCLEAR'});

  final String type;
  final String text;
  final String confidence; // HIGH | MEDIUM | LOW
  final String status; // OK (nothing visible) | ISSUE | UNCLEAR

  factory Finding.fromJson(Map<String, dynamic> j) => Finding(
        type: asStr(j['type']),
        text: asStr(j['text']),
        confidence: nz(j['confidence']) ?? 'LOW',
        status: nz(j['status']) ?? 'UNCLEAR',
      );
}

/// One report. The list endpoint returns only part of it (no flags, checklist...), the detail endpoint all of it.
class Report {
  Report({
    required this.id,
    required this.status,
    required this.fields,
    this.createdAt,
    this.verdict,
    this.priceLow,
    this.priceMid,
    this.priceHigh,
    this.confidence,
    this.summary,
    required this.flags,
    required this.comparables,
    required this.checklist,
    required this.sellerQuestions,
    this.draftEn,
    this.draftRomanUrdu,
    this.draftRomanPashto,
    this.negTarget,
    this.negWalkAway,
    this.negNote,
    this.trainedOn,
    this.agentUsed = false,
    this.findings = const [],
  });

  final String id;
  final String status;
  final CarFields fields;
  final String? createdAt;
  final String? verdict;
  final int? priceLow;
  final int? priceMid;
  final int? priceHigh;
  final String? confidence;
  final String? summary;
  final List<Flag> flags;
  final List<Comparable> comparables;
  final List<ChecklistItem> checklist;
  final List<String> sellerQuestions;
  final String? draftEn;
  final String? draftRomanUrdu;
  final String? draftRomanPashto;
  final int? negTarget;
  final int? negWalkAway;
  final String? negNote;
  final String? trainedOn;
  final bool agentUsed;
  final List<Finding> findings;

  String get title => '${fields.year} ${titleCase(fields.make)} ${titleCase(fields.model)}';

  factory Report.fromJson(Map<String, dynamic> j) {
    final range = asMap(j['priceRange']);
    final drafts = asMap(j['drafts']);
    final neg = asMap(j['negotiation']);
    final info = asMap(j['modelInfo']);
    final questions = j['sellerQuestions'];
    return Report(
      id: asStr(j['_id']),
      status: asStr(j['status']),
      createdAt: j['createdAt']?.toString(),
      fields: CarFields.fromJson(asMap(j['fields'])),
      verdict: nz(j['verdict']),
      priceLow: asInt(range['low']),
      priceMid: asInt(range['mid']),
      priceHigh: asInt(range['high']),
      confidence: nz(j['confidence']),
      summary: nz(j['summary']),
      flags: asList(j['flags'], Flag.fromJson),
      comparables: asList(j['comparables'], Comparable.fromJson),
      checklist: asList(j['checklist'], ChecklistItem.fromJson),
      sellerQuestions: questions is List ? questions.map((e) => e.toString()).toList() : <String>[],
      draftEn: nz(drafts['en']),
      draftRomanUrdu: nz(drafts['romanUrdu']),
      draftRomanPashto: nz(drafts['romanPashto']),
      negTarget: asInt(neg['target']),
      negWalkAway: asInt(neg['walkAway']),
      negNote: nz(neg['note']),
      trainedOn: nz(info['trainedOn']),
      agentUsed: info['agent'] == true,
      findings: asList(j['findings'], Finding.fromJson),
    );
  }
}
