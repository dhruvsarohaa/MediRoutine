import '../core/util/dates.dart';
import 'medicine.dart';

/// `enum VitalType` (Models.swift:364-408). Icons/colours are added with the vitals slice (S7).
enum VitalType {
  heartRate('Heart Rate', 'bpm'),
  bloodPressure('Blood Pressure', 'mmHg'),
  bloodSugar('Blood Sugar', 'mg/dL'),
  temperature('Temperature', '°C'),
  steps('Steps', 'steps'),
  sleep('Sleep', 'hrs'),
  weight('Weight', 'kg');

  const VitalType(this.value, this.unit);

  final String value;
  final String unit;

  static VitalType fromValue(Object? v) => VitalType.values.firstWhere(
    (e) => e.value == v,
    orElse: () => VitalType.heartRate,
  );
}

/// `struct VitalRecord` (Models.swift:411-467). Ported now because `FamilyMember.vitals`
/// holds it; `calculateStatus` and `displayValue` come with their boundary tests in S7.
class VitalRecord {
  VitalRecord({
    String? id,
    required this.type,
    required this.value,
    this.secondaryValue,
    DateTime? date,
    this.status = 'Normal',
    this.notes = '',
  }) : id = id ?? newId(),
       date = date ?? DateTime.now();

  final String id;
  VitalType type;
  double value;
  double? secondaryValue;
  DateTime date;
  String status;
  String notes;

  /// `displayValue` (Models.swift:420-436).
  String get displayValue {
    String fixed(int d) => value.toStringAsFixed(d);
    switch (type) {
      case VitalType.bloodPressure:
        return secondaryValue != null
            ? '${value.toInt()}/${secondaryValue!.toInt()}'
            : '${value.toInt()}';
      case VitalType.temperature:
      case VitalType.sleep:
        return fixed(1);
      case VitalType.heartRate:
      case VitalType.steps:
        return '${value.toInt()}';
      case VitalType.bloodSugar:
      case VitalType.weight:
        return fixed(0);
    }
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.value,
    'value': value,
    'secondaryValue': secondaryValue,
    'date': date.toIso8601String(),
    'status': status,
    'notes': notes,
  };

  factory VitalRecord.fromJson(Map<String, dynamic> j) => VitalRecord(
    id: j['id'] as String,
    type: VitalType.fromValue(j['type']),
    value: (j['value'] as num).toDouble(),
    secondaryValue: (j['secondaryValue'] as num?)?.toDouble(),
    date: parseDate(j['date']),
    status: j['status'] as String,
    notes: j['notes'] as String,
  );
}
