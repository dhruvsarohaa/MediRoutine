import 'medicine.dart';
import 'vital.dart';

/// `struct FamilyMember` (Models.swift:470-490).
class FamilyMember {
  FamilyMember({
    String? id,
    required this.name,
    required this.relation,
    required this.age,
    required this.primaryCondition,
    this.avatarColorHex = 'E53950',
    this.notes = '',
    this.medicationsCount = 1,
    this.phoneNumber = '+91 98765 43210',
    List<VitalRecord>? vitals,
  })  : id = id ?? newId(),
        vitals = vitals ?? [];

  final String id;
  String name;
  String relation;
  int age;
  String primaryCondition;
  String avatarColorHex;
  String notes;
  int medicationsCount;
  String phoneNumber;
  List<VitalRecord> vitals;

  String get subtitle => 'Age $age • $primaryCondition';

  String get displayNameWithRelation => '$name ($relation)';

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'relation': relation,
        'age': age,
        'primaryCondition': primaryCondition,
        'avatarColorHex': avatarColorHex,
        'notes': notes,
        'medicationsCount': medicationsCount,
        'phoneNumber': phoneNumber,
        'vitals': vitals.map((v) => v.toJson()).toList(),
      };

  factory FamilyMember.fromJson(Map<String, dynamic> j) => FamilyMember(
        id: j['id'] as String,
        name: j['name'] as String,
        relation: j['relation'] as String,
        age: j['age'] as int,
        primaryCondition: j['primaryCondition'] as String,
        avatarColorHex: j['avatarColorHex'] as String,
        notes: j['notes'] as String,
        medicationsCount: j['medicationsCount'] as int,
        phoneNumber: j['phoneNumber'] as String,
        vitals: (j['vitals'] as List).map((v) => VitalRecord.fromJson(v as Map<String, dynamic>)).toList(),
      );
}

/// `struct DayDoseStat` (Models.swift:502-512).
class DayDoseStat {
  DayDoseStat({String? id, required this.dayShort, required this.takenCount, required this.totalCount})
      : id = id ?? newId();

  final String id;
  String dayShort;
  int takenCount;
  int totalCount;

  double get adherencePercentage => totalCount > 0 ? takenCount / totalCount * 100 : 100;

  Map<String, dynamic> toJson() =>
      {'id': id, 'dayShort': dayShort, 'takenCount': takenCount, 'totalCount': totalCount};

  factory DayDoseStat.fromJson(Map<String, dynamic> j) => DayDoseStat(
        id: j['id'] as String,
        dayShort: j['dayShort'] as String,
        takenCount: j['takenCount'] as int,
        totalCount: j['totalCount'] as int,
      );
}
