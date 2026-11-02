import 'package:intl/intl.dart';

import '../core/util/dates.dart';
import 'medicine.dart';

/// `struct HealthInsurancePolicy` (Models.swift:515-547). Seed data only until the Insurance slice (S10).
class HealthInsurancePolicy {
  HealthInsurancePolicy({
    String? id,
    required this.insurerName,
    required this.policyNumber,
    required this.planName,
    required this.policyHolderName,
    required this.sumInsured,
    required this.remainingBalance,
    DateTime? validFrom,
    DateTime? validTill,
    required this.tpaName,
    required this.tpaIdNumber,
    required this.cashlessHelpline,
    this.networkHospitalsCount = 14200,
    List<String>? coveredMembers,
    required this.roomRentLimit,
    this.preHospitalizationDays = 60,
    this.postHospitalizationDays = 90,
    required this.copayPercentage,
    this.cardColorHex = '0284C7',
    this.isEmergencyCashlessActive = true,
  })  : id = id ?? newId(),
        validFrom = validFrom ?? DateTime.now().subtract(const Duration(days: 90)),
        validTill = validTill ?? DateTime.now().add(const Duration(days: 275)),
        coveredMembers = coveredMembers ?? ['Ayush (Self)', 'Rohan (Father)', 'Sunita (Mother)'];

  final String id;
  String insurerName;
  String policyNumber;
  String planName;
  String policyHolderName;
  String sumInsured;
  String remainingBalance;
  DateTime validFrom;
  DateTime validTill;
  String tpaName;
  String tpaIdNumber;
  String cashlessHelpline;
  int networkHospitalsCount;
  List<String> coveredMembers;
  String roomRentLimit;
  int preHospitalizationDays;
  int postHospitalizationDays;
  String copayPercentage;
  String cardColorHex;
  bool isEmergencyCashlessActive;

  String get validTillFormatted => DateFormat('dd MMM yyyy').format(validTill);

  /// `max(days from now to validTill, 0)` (Models.swift:543-546).
  int daysLeft([DateTime? now]) {
    final d = validTill.difference(now ?? DateTime.now()).inDays;
    return d < 0 ? 0 : d;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'insurerName': insurerName,
        'policyNumber': policyNumber,
        'planName': planName,
        'policyHolderName': policyHolderName,
        'sumInsured': sumInsured,
        'remainingBalance': remainingBalance,
        'validFrom': validFrom.toIso8601String(),
        'validTill': validTill.toIso8601String(),
        'tpaName': tpaName,
        'tpaIdNumber': tpaIdNumber,
        'cashlessHelpline': cashlessHelpline,
        'networkHospitalsCount': networkHospitalsCount,
        'coveredMembers': coveredMembers,
        'roomRentLimit': roomRentLimit,
        'preHospitalizationDays': preHospitalizationDays,
        'postHospitalizationDays': postHospitalizationDays,
        'copayPercentage': copayPercentage,
        'cardColorHex': cardColorHex,
        'isEmergencyCashlessActive': isEmergencyCashlessActive,
      };

  factory HealthInsurancePolicy.fromJson(Map<String, dynamic> j) => HealthInsurancePolicy(
        id: j['id'] as String,
        insurerName: j['insurerName'] as String,
        policyNumber: j['policyNumber'] as String,
        planName: j['planName'] as String,
        policyHolderName: j['policyHolderName'] as String,
        sumInsured: j['sumInsured'] as String,
        remainingBalance: j['remainingBalance'] as String,
        validFrom: parseDate(j['validFrom']),
        validTill: parseDate(j['validTill']),
        tpaName: j['tpaName'] as String,
        tpaIdNumber: j['tpaIdNumber'] as String,
        cashlessHelpline: j['cashlessHelpline'] as String,
        networkHospitalsCount: j['networkHospitalsCount'] as int,
        coveredMembers: (j['coveredMembers'] as List).cast<String>(),
        roomRentLimit: j['roomRentLimit'] as String,
        preHospitalizationDays: j['preHospitalizationDays'] as int,
        postHospitalizationDays: j['postHospitalizationDays'] as int,
        copayPercentage: j['copayPercentage'] as String,
        cardColorHex: j['cardColorHex'] as String,
        isEmergencyCashlessActive: j['isEmergencyCashlessActive'] as bool,
      );
}
