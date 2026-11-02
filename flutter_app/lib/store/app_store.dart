import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/platform/haptics.dart';
import '../core/util/dates.dart';
import '../models/app_notification.dart';
import '../models/family_member.dart';
import '../models/medicine.dart';
import '../models/scheduled_dose.dart';
import 'seed_data.dart';

/// The app state, ported from `DataStore: ObservableObject` (ViewModels/DataStore.swift).
/// Collections are persisted as JSON under the same `mr_*` keys the Swift app uses with UserDefaults.
class AppStore extends ChangeNotifier {
  AppStore(this._prefs, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  static const kMedicines = 'mr_medicines';
  static const kSchedule = 'mr_todaySchedule';
  static const kFamily = 'mr_familyMembers';
  static const kStats = 'mr_adherenceStats';
  static const kNotifications = 'mr_notifications';
  static const kLastScheduleDate = 'mr_lastScheduleDate'; // new: day-rollover fix (Q5 b)

  List<Medicine> medicines = [];
  List<ScheduledDose> todaySchedule = [];
  List<FamilyMember> familyMembers = [];
  List<DayDoseStat> adherenceStats = [];
  List<AppNotification> notifications = [];
  int unreadNotificationsCount = 3;

  DateTime get now => _clock();

  // MARK: - Load / seed

  /// `loadData()` (DataStore.swift:670-766), with fix Q5 (c): only collections that were
  /// **never saved** are seeded. A list the user emptied stays empty. (Swift reseeded every
  /// collection whenever any one was missing or empty.)
  void load() {
    final seed = SeedData(now);
    medicines = _read(kMedicines, Medicine.fromJson) ?? seed.medicines;
    todaySchedule = _read(kSchedule, ScheduledDose.fromJson) ?? seed.todaySchedule;
    familyMembers = _read(kFamily, FamilyMember.fromJson) ?? seed.familyMembers;
    adherenceStats = _read(kStats, DayDoseStat.fromJson) ?? seed.adherenceStats;
    notifications = _read(kNotifications, AppNotification.fromJson) ?? seed.notifications;
    _saveAll();
    if (!_prefs.containsKey(kLastScheduleDate)) _prefs.setString(kLastScheduleDate, _dayKey(now));
    checkDayRollover(notify: false);
    unreadNotificationsCount = notifications.where((n) => !n.isRead).length;
  }

  List<T>? _read<T>(String key, T Function(Map<String, dynamic>) fromJson) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      return (jsonDecode(raw) as List).map((e) => fromJson(e as Map<String, dynamic>)).toList();
    } on Object {
      return null; // unreadable data is treated as never saved
    }
  }

  void _write(String key, List<dynamic> items) =>
      _prefs.setString(key, jsonEncode(items.map((e) => e.toJson()).toList()));

  void _saveAll() {
    _write(kMedicines, medicines);
    _write(kSchedule, todaySchedule);
    _write(kFamily, familyMembers);
    _write(kStats, adherenceStats);
    _write(kNotifications, notifications);
  }

  // MARK: - Day rollover (fix Q5 b; the Swift app never resets the schedule)

  static String _dayKey(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  /// On a new calendar day: every dose becomes not taken, keeps its hour:minute but moves to
  /// today, and today's adherence entry is recomputed. Past days are not back-filled.
  void checkDayRollover({bool notify = true}) {
    final today = _dayKey(now);
    if (_prefs.getString(kLastScheduleDate) == today) return;
    for (final dose in todaySchedule) {
      dose.isTaken = false;
      dose.takenAt = null;
      dose.scheduledTime = atTimeOn(now, dose.scheduledTime.hour, dose.scheduledTime.minute);
    }
    updateAdherence();
    _write(kSchedule, todaySchedule);
    _write(kStats, adherenceStats);
    _prefs.setString(kLastScheduleDate, today);
    if (notify) notifyListeners();
  }

  // MARK: - Queries

  Medicine? medicineById(String id) {
    for (final m in medicines) {
      if (m.id == id) return m;
    }
    return null;
  }

  /// `nextMedicine()` (DataStore.swift:217-219).
  ScheduledDose? nextMedicine() {
    for (final d in todaySchedule) {
      if (!d.isTaken) return d;
    }
    return todaySchedule.isEmpty ? null : todaySchedule.first;
  }

  // MARK: - Medication actions

  /// `toggleDoseTaken` (DataStore.swift:222-246).
  void toggleDoseTaken(String doseId) {
    final index = todaySchedule.indexWhere((d) => d.id == doseId);
    if (index < 0) return;
    final dose = todaySchedule[index];
    final wasTaken = dose.isTaken;
    dose.isTaken = !dose.isTaken;
    dose.takenAt = dose.isTaken ? now : null;

    final med = medicineById(dose.medicineId);
    if (med != null) {
      if (!wasTaken) {
        med.stockCount = (med.stockCount - dose.quantityPerDose(fallback: 1)).clamp(0, 1 << 31);
        if (med.isLowStock) _addLowStockNotification(med);
      } else {
        med.stockCount += dose.quantityPerDose(fallback: 1);
      }
    }
    Haptics.success();
    updateAdherence();
    _write(kSchedule, todaySchedule);
    _write(kMedicines, medicines);
    _write(kNotifications, notifications);
    _write(kStats, adherenceStats);
    notifyListeners();
  }

  /// `markAllDosesTaken` (DataStore.swift:248-261), with fix Q5 (a): stock goes down by each
  /// dose's quantity and raises the low-stock alert, exactly like [toggleDoseTaken].
  /// (Swift subtracted 1 per dose and never raised the alert.)
  void markAllDosesTaken() {
    for (final dose in todaySchedule) {
      if (dose.isTaken) continue;
      dose.isTaken = true;
      dose.takenAt = now;
      final med = medicineById(dose.medicineId);
      if (med != null) {
        med.stockCount = (med.stockCount - dose.quantityPerDose(fallback: 1)).clamp(0, 1 << 31);
        if (med.isLowStock) _addLowStockNotification(med);
      }
    }
    Haptics.success();
    updateAdherence();
    _write(kSchedule, todaySchedule);
    _write(kMedicines, medicines);
    _write(kNotifications, notifications);
    _write(kStats, adherenceStats);
    notifyListeners();
  }

  /// `refillMedicine` (DataStore.swift:263-275).
  void refillMedicine(String medicineId, {int amount = 30}) {
    final med = medicineById(medicineId);
    if (med == null) return;
    med.stockCount += amount;
    if (med.isExpiringSoon(now) || med.isExpired(now)) med.expiryDate = addMonths(now, 6);
    notifications.removeWhere((n) => n.relatedMedicineId == medicineId && n.type == NotificationType.lowStock);
    unreadNotificationsCount = notifications.where((n) => !n.isRead).length;
    Haptics.success();
    _write(kMedicines, medicines);
    _write(kNotifications, notifications);
    notifyListeners();
  }

  /// `deleteMedicine` (DataStore.swift:277-283). As in Swift, the unread counter is not recomputed here.
  void deleteMedicine(String id) {
    medicines.removeWhere((m) => m.id == id);
    todaySchedule.removeWhere((d) => d.medicineId == id);
    notifications.removeWhere((n) => n.relatedMedicineId == id);
    Haptics.medium();
    updateAdherence();
    _saveAll();
    notifyListeners();
  }

  /// `addMedicine` (DataStore.swift:325-364): one medicine plus one daily dose at [time].
  /// The OS reminder (`scheduleMedicineReminder`, :351-355) is added with notifications in slice S13.
  void addMedicine({
    required String name,
    required String dosage,
    required MedicineForm form,
    required int quantity,
    required MealTiming timing,
    required DateTime time,
    required String memberName,
  }) {
    final med = Medicine(
      name: name,
      dosage: dosage,
      form: form,
      quantityPerDose: quantity,
      timing: timing,
      assignedMemberName: memberName,
      stockCount: 30,
      refillThreshold: 5,
      expiryDate: addMonths(now, 12),
      batchNumber: 'MR-${1000 + _random.nextInt(9000)}', // Int.random(in: 1000...9999)
    );
    medicines.add(med);

    todaySchedule.add(ScheduledDose(
      medicineId: med.id,
      medicineName: '$name $dosage',
      doseDescription: '$quantity ${form.value} • ${timing.value}',
      scheduledTime: time,
      assignedMemberName: memberName,
    ));
    todaySchedule.sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));

    for (final member in familyMembers) {
      if (member.name == memberName) {
        member.medicationsCount += 1;
        break; // firstIndex(where:)
      }
    }

    Haptics.success();
    updateAdherence();
    _write(kMedicines, medicines);
    _write(kSchedule, todaySchedule);
    _write(kFamily, familyMembers);
    _write(kStats, adherenceStats);
    notifyListeners();
  }

  final _random = Random();

  /// `addLowStockNotification` (DataStore.swift:366-377).
  void _addLowStockNotification(Medicine medicine) {
    final exists = notifications.any((n) => n.relatedMedicineId == medicine.id && n.type == NotificationType.lowStock);
    if (exists) return;
    notifications.insert(
      0,
      AppNotification(
        title: 'Low Stock: ${medicine.name}',
        message: 'Only ${medicine.stockCount} pills left! Tap 1-Tap Quick Refill to replenish stock.',
        type: NotificationType.lowStock,
        timestamp: now,
        relatedMedicineId: medicine.id,
      ),
    );
    unreadNotificationsCount += 1;
  }

  // MARK: - Adherence (DataStore.swift:497-525)

  double overallAdherencePercentage() {
    final taken = adherenceStats.fold<int>(0, (s, e) => s + e.takenCount);
    final total = adherenceStats.fold<int>(0, (s, e) => s + e.totalCount);
    return total > 0 ? taken / total * 100 : 100;
  }

  void updateAdherence() {
    final taken = todaySchedule.where((d) => d.isTaken).length;
    final total = todaySchedule.length;
    final todayShort = DateFormat('EEE').format(now);
    var index = adherenceStats.indexWhere((s) => s.dayShort == todayShort || s.dayShort == 'Today');
    if (index < 0) index = adherenceStats.length - 1;
    if (index < 0) return;
    adherenceStats[index].takenCount = taken;
    adherenceStats[index].totalCount = total > 1 ? total : 1;
  }
}
