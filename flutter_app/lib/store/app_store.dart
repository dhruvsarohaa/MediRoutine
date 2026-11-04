import 'dart:convert';
import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/i18n/language_manager.dart';
import '../core/platform/haptics.dart';
import '../core/platform/reminders.dart';
import '../core/sync/sync_service.dart';
import '../core/util/dates.dart';
import '../models/app_language.dart';
import '../models/app_notification.dart';
import '../models/doctor.dart';
import '../models/emergency_contact.dart';
import '../models/family_member.dart';
import '../models/insurance_policy.dart';
import '../models/diet_plan.dart';
import '../models/medical_document.dart';
import '../models/medicine.dart';
import '../models/scheduled_dose.dart';
import '../features/scanner/scanner_models.dart';
import '../models/vital.dart';
import '../models/voice_interaction.dart';
import '../models/wristband.dart';
import '../models/welfare.dart';
import 'welfare_seed_data.dart';
import 'seed_data.dart';
import 'seed_documents.dart';
import 'seed_insurance.dart';

/// The app state, ported from `DataStore: ObservableObject` (ViewModels/DataStore.swift).
/// Collections are persisted as JSON under the same `mr_*` keys the Swift app uses with UserDefaults.
class AppStore extends ChangeNotifier {
  AppStore(this._prefs, {DateTime Function()? clock, Random? random})
    : _clock = clock ?? DateTime.now,
      _random = random ?? Random() {
    final w = seedWristbands(_clock());
    connectedWristband = w.connected;
    availableWristbands = w.available;
  }

  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  static const kMedicines = 'mr_medicines';
  static const kSchedule = 'mr_todaySchedule';
  static const kFamily = 'mr_familyMembers';
  static const kStats = 'mr_adherenceStats';
  static const kNotifications = 'mr_notifications';
  static const kContacts = 'mr_emergencyContacts';
  static const kDoctors = 'mr_doctors';
  static const kAppointments = 'mr_appointments';
  static const kVitals = 'mr_vitals';
  static const kMedicalDocuments = 'mr_medicalDocuments';
  static const kInsurancePolicies = 'mr_insurancePolicies';
  static const kVoiceInteractions = 'mr_voiceInteractions';
  static const kLastScheduleDate =
      'mr_lastScheduleDate'; // new: day-rollover fix (Q5 b)

  List<Medicine> medicines = [];
  List<ScheduledDose> todaySchedule = [];
  List<FamilyMember> familyMembers = [];
  List<DayDoseStat> adherenceStats = [];
  List<AppNotification> notifications = [];
  List<EmergencyContact> emergencyContacts = [];
  List<Doctor> doctors = [];
  List<DoctorAppointment> appointments = [];
  List<VitalRecord> vitals = [];
  List<MedicalDocument> medicalDocuments = []; // screens: S6 (Vault)
  List<VoiceHealthInteraction> voiceInteractions = []; // newest first, as Swift
  List<HealthInsurancePolicy> insurancePolicies =
      []; // screens: S10 (Insurance)
  int unreadNotificationsCount = 3;
  final List<GovtHealthScheme> govtSchemes = kSchemeSeed
      .map((j) => GovtHealthScheme.fromJson(j))
      .toList();
  final List<MedicinePriceComparison> medicineSavings = kSavingsSeed
      .map((j) => MedicinePriceComparison.fromJson(j))
      .toList();
  final List<DietMealPlan> dietMealPlans = kMealSeed
      .map((j) => DietMealPlan.fromJson(j))
      .toList();

  // MARK: - Diet plans (personal plans made with Ask Voice, plus the editable sample)

  static const kDietPlans = 'mr_dietPlans';
  List<PersonalDietPlan> dietPlans = [];

  /// The sample plan, built from the source meal examples until it is edited.
  PersonalDietPlan get sampleDietPlan =>
      dietPlans.where((p) => p.isSample).firstOrNull ??
      PersonalDietPlan(
        id: PersonalDietPlan.sampleId,
        title: 'Sample plan',
        memberName: '',
        isSample: true,
        notes: 'Source meal examples; unverified (medical review).',
        meals: [
          for (final m in dietMealPlans)
            PlanMeal(
              name: m.mealTime,
              time: m.optimalTime,
              items: m.recommendedFoods,
              kcal: m.calories,
            ),
        ],
      );

  /// Personal plans (not the sample), newest first.
  List<PersonalDietPlan> get personalDietPlans =>
      dietPlans.where((p) => !p.isSample).toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

  PersonalDietPlan? dietPlanById(String id) => id == PersonalDietPlan.sampleId
      ? sampleDietPlan
      : dietPlans.where((p) => p.id == id).firstOrNull;

  /// Saves (adds or replaces) a plan. A person has one plan: a new one for the same person replaces it.
  void saveDietPlan(PersonalDietPlan plan) {
    dietPlans.removeWhere(
      (p) =>
          p.id == plan.id ||
          (!plan.isSample &&
              !p.isSample &&
              p.memberName.toLowerCase() == plan.memberName.toLowerCase()),
    );
    dietPlans.add(plan);
    _write(kDietPlans, dietPlans);
    notifyListeners();
  }

  void deleteDietPlan(String id) {
    dietPlans.removeWhere((p) => p.id == id);
    _write(kDietPlans, dietPlans);
    notifyListeners();
  }

  DateTime get now => _clock();

  // MARK: - Navigation (DataStore.swift:8). Not persisted, as in Swift.

  int _selectedTab = 0;
  int get selectedTab => _selectedTab;
  set selectedTab(int value) {
    if (_selectedTab == value) return;
    _selectedTab = value;
    notifyListeners();
  }

  // MARK: - Preferences (DataStore.swift:9-31, persisted by savePreferences :594-602)

  static const kDarkMode = 'mr_isDarkMode';
  static const kLanguage = 'mr_language';
  static const kUserName = 'mr_userName';
  static const kUserEmail = 'mr_userEmail';
  static const kBloodGroup = 'mr_userBloodGroup';
  static const kAllergies = 'mr_userAllergies';
  static const kEmergencyNotes = 'mr_emergencyNotes';
  static const kOnboarded = 'mr_onboarded';
  static const kUserPhone = 'mr_userPhone';
  static const kUserAge = 'mr_userAge';
  static const kUserHeight = 'mr_userHeightCm';
  static const kUserWeight = 'mr_userWeightKg';
  static const kUserConditions = 'mr_userConditions';

  bool _isDarkMode = false;
  AppLanguage _currentLanguage = AppLanguage.english;
  String _userName = 'Ayush';
  // Real values from onboarding (and Profile edits); empty until then, never invented.
  String _userEmail = '';
  String _userPhone = '';
  String _userBloodGroup = '';
  String _userAllergies = '';
  String _emergencyNotes = '';

  // MARK: - This phone's person (onboarding)

  bool _onboarded = false;
  int? userAge;
  double? userHeightCm;
  double? userWeightKg;

  /// Health issues chosen at onboarding, e.g. ['Diabetes', 'High BP'].
  List<String> userConditions = [];

  /// False until this phone's person has told the app who they are.
  bool get onboarded => _onboarded;

  /// First launch: who uses this phone. Not in a family yet: the sample "You" profile becomes this
  /// person (with its medicines). In a family: this person is added to (or updated in) the shared list;
  /// other people's entries are not touched.
  void completeOnboarding({
    required String name,
    required int age,
    String email = '',
    String phone = '',
    String bloodGroup = '',
    double? heightCm,
    double? weightKg,
    List<String> conditions = const [],
    String? allergies,
  }) {
    final newName = name.trim();
    final oldName = _userName;
    final condition = conditions.isEmpty ? 'General' : conditions.join(', ');
    final inFamily = _sync.familyCode != null;
    bool named(FamilyMember m, String n) =>
        m.name.trim().toLowerCase() == n.toLowerCase();
    // Alone: the sample "You" person (or this phone's earlier name). In a family: only an entry that
    // already has this person's name; anyone else's entry is left alone.
    final self = inFamily
        ? familyMembers.where((m) => named(m, newName)).firstOrNull
        : familyMembers
              .where((m) => m.relation == 'You' || named(m, oldName))
              .firstOrNull;
    if (self == null) {
      addFamilyMember(
        name: newName,
        relation: inFamily ? 'Family' : 'You',
        age: age,
        condition: condition,
        phone: phone.trim(),
      );
    } else {
      if (self.name != newName) {
        // The sample person becomes this person: their medicines and doses follow.
        for (final m in medicines) {
          if (m.assignedMemberName == self.name) m.assignedMemberName = newName;
        }
        for (final d in todaySchedule) {
          if (d.assignedMemberName == self.name) d.assignedMemberName = newName;
        }
        self.name = newName;
      }
      self.age = age;
      self.primaryCondition = condition;
      if (phone.trim().isNotEmpty) self.phoneNumber = phone.trim();
      _write(kMedicines, medicines);
      _write(kSchedule, todaySchedule);
      _write(kFamily, familyMembers);
    }
    _userName = newName;
    _userEmail = email.trim();
    _userPhone = phone.trim();
    _userBloodGroup = bloodGroup.trim();
    if (allergies != null) _userAllergies = allergies.trim();
    userAge = age;
    userHeightCm = heightCm;
    userWeightKg = weightKg;
    userConditions = List.of(conditions);
    _onboarded = true;
    _savePreferences();
    notifyListeners();
  }

  /// A dose of this phone's person (Home shows only these; Schedule shows the family).
  bool isMyDose(ScheduledDose d) =>
      d.assignedMemberName.trim().toLowerCase() ==
      _userName.trim().toLowerCase();

  List<ScheduledDose> get myDoses => todaySchedule.where(isMyDose).toList();

  /// The next of this phone's person's doses not yet taken (else their first one).
  ScheduledDose? myNextDose() {
    final mine = myDoses;
    for (final d in mine) {
      if (!d.isTaken) return d;
    }
    return mine.isEmpty ? null : mine.first;
  }

  bool get isDarkMode => _isDarkMode;
  set isDarkMode(bool v) => _setPref(() => _isDarkMode = v);
  AppLanguage get currentLanguage => _currentLanguage;
  set currentLanguage(AppLanguage v) => _setPref(() => _currentLanguage = v);
  String get userName => _userName;
  set userName(String v) => _setPref(() => _userName = v);
  String get userEmail => _userEmail;
  set userEmail(String v) => _setPref(() => _userEmail = v);
  String get userPhone => _userPhone;

  /// For display where a value must show: real value, or that it is not set.
  String get bloodGroupLabel =>
      _userBloodGroup.trim().isEmpty ? 'Not set' : _userBloodGroup;
  String get allergiesLabel =>
      _userAllergies.trim().isEmpty ? 'None recorded' : _userAllergies;
  set userPhone(String v) => _setPref(() => _userPhone = v);
  String get userBloodGroup => _userBloodGroup;
  set userBloodGroup(String v) => _setPref(() => _userBloodGroup = v);
  String get userAllergies => _userAllergies;
  set userAllergies(String v) => _setPref(() => _userAllergies = v);
  String get emergencyNotes => _emergencyNotes;
  set emergencyNotes(String v) => _setPref(() => _emergencyNotes = v);

  void _setPref(void Function() change) {
    change();
    _savePreferences();
    notifyListeners();
  }

  void _savePreferences() {
    _prefs.setBool(kDarkMode, _isDarkMode);
    _prefs.setString(kUserName, _userName);
    _prefs.setString(kUserEmail, _userEmail);
    _prefs.setString(kBloodGroup, _userBloodGroup);
    _prefs.setString(kAllergies, _userAllergies);
    _prefs.setString(kEmergencyNotes, _emergencyNotes);
    _prefs.setString(kLanguage, _currentLanguage.value);
    _prefs.setBool(kOnboarded, _onboarded);
    _prefs.setString(kUserPhone, _userPhone);
    _prefs.setStringList(kUserConditions, userConditions);
    if (userAge != null) _prefs.setInt(kUserAge, userAge!);
    if (userHeightCm != null) _prefs.setDouble(kUserHeight, userHeightCm!);
    if (userWeightKg != null) _prefs.setDouble(kUserWeight, userWeightKg!);
  }

  void _loadPreferences() {
    if (_prefs.containsKey(kDarkMode)) {
      _isDarkMode = _prefs.getBool(kDarkMode) ?? false;
    }
    final lang = AppLanguage.fromValue(_prefs.getString(kLanguage));
    if (lang != null) _currentLanguage = lang;
    _userName = _prefs.getString(kUserName) ?? _userName;
    _onboarded = _prefs.getBool(kOnboarded) ?? false;
    _userPhone = _prefs.getString(kUserPhone) ?? _userPhone;
    userAge = _prefs.getInt(kUserAge);
    userHeightCm = _prefs.getDouble(kUserHeight);
    userWeightKg = _prefs.getDouble(kUserWeight);
    userConditions = _prefs.getStringList(kUserConditions) ?? [];
    _userEmail = _prefs.getString(kUserEmail) ?? _userEmail;
    _userBloodGroup = _prefs.getString(kBloodGroup) ?? _userBloodGroup;
    _userAllergies = _prefs.getString(kAllergies) ?? _userAllergies;
    _emergencyNotes = _prefs.getString(kEmergencyNotes) ?? _emergencyNotes;
  }

  /// `tr(_:)` (DataStore.swift:202-204).
  String tr(String key) => LanguageManager.translate(key, _currentLanguage);

  /// `greeting()` (DataStore.swift:206-215).
  String greeting() {
    final hour = now.hour;
    if (hour < 12) return tr('Good Morning');
    if (hour < 17) return tr('Good Afternoon');
    return tr('Good Evening');
  }

  // MARK: - Load / seed

  /// `loadData()` (DataStore.swift:670-766), with fix Q5 (c): only collections that were
  /// **never saved** are seeded. A list the user emptied stays empty. (Swift reseeded every
  /// collection whenever any one was missing or empty.)
  void load() {
    _loadPreferences();
    final seed = SeedData(now);
    medicines = _read(kMedicines, Medicine.fromJson) ?? seed.medicines;
    todaySchedule =
        _read(kSchedule, ScheduledDose.fromJson) ?? seed.todaySchedule;
    familyMembers = _read(kFamily, FamilyMember.fromJson) ?? seed.familyMembers;
    adherenceStats = _read(kStats, DayDoseStat.fromJson) ?? seed.adherenceStats;
    notifications =
        _read(kNotifications, AppNotification.fromJson) ?? seed.notifications;
    emergencyContacts =
        _read(kContacts, EmergencyContact.fromJson) ?? seed.emergencyContacts;
    doctors = _read(kDoctors, Doctor.fromJson) ?? seed.doctors;
    appointments =
        _read(kAppointments, DoctorAppointment.fromJson) ?? seed.appointments;
    vitals = _read(kVitals, VitalRecord.fromJson) ?? seed.vitals;
    medicalDocuments =
        _read(kMedicalDocuments, MedicalDocument.fromJson) ??
        seedMedicalDocuments(now);
    voiceInteractions =
        _read(kVoiceInteractions, VoiceHealthInteraction.fromJson) ??
        seedVoiceInteractions(now);
    insurancePolicies =
        _read(kInsurancePolicies, HealthInsurancePolicy.fromJson) ??
        seedInsurancePolicies(now);
    dietPlans = _read(kDietPlans, PersonalDietPlan.fromJson) ?? [];
    _saveAll();
    if (!_prefs.containsKey(kLastScheduleDate)) {
      _prefs.setString(kLastScheduleDate, _dayKey(now));
    }
    checkDayRollover(notify: false);
    unreadNotificationsCount = notifications.where((n) => !n.isRead).length;
    _syncReminders();
  }

  List<T>? _read<T>(String key, T Function(Map<String, dynamic>) fromJson) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      return (jsonDecode(raw) as List)
          .map((e) => fromJson(e as Map<String, dynamic>))
          .toList();
    } on Object {
      return null; // unreadable data is treated as never saved
    }
  }

  void _write(String key, List<dynamic> items) {
    final json = [for (final e in items) e.toJson() as Map<String, dynamic>];
    _prefs.setString(key, jsonEncode(json));
    // Every save of a shared collection goes to the family too (not while applying their change).
    final shared = syncedCollections[key];
    if (shared != null && !_applyingRemote) _sync.push(shared, json);
  }

  // MARK: - Family sync (SyncService)

  SyncService _sync = NoopSyncService();
  SyncService get sync => _sync;
  bool _applyingRemote = false;

  /// Connects family sync. Changes saved on this phone are sent to the family, and changes from other
  /// phones are applied here (and shown as a notification when someone takes a dose).
  Future<void> attachSync(SyncService service) async {
    _sync.removeListener(notifyListeners);
    _sync = service;
    _sync.addListener(notifyListeners);
    await service.start(onRemote: applyRemoteChange);
  }

  /// Creates a family from what this phone holds and returns its invite code.
  Future<String> createFamily() async {
    final code = await _sync.createFamily({
      for (final e in syncedCollections.entries) e.value: _jsonOf(e.key),
    });
    notifyListeners();
    return code;
  }

  /// Joins a family: this phone's medicines, schedule, family members and emergency contacts are
  /// replaced by the family's.
  Future<void> joinFamily(String code) async {
    final remote = await _sync.joinFamily(code);
    _applyingRemote = true;
    try {
      medicines = _decode(remote['medicines'], Medicine.fromJson);
      todaySchedule = _decode(remote['schedule'], ScheduledDose.fromJson)
        ..sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));
      familyMembers = _decode(remote['family'], FamilyMember.fromJson);
      emergencyContacts = _decode(
        remote['contacts'],
        EmergencyContact.fromJson,
      );
      updateAdherence();
      _write(kMedicines, medicines);
      _write(kSchedule, todaySchedule);
      _write(kFamily, familyMembers);
      _write(kContacts, emergencyContacts);
      // Diet plans: the family's plans, plus this phone's own for people the family has none for.
      final theirs = _decode(remote['diet'], PersonalDietPlan.fromJson);
      final keep = dietPlans.where(
        (mine) =>
            !mine.isSample &&
            !theirs.any(
              (t) =>
                  t.memberName.toLowerCase() == mine.memberName.toLowerCase(),
            ),
      );
      dietPlans = [...theirs, ...keep];
      _write(kDietPlans, dietPlans);
    } finally {
      _applyingRemote = false;
    }
    // This phone's own plans that the family did not have are sent to it.
    _sync.push('diet', _jsonOf(kDietPlans));
    notifyListeners();
  }

  /// True when [m] is the person using this phone (their name matches this phone's name).
  bool isThisPhone(FamilyMember m) =>
      m.name.trim().toLowerCase() == userName.trim().toLowerCase();

  /// "Name (relation)", where "You" belongs only to this phone's person. The family list is shared,
  /// so the seed's "Ayush (You)" must not read "You" on everyone's phone.
  String memberLabel(FamilyMember m) {
    if (isThisPhone(m)) return '${m.name} (You)';
    return '${m.name} (${m.relation == 'You' ? 'Family' : m.relation})';
  }

  /// Puts this phone's person in the shared family list if they are not in it yet, so the other
  /// phones see them.
  void ensureThisPhoneInFamily() {
    if (userName.trim().isEmpty || familyMembers.any(isThisPhone)) return;
    addFamilyMember(
      name: userName.trim(),
      relation: 'Family',
      age: userAge ?? 0,
      condition: userConditions.isEmpty ? 'General' : userConditions.join(', '),
      phone: userPhone,
    );
  }

  static const kDemoFamilyRemoved = 'mr_demoFamilyRemoved';

  /// The sample family that came with the app (seed_data.dart): name, relation, age.
  static const _demoMembers = {
    ('Rohan', 'Father', 58),
    ('Sunita', 'Mother', 52),
    ('Aarav', 'Brother', 10),
  };

  /// Owner decision (2026-11-03): real family sync replaces the sample family. Once per phone, removes
  /// the sample members, their medicines and doses, and the sample "Rohan" emergency contact, here and
  /// in the family's cloud copy. Only exact sample entries are touched (name, relation and age; the
  /// contact by its sample number), so real people with the same first name stay.
  void removeDemoFamilyOnce() {
    if (_prefs.getBool(kDemoFamilyRemoved) ?? false) return;
    final demo = familyMembers
        .where((m) => _demoMembers.contains((m.name, m.relation, m.age)))
        .toList();
    final names = {for (final m in demo) m.name};
    final meds = medicines
        .where((m) => names.contains(m.assignedMemberName))
        .toList();
    final medIds = {for (final m in meds) m.id};
    final doses = todaySchedule
        .where(
          (d) =>
              medIds.contains(d.medicineId) ||
              names.contains(d.assignedMemberName),
        )
        .toList();
    final contacts = emergencyContacts
        .where((c) => c.name == 'Rohan' && c.phone == '+91 98200 11223')
        .toList();

    familyMembers.removeWhere(demo.contains);
    medicines.removeWhere(meds.contains);
    todaySchedule.removeWhere(doses.contains);
    emergencyContacts.removeWhere(contacts.contains);
    _sync.remove('family', [for (final m in demo) m.id]);
    _sync.remove('medicines', medIds);
    _sync.remove('schedule', [for (final d in doses) d.id]);
    _sync.remove('contacts', [for (final c in contacts) c.id]);

    updateAdherence();
    _write(kFamily, familyMembers);
    _write(kMedicines, medicines);
    _write(kSchedule, todaySchedule);
    _write(kContacts, emergencyContacts);
    _prefs.setBool(kDemoFamilyRemoved, true);
    notifyListeners();
  }

  Future<void> leaveFamily() async {
    await _sync.leaveFamily();
    notifyListeners();
  }

  List<Map<String, dynamic>> _jsonOf(String key) {
    final list = switch (key) {
      kMedicines => medicines,
      kSchedule => todaySchedule,
      kFamily => familyMembers,
      kDietPlans => dietPlans,
      _ => emergencyContacts,
    };
    return [
      for (final e in list) (e as dynamic).toJson() as Map<String, dynamic>,
    ];
  }

  List<T> _decode<T>(
    List<Map<String, dynamic>>? records,
    T Function(Map<String, dynamic>) fromJson,
  ) => [for (final r in records ?? const []) fromJson(r)];

  /// Applies records that changed on another phone.
  @visibleForTesting
  void applyRemoteChange(RemoteChange c) {
    _applyingRemote = true;
    final taken = <String>[];
    try {
      switch (c.collection) {
        case 'medicines':
          _merge(medicines, c, Medicine.fromJson, (m) => m.id, kMedicines);
        case 'schedule':
          final before = {for (final d in todaySchedule) d.id: d.isTaken};
          _merge(
            todaySchedule,
            c,
            ScheduledDose.fromJson,
            (d) => d.id,
            kSchedule,
          );
          todaySchedule.sort(
            (a, b) => a.scheduledTime.compareTo(b.scheduledTime),
          );
          for (final d in todaySchedule) {
            if (d.isTaken && before[d.id] == false) {
              taken.add(
                '${d.takenByName ?? d.assignedMemberName} took ${d.medicineName}',
              );
            }
          }
          updateAdherence();
        case 'family':
          _merge(familyMembers, c, FamilyMember.fromJson, (m) => m.id, kFamily);
        case 'contacts':
          _merge(
            emergencyContacts,
            c,
            EmergencyContact.fromJson,
            (e) => e.id,
            kContacts,
          );
        case 'diet':
          _merge(
            dietPlans,
            c,
            PersonalDietPlan.fromJson,
            (p) => p.id,
            kDietPlans,
          );
        default:
          return;
      }
    } finally {
      _applyingRemote = false;
    }
    notifyListeners();
    if (!c.initial) {
      for (final text in taken) {
        unawaited(
          _reminders.showNow(
            id: reminderIdFor(text),
            title: 'Family update',
            body: text,
          ),
        );
      }
    }
  }

  void _merge<T>(
    List<T> local,
    RemoteChange c,
    T Function(Map<String, dynamic>) fromJson,
    String Function(T) idOf,
    String key,
  ) {
    for (final id in c.removedIds) {
      local.removeWhere((e) => idOf(e) == id);
    }
    final applied = <String, String>{};
    for (final record in c.upserts) {
      final item = fromJson(record);
      final i = local.indexWhere((e) => idOf(e) == idOf(item));
      if (i >= 0) {
        local[i] = item;
      } else {
        local.add(item);
      }
      applied[idOf(item)] = jsonEncode((item as dynamic).toJson());
    }
    _write(key, local);
    // What this phone now holds for these records, so they are not sent back.
    _sync.acknowledge(syncedCollections[key]!, applied);
  }

  void _saveAll() {
    _write(kMedicines, medicines);
    _write(kSchedule, todaySchedule);
    _write(kFamily, familyMembers);
    _write(kStats, adherenceStats);
    _write(kNotifications, notifications);
    _write(kContacts, emergencyContacts);
    _write(kDoctors, doctors);
    _write(kAppointments, appointments);
    _write(kVitals, vitals);
    _write(kMedicalDocuments, medicalDocuments);
    _write(kInsurancePolicies, insurancePolicies);
    _write(kVoiceInteractions, voiceInteractions);
  }

  // MARK: - Reminders (S13, NotificationManager.swift)

  ReminderService _reminders = NoopReminderService();
  ReminderStatus reminderStatus = ReminderStatus.unsupported;
  List<ReminderRequest> _lastReminders = const [];
  static const kReminderPermissionAsked = 'mr_reminderPermissionAsked';
  bool _reminderPermissionRequestInFlight = false;

  /// Connects the platform reminder service, then schedules every dose.
  Future<void> attachReminders(
    ReminderService service, {
    void Function(ReminderRequest due)? onDue,
  }) async {
    _reminders = service;
    await service.init(onResponse: handleReminderResponse, onDue: onDue);
    reminderStatus = await service.status();
    _syncReminders(force: true);
    notifyListeners();
  }

  /// Asks for notification (and exact alarm) permission, then re-schedules.
  Future<void> requestReminderPermission() async {
    reminderStatus = await _reminders.requestPermission();
    _syncReminders(force: true);
    notifyListeners();
  }

  /// Called on app resume so alarms reflect today's schedule and current permission state.
  Future<void> refreshReminders() async {
    reminderStatus = await _reminders.status();
    _syncReminders(force: true);
    notifyListeners();
  }

  /// The first scheduled medicine asks for notification permission explicitly. Stock-only/SOS
  /// medicines do not trigger a permission request because they create no dose reminder.
  void _requestPermissionForFirstScheduledDose() {
    if (_reminderPermissionRequestInFlight ||
        _prefs.getBool(kReminderPermissionAsked) == true ||
        buildReminders().isEmpty) {
      return;
    }
    _reminderPermissionRequestInFlight = true;
    unawaited(() async {
      try {
        final current = await _reminders.status();
        reminderStatus = current;
        if (current.permission == ReminderPermission.denied &&
            !current.inTabOnly) {
          await _prefs.setBool(kReminderPermissionAsked, true);
          await requestReminderPermission();
        }
      } finally {
        _reminderPermissionRequestInFlight = false;
      }
    }());
  }

  /// `scheduleAllUpcomingDoses` (:158-165): one daily reminder per dose. A dose already taken
  /// today starts tomorrow, so it does not nag after you took it (Swift did not skip it).
  List<ReminderRequest> buildReminders() {
    final out = <ReminderRequest>[];
    for (final dose in todaySchedule) {
      final med = medicineById(dose.medicineId);
      if (med == null) continue;
      out.add(
        ReminderRequest(
          id: reminderIdFor(dose.id),
          doseId: dose.id,
          medicineId: med.id,
          medicineName: med.name,
          // Swift body: "Routine adherence protects your vital health. Take with water."
          title: '💊 Time for your ${med.name} (${med.dosage})',
          body:
              '${dose.timeString} • ${dose.doseDescription}. Tap Taken or Skip.',
          hour: dose.scheduledTime.hour,
          minute: dose.scheduledTime.minute,
          startTomorrow: dose.isTaken,
        ),
      );
    }
    return out;
  }

  void _syncReminders({bool force = false}) {
    final next = buildReminders();
    if (!force && listEquals(next, _lastReminders)) return;
    _lastReminders = next;
    unawaited(_reminders.scheduleAll(next));
  }

  @override
  void notifyListeners() {
    super.notifyListeners();
    _syncReminders();
  }

  /// "Fire Real Notification (2s)" / "Test Push" (`sendImmediateDoseAlert`, :55-90): a reminder for
  /// the next pending dose after [delay]. Swift's text claimed "optimal therapeutic blood levels".
  Future<void> fireTestReminder({
    Duration delay = const Duration(seconds: 2),
  }) async {
    final next = nextMedicine();
    final med = next == null ? null : medicineById(next.medicineId);
    final doseId = next?.id ?? newId();
    final name = next?.medicineName ?? 'Metformin 500 mg';
    await _reminders.fireTest(
      ReminderRequest(
        id: reminderIdFor('test-$doseId'),
        doseId: doseId,
        medicineId: med?.id ?? '',
        medicineName: name,
        title: '💊 Medicine Due Now: $name',
        body: next == null
            ? 'This is a test reminder. Choose Taken or Skip.'
            : '${next.doseDescription}. This is a test reminder. Choose Taken or Skip.',
        hour: now.hour,
        minute: now.minute,
      ),
      delay,
    );
    reminderStatus = await _reminders.status();
    notifyListeners();
  }

  /// `handleNotificationDoseAction` (DataStore.swift:153-196), with two fixes. Swift acted on the
  /// **first pending dose** when the id was not found (it could mark a different medicine as
  /// taken); here an unknown dose is ignored. Swift's Skip also un-took a dose that was already
  /// taken; here Skip never changes a taken dose.
  void handleReminderResponse(ReminderResponse r) {
    if (r.action == ReminderAction.open) {
      selectedTab = 1; // tapping the reminder opens the schedule
      return;
    }
    final index = todaySchedule.indexWhere((d) => d.id == r.doseId);
    if (index < 0) return;
    final dose = todaySchedule[index];
    if (r.action == ReminderAction.taken) {
      if (dose.isTaken) return;
      toggleDoseTaken(dose.id);
      notifications.insert(
        0,
        AppNotification(
          title: 'Dose Taken: ${dose.medicineName}',
          message:
              'Marked as taken from the reminder. Current stock: ${medicineById(dose.medicineId)?.stockCount ?? 0} pills.',
          type: NotificationType.doseReminder,
          timestamp: now,
          relatedMedicineId: dose.medicineId,
        ),
      );
      unreadNotificationsCount++;
      Haptics.success();
    } else {
      notifications.insert(
        0,
        AppNotification(
          title: 'Dose Skipped: ${dose.medicineName}',
          message: 'Marked as skipped from the reminder.',
          type: NotificationType.healthAlert,
          timestamp: now,
          relatedMedicineId: dose.medicineId,
        ),
      );
      unreadNotificationsCount++;
      Haptics.warning();
    }
    _write(kNotifications, notifications);
    notifyListeners();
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
      dose.takenByName = null;
      dose.scheduledTime = atTimeOn(
        now,
        dose.scheduledTime.hour,
        dose.scheduledTime.minute,
      );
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

  /// `latestVital(for:)` (DataStore.swift:449-451): first record of the type (newest first).
  VitalRecord? latestVital(VitalType type) {
    for (final v in vitals) {
      if (v.type == type) return v;
    }
    return null;
  }

  /// Voice assistant history (`onInteraction`, VoiceHealthAssistantView.swift:176-179): newest first.
  void addVoiceInteraction(VoiceHealthInteraction interaction) {
    voiceInteractions.insert(0, interaction);
    interaction.isEmergencyWarning ? Haptics.warning() : Haptics.success();
    _write(kVoiceInteractions, voiceInteractions);
    notifyListeners();
  }

  /// `addVital` (DataStore.swift:380-392): status is calculated from the value, newest first.
  void addVital({
    required VitalType type,
    required double value,
    double? secondary,
    String notes = '',
  }) {
    vitals.insert(
      0,
      VitalRecord(
        type: type,
        value: value,
        secondaryValue: secondary,
        date: now,
        status: VitalRecord.calculateStatus(
          type: type,
          value: value,
          secondary: secondary,
        ),
        notes: notes,
      ),
    );
    Haptics.medium();
    _write(kVitals, vitals);
    notifyListeners();
  }

  /// `vitalsHistory(for:limit:)` (DataStore.swift:453-455): the newest [limit] records, oldest first.
  List<VitalRecord> vitalsHistory(VitalType type, {int limit = 7}) => vitals
      .where((v) => v.type == type)
      .take(limit)
      .toList()
      .reversed
      .toList();

  // MARK: - Simulated wearable (DataStore.swift:95-120, :394-447)
  //
  // There is no Bluetooth/HealthKit here, in Swift or Flutter. Unlike Swift, a simulated sync
  // never writes into the vitals history (your decision): it only moves the demo numbers.

  late SmartWristbandDevice connectedWristband;
  late List<SmartWristbandDevice> availableWristbands;
  bool isWristbandSyncing = false;
  Timer? _syncTimer;

  /// `syncWristbandTelemetryNow`: after 0.9 s the demo device gets new jittered numbers.
  void syncWristbandTelemetryNow() {
    isWristbandSyncing = true;
    Haptics.medium();
    notifyListeners();
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(milliseconds: 900), () {
      final w = connectedWristband;
      w.lastSyncDate = now;
      w.liveHeartRate = (72 + _random.nextInt(5))
          .toDouble(); // Double.random(in: 72...76).rounded()
      w.dailySteps += 40 + _random.nextInt(81); // Int.random(in: 40...120)
      w.liveSpO2 =
          (980 + _random.nextInt(11)) / 10; // 98.0...99.0 to one decimal
      isWristbandSyncing = false;
      Haptics.success();
      notifyListeners();
    });
  }

  /// `connectDefaultWristband` (:419-427).
  void connectDefaultWristband() {
    connectedWristband.isConnected = true;
    connectedWristband.lastSyncDate = now;
    Haptics.success();
    syncWristbandTelemetryNow();
  }

  /// `connectWristband(device:)` (:429-443): the chosen device becomes the connected one and the
  /// previous one goes to the top of the list, disconnected.
  void connectWristband(SmartWristbandDevice device) {
    final old = connectedWristband.copy()..isConnected = false;
    final idx = availableWristbands.indexWhere((d) => d.id == device.id);
    if (idx != -1) {
      final selected = availableWristbands[idx].copy()..isConnected = true;
      connectedWristband = selected;
      availableWristbands
        ..removeAt(idx)
        ..insert(0, old);
    }
    Haptics.success();
    syncWristbandTelemetryNow();
  }

  /// `disconnectWristband` (:445-448).
  void disconnectWristband() {
    connectedWristband.isConnected = false;
    notifyListeners();
  }

  void updateWristband(void Function(SmartWristbandDevice d) change) {
    change(connectedWristband);
    notifyListeners();
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    super.dispose();
  }

  /// "Reset to Default Demo Data" -> `loadMockData()` (DataStore.swift:768-1179): replaces
  /// medicines, schedule, family, vitals, adherence, emergency contacts, doctors, bookings and
  /// medical records. Notifications, insurance and preferences are left alone, as in Swift.
  void resetToDemoData() {
    final seed = SeedData(now);
    medicines = seed.medicines;
    todaySchedule = seed.todaySchedule;
    familyMembers = seed.familyMembers;
    vitals = seed.vitals;
    adherenceStats = seed.adherenceStats;
    emergencyContacts = seed.emergencyContacts;
    doctors = seed.doctors;
    appointments = seed.appointments;
    medicalDocuments = seedMedicalDocuments(now);
    _saveAll();
    Haptics.success();
    notifyListeners();
  }

  /// `nextMedicine()` (DataStore.swift:217-219).
  ScheduledDose? nextMedicine() {
    for (final d in todaySchedule) {
      if (!d.isTaken) return d;
    }
    return todaySchedule.isEmpty ? null : todaySchedule.first;
  }

  // MARK: - Family and emergency contacts (DataStore.swift:458-494)

  /// DataStore.swift:1474-1489: insert policy and notification, persist both collections.
  void addInsurancePolicy(HealthInsurancePolicy policy) {
    insurancePolicies.insert(0, policy);
    notifications.insert(
      0,
      AppNotification(
        title: 'Insurance Policy Added',
        message:
            '${policy.insurerName} (${policy.policyNumber}) saved on this device.',
        type: NotificationType.healthAlert,
        timestamp: now,
      ),
    );
    unreadNotificationsCount++;
    _write(kInsurancePolicies, insurancePolicies);
    _write(kNotifications, notifications);
    Haptics.success();
    notifyListeners();
  }

  void deleteInsurancePolicy(String id) {
    insurancePolicies.removeWhere((p) => p.id == id);
    _write(kInsurancePolicies, insurancePolicies);
    Haptics.medium();
    notifyListeners();
  }

  /// AddNewInsurancePolicySheet random TPA fallback, using the store's injected Random.
  String newInsuranceTpaId() => 'MA-${100000 + _random.nextInt(900000)}';

  /// Adds a family member and persists the collection under `mr_familyMembers`.
  void addFamilyMember({
    required String name,
    required String relation,
    required int age,
    required String condition,
    required String phone,
  }) {
    familyMembers.add(
      FamilyMember(
        name: name,
        relation: relation,
        age: age,
        primaryCondition: condition,
        notes: 'Regular routine checkup',
        medicationsCount: 0,
        phoneNumber: phone,
      ),
    );
    _write(kFamily, familyMembers);
    Haptics.success();
    notifyListeners();
  }

  /// Replaces the member with the same id (DataStore.swift:473-478).
  void updateFamilyMember(FamilyMember member) {
    final index = familyMembers.indexWhere((m) => m.id == member.id);
    if (index < 0) return;
    familyMembers[index] = member;
    _write(kFamily, familyMembers);
    Haptics.success();
    notifyListeners();
  }

  /// Removes a family member (DataStore.swift:480-483).
  void deleteFamilyMember(String id) {
    familyMembers.removeWhere((m) => m.id == id);
    _write(kFamily, familyMembers);
    Haptics.medium();
    notifyListeners();
  }

  /// The first contact is primary (DataStore.swift:486-490).
  void addEmergencyContact({
    required String name,
    required String relationship,
    required String phone,
  }) {
    emergencyContacts.add(
      EmergencyContact(
        name: name,
        relationship: relationship,
        phone: phone,
        isPrimary: emergencyContacts.isEmpty,
      ),
    );
    _write(kContacts, emergencyContacts);
    Haptics.success();
    notifyListeners();
  }

  /// Removes an emergency contact without reassigning primary (DataStore.swift:492-495).
  void deleteEmergencyContact(String id) {
    emergencyContacts.removeWhere((c) => c.id == id);
    _write(kContacts, emergencyContacts);
    Haptics.medium();
    notifyListeners();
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
    dose.takenByName = dose.isTaken ? userName : null;

    final med = medicineById(dose.medicineId);
    if (med != null) {
      if (!wasTaken) {
        med.stockCount = (med.stockCount - dose.quantityPerDose(fallback: 1))
            .clamp(0, 1 << 31);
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
      dose.takenByName = userName;
      final med = medicineById(dose.medicineId);
      if (med != null) {
        med.stockCount = (med.stockCount - dose.quantityPerDose(fallback: 1))
            .clamp(0, 1 << 31);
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
    if (med.isExpiringSoon(now) || med.isExpired(now)) {
      med.expiryDate = addMonths(now, 6);
    }
    notifications.removeWhere(
      (n) =>
          n.relatedMedicineId == medicineId &&
          n.type == NotificationType.lowStock,
    );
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

  // MARK: - Doctors (DataStore.swift:1181-1214)

  /// `bookAppointment`: moves the slot from open to booked, adds the appointment (date = now,
  /// as in Swift, whatever date the booking sheet showed) and a notification.
  /// The appointment keeps a copy of the doctor as he was before the slot moved (struct copy).
  void bookAppointment({
    required Doctor doctor,
    required String slot,
    required String reason,
    String patientName = 'Ayush',
  }) {
    final snapshot = doctor.copy();
    final idx = doctors.indexWhere((d) => d.id == doctor.id);
    if (idx >= 0) {
      doctors[idx].availableSlots.removeWhere((s) => s == slot);
      if (!doctors[idx].filledSlots.contains(slot)) {
        doctors[idx].filledSlots.add(slot);
      }
    }
    final prefix = doctor.specialty.length < 4
        ? doctor.specialty
        : doctor.specialty.substring(0, 4);
    final token = 'TOKEN-#${prefix.toUpperCase()}-${12 + _random.nextInt(37)}'; // Int.random(in: 12...48)
    appointments.insert(
      0,
      DoctorAppointment(
        doctor: snapshot,
        patientName: patientName,
        appointmentDate: now,
        timeSlot: slot,
        tokenNumber: token,
        status: AppointmentStatus.confirmed,
        reasonForVisit: reason.isEmpty ? 'Specialist Consultation' : reason,
        isVirtual: false,
      ),
    );
    notifications.insert(
      0,
      AppNotification(
        title: 'Appointment Booked: ${doctor.name}',
        message:
            'Slot $slot confirmed. Token #$token. Please report to ${doctor.roomNumber}, ${doctor.hospital}.',
        type: NotificationType.doctorAppointment,
        timestamp: now,
        relatedDoctorId: doctor.id,
      ),
    );
    unreadNotificationsCount += 1;
    Haptics.success();
    _write(kDoctors, doctors);
    _write(kAppointments, appointments);
    _write(kNotifications, notifications);
    notifyListeners();
  }

  // MARK: - Medical Vault (inserts at the top, as the Swift views do)

  void addMedicalDocument(MedicalDocument doc) {
    medicalDocuments.insert(0, doc);
    Haptics.success();
    _write(kMedicalDocuments, medicalDocuments);
    notifyListeners();
  }

  /// `generateDoctorShiftSummary` (DataStore.swift:532-591) with the over-claiming lines softened
  /// (your Q6 decision). Changes: "Verification: Encrypted & Patient-Authorized" -> "Source: ..."; the
  /// hard-coded "Chronic Conditions: Hypertension, Dust Allergy" line is removed; "VERIFIED MEDICAL
  /// VAULT RECORDS" -> "MEDICAL VAULT RECORDS"; "Verified by MediRoutine Biotech" -> "Generated by ...".
  String generateDoctorShiftSummary() {
    final generated = DateFormat.yMMMd().add_jm().format(now);
    final b = StringBuffer()
      ..writeln('==================================================')
      ..writeln('🏥 MEDIROUTINE HEALTH SUMMARY FOR YOUR DOCTOR')
      ..writeln('Generated: $generated')
      ..writeln('Source: Data you entered in the MediRoutine app')
      ..writeln('==================================================')
      ..writeln()
      ..writeln('👤 PATIENT BIODATA')
      ..writeln('• Name: $userName')
      ..writeln('• Blood Group: $bloodGroupLabel')
      ..writeln('• Email: $userEmail')
      ..writeln('• Known Drug Allergies: $allergiesLabel')
      ..writeln(
        '• Emergency Notes: ${emergencyNotes.trim().isEmpty ? 'None' : emergencyNotes}',
      )
      ..writeln()
      ..writeln('--------------------------------------------------')
      ..write('💊 CURRENT ACTIVE REGIMEN & PREVENTIVE DOSAGES');
    for (final med in medicines) {
      final form =
          med.form.value[0].toUpperCase() + med.form.value.substring(1);
      b.write(
        '\n• ${med.name} ${med.dosage} ($form)\n  Directions: ${med.instructions} | Timing: ${med.timing.value}\n'
        '  Batch: ${med.batchNumber} | ${med.expiryStatusString(now)}',
      );
    }
    b
      ..write('\n\n--------------------------------------------------\n')
      ..write('🩺 LATEST VITALS RECORDED');
    for (final type in VitalType.values) {
      final rec = latestVital(type);
      if (rec != null) {
        b.write(
          '\n• ${type.value}: ${rec.displayValue} ${type.unit} (${rec.status})',
        );
      }
    }
    b.write(
      '\n\n--------------------------------------------------\n📑 MEDICAL VAULT RECORDS',
    );
    for (final doc in medicalDocuments) {
      b.write(
        '\n• [${doc.category.value}] ${doc.title} (${doc.formattedDate}) - ${doc.doctorOrLabName}\n  Summary: ${doc.summary}',
      );
    }
    b.write(
      '\n\n--------------------------------------------------\n🚨 EMERGENCY CONTACTS',
    );
    for (final c in emergencyContacts) {
      b.write('\n• ${c.name} (${c.relationship}): ${c.phone}');
    }
    b.write(
      '\n\n==================================================\nEnd of summary • Generated by MediRoutine from data entered in the app\n',
    );
    return b.toString();
  }

  // MARK: - Notification Center actions (Views/NotificationCenterView.swift)

  /// Card "1-Tap Quick Refill" / "Reorder Fresh Batch" marks its notification read (:147-149).
  void markNotificationRead(String id) {
    for (final n in notifications) {
      if (n.id == id) n.isRead = true;
    }
    _write(kNotifications, notifications);
    notifyListeners();
  }

  /// "Dismiss" (:152-155). As in Swift, the unread counter is not recomputed.
  void dismissNotification(String id) {
    notifications.removeWhere((n) => n.id == id);
    Haptics.light();
    _write(kNotifications, notifications);
    notifyListeners();
  }

  /// "Clear All" (:170-174).
  void clearAllNotifications() {
    notifications.clear();
    unreadNotificationsCount = 0;
    Haptics.medium();
    _write(kNotifications, notifications);
    notifyListeners();
  }

  /// "Done" resets the bell badge (:181-183). The notifications themselves stay unread.
  void markNotificationsSeen() {
    unreadNotificationsCount = 0;
    notifyListeners();
  }

  /// Refill Stock sheet "+30 Refill" (:342-348): refill, then **always** set expiry to now + 6 months.
  void refillAndRenewBatch(String medicineId) {
    refillMedicine(medicineId, amount: 30);
    final med = medicineById(medicineId);
    if (med == null) return;
    med.expiryDate = addMonths(now, 6);
    _write(kMedicines, medicines);
    notifyListeners();
  }

  /// `addMedicine` (DataStore.swift:325-364): one medicine plus one daily dose at [time].
  /// The OS reminder is created by [notifyListeners] -> [_syncReminders].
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
      batchNumber:
          'MR-${1000 + _random.nextInt(9000)}', // Int.random(in: 1000...9999)
    );
    medicines.add(med);

    todaySchedule.add(
      ScheduledDose(
        medicineId: med.id,
        medicineName: '$name $dosage',
        doseDescription: '$quantity ${form.value} • ${timing.value}',
        scheduledTime: time,
        assignedMemberName: memberName,
      ),
    );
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
    _requestPermissionForFirstScheduledDose();
  }

  /// `addScheduledMedicine` (DataStore.swift:285-320): one dose per entry in [times]; an empty list
  /// stocks the medicine without scheduling anything (SOS medicines).
  void addScheduledMedicine({
    required String name,
    required String dosage,
    required MedicineForm form,
    required int quantity,
    required MealTiming timing,
    required List<DateTime> times,
    required String memberName,
    String notes = '',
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
      notes: notes,
      expiryDate: addMonths(now, 12),
      batchNumber: 'MR-${1000 + _random.nextInt(9000)}',
    );
    medicines.add(med);
    for (final time in times) {
      todaySchedule.add(
        ScheduledDose(
          medicineId: med.id,
          medicineName: '$name $dosage',
          doseDescription: '$quantity ${form.value} • ${timing.value}',
          scheduledTime: time,
          assignedMemberName: memberName,
        ),
      );
    }
    todaySchedule.sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));
    for (final member in familyMembers) {
      if (member.name == memberName) {
        member.medicationsCount += 1;
        break;
      }
    }
    Haptics.success();
    updateAdherence();
    _write(kMedicines, medicines);
    _write(kSchedule, todaySchedule);
    _write(kFamily, familyMembers);
    _write(kStats, adherenceStats);
    notifyListeners();
    if (times.isNotEmpty) _requestPermissionForFirstScheduledDose();
  }

  /// `importScannedMedicines` (AIPrescriptionScannerView.swift): the **ticked** medicines of a scan
  /// go to the schedule and stock for the app user, with one dose per dose slot at its reminder hour
  /// (medicines with no slots, e.g. "only when needed" or an unknown frequency, are stocked but not
  /// scheduled, never given a made-up time), plus a Prescription entry in the Medical Vault.
  /// Returns how many medicines were added.
  int importScannedPrescription(
    PrescriptionScan scan,
    List<ScannedMedicine> medicines,
  ) {
    final today = now;
    DateTime at(int hour) => DateTime(today.year, today.month, today.day, hour);
    var count = 0;
    for (final item in medicines) {
      addScheduledMedicine(
        name: item.name,
        dosage: item.dosage,
        form: item.form,
        quantity: 1,
        timing: item.timing,
        times: [for (final h in item.doseHours) at(h)],
        memberName: userName,
        notes: [
          if (item.frequencyText.isNotEmpty) item.frequencyText,
          if (item.duration.isNotEmpty) item.duration,
          if (item.notes.isNotEmpty) item.notes,
        ].join(' • '),
      );
      count++;
    }
    final title = scan.diagnosis.isNotEmpty
        ? scan.diagnosis
        : 'Scanned prescription';
    addMedicalDocument(
      MedicalDocument(
        title: 'Prescription - $title',
        category: DocumentCategory.prescription,
        doctorOrLabName: scan.doctorName.isEmpty ? 'Scanned' : scan.doctorName,
        date: today,
        summary: scan.advice.isNotEmpty
            ? scan.advice
            : 'Medicines: ${medicines.map((m) => m.name).join(', ')}',
        patientName: scan.patientName.isEmpty ? userName : scan.patientName,
        tags: ['Scanned', 'Active Rx', if (scan.clinic.isNotEmpty) scan.clinic],
        rawClinicalReportText: scan.transcript,
      ),
    );
    return count;
  }

  final Random _random;

  /// `addLowStockNotification` (DataStore.swift:366-377).
  void _addLowStockNotification(Medicine medicine) {
    final exists = notifications.any(
      (n) =>
          n.relatedMedicineId == medicine.id &&
          n.type == NotificationType.lowStock,
    );
    if (exists) return;
    notifications.insert(
      0,
      AppNotification(
        title: 'Low Stock: ${medicine.name}',
        message:
            'Only ${medicine.stockCount} pills left! Tap 1-Tap Quick Refill to replenish stock.',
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
    var index = adherenceStats.indexWhere(
      (s) => s.dayShort == todayShort || s.dayShort == 'Today',
    );
    if (index < 0) index = adherenceStats.length - 1;
    if (index < 0) return;
    adherenceStats[index].takenCount = taken;
    adherenceStats[index].totalCount = total > 1 ? total : 1;
  }
}
