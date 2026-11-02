import 'dart:math';

import 'medicine.dart';

/// Models.swift:237-261, static scheme reference data (not an eligibility decision).
class SchemeStep {
  const SchemeStep({
    required this.id,
    required this.title,
    required this.detail,
    this.tip,
  });
  final int id;
  final String title, detail;
  final String? tip;
  factory SchemeStep.fromJson(Map<String, dynamic> j) => SchemeStep(
    id: j['id'] as int,
    title: j['title'] as String,
    detail: j['detail'] as String,
    tip: j['tip'] as String?,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'detail': detail,
    'tip': tip,
  };
}

class GovtHealthScheme {
  GovtHealthScheme.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String? ?? newId(),
      name = j['name'] as String,
      acronym = j['acronym'] as String,
      ministry = j['ministry'] as String,
      coverageAmount = j['coverageAmount'] as String,
      category = j['category'] as String,
      summary = j['summary'] as String,
      fullDescription = j['fullDescription'] as String,
      keyBenefits = List<String>.from(j['keyBenefits'] as List),
      eligibilityChecklist = List<String>.from(
        j['eligibilityChecklist'] as List,
      ),
      documentsRequired = List<String>.from(j['documentsRequired'] as List),
      stepsToAvail = (j['stepsToAvail'] as List)
          .map((v) => SchemeStep.fromJson(Map<String, dynamic>.from(v as Map)))
          .toList(),
      tollFreeHelpline = j['tollFreeHelpline'] as String,
      officialPortalURL = j['officialPortalURL'] as String,
      badgeColorHex = j['badgeColorHex'] as String,
      iconName = j['iconName'] as String;
  final String id,
      name,
      acronym,
      ministry,
      coverageAmount,
      category,
      summary,
      fullDescription,
      tollFreeHelpline,
      officialPortalURL,
      badgeColorHex,
      iconName;
  final List<String> keyBenefits, eligibilityChecklist, documentsRequired;
  final List<SchemeStep> stepsToAvail;
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'acronym': acronym,
    'ministry': ministry,
    'coverageAmount': coverageAmount,
    'category': category,
    'summary': summary,
    'fullDescription': fullDescription,
    'keyBenefits': keyBenefits,
    'eligibilityChecklist': eligibilityChecklist,
    'documentsRequired': documentsRequired,
    'stepsToAvail': stepsToAvail.map((s) => s.toJson()).toList(),
    'tollFreeHelpline': tollFreeHelpline,
    'officialPortalURL': officialPortalURL,
    'badgeColorHex': badgeColorHex,
    'iconName': iconName,
  };
}

/// MedicinePriceComparison, Models.swift:550-570. Example arithmetic, not a quote.
class MedicinePriceComparison {
  MedicinePriceComparison.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String? ?? newId(),
      brandedName = j['brandedName'] as String,
      genericName = j['genericName'] as String,
      manufacturer = j['manufacturer'] as String,
      brandedPrice = (j['brandedPrice'] as num).toDouble(),
      genericPrice = (j['genericPrice'] as num).toDouble(),
      packageSize = j['packageSize'] as String,
      dosageForm = j['dosageForm'] as String,
      janAushadhiAvailable = j['janAushadhiAvailable'] as bool,
      savingsTip = j['savingsTip'] as String;
  final String id,
      brandedName,
      genericName,
      manufacturer,
      packageSize,
      dosageForm,
      savingsTip;
  final double brandedPrice, genericPrice;
  final bool janAushadhiAvailable;
  double get savingsAmount => max(brandedPrice - genericPrice, 0);
  int get savingsPercentage => brandedPrice > 0
      ? (((brandedPrice - genericPrice) / brandedPrice) * 100).truncate()
      : 0;
  Map<String, dynamic> toJson() => {
    'id': id,
    'brandedName': brandedName,
    'genericName': genericName,
    'manufacturer': manufacturer,
    'brandedPrice': brandedPrice,
    'genericPrice': genericPrice,
    'packageSize': packageSize,
    'dosageForm': dosageForm,
    'janAushadhiAvailable': janAushadhiAvailable,
    'savingsTip': savingsTip,
  };
}

/// MedicineSavingsGuideView.swift:23-26: an explicit 80% simulation assumption.
double annualSavingsExample(double monthlySpend) => monthlySpend * 12 * .80;

/// DietMealPlan, Models.swift:573-588. Source-app examples needing medical review.
class DietMealPlan {
  DietMealPlan.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String? ?? newId(),
      mealTime = j['mealTime'] as String,
      optimalTime = j['optimalTime'] as String,
      title = j['title'] as String,
      calories = j['calories'] as int,
      glycemicIndex = j['glycemicIndex'] as String,
      recommendedFoods = List<String>.from(j['recommendedFoods'] as List),
      medicinesToTakeWith = List<String>.from(j['medicinesToTakeWith'] as List),
      foodsToAvoid = List<String>.from(j['foodsToAvoid'] as List),
      hydrationTargetML = j['hydrationTargetML'] as int,
      clinicalBenefit = j['clinicalBenefit'] as String,
      iconName = j['iconName'] as String,
      accentColorHex = j['accentColorHex'] as String;
  final String id,
      mealTime,
      optimalTime,
      title,
      glycemicIndex,
      clinicalBenefit,
      iconName,
      accentColorHex;
  final int calories, hydrationTargetML;
  final List<String> recommendedFoods, medicinesToTakeWith, foodsToAvoid;
  Map<String, dynamic> toJson() => {
    'id': id,
    'mealTime': mealTime,
    'optimalTime': optimalTime,
    'title': title,
    'calories': calories,
    'glycemicIndex': glycemicIndex,
    'recommendedFoods': recommendedFoods,
    'medicinesToTakeWith': medicinesToTakeWith,
    'foodsToAvoid': foodsToAvoid,
    'hydrationTargetML': hydrationTargetML,
    'clinicalBenefit': clinicalBenefit,
    'iconName': iconName,
    'accentColorHex': accentColorHex,
  };
}
