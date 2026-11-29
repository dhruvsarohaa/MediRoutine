import 'package:intl/intl.dart';

import '../../../core/util/dates.dart';
import '../../../models/diet_plan.dart';
import '../../../models/medicine.dart';
import '../../../models/vital.dart';
import '../../../store/app_store.dart';

/// The fixed menu of actions the voice assistant may ask for (`TOOLS` in Backend/agent.py; keep the
/// names in sync). Reading runs at once; anything that changes data is described by [confirmation]
/// and only runs after the user says yes.
class AgentTools {
  AgentTools(this.store);

  final AppStore store;

  /// Set by `open_screen`; the voice sheet closes after the answer so the screen is visible.
  bool openedScreen = false;

  /// Set by `open_diet_plan`: the voice sheet closes and the Diet Plan sheet opens.
  String? openSheet;

  static const changing = {
    'mark_dose',
    'add_medicine',
    'refill_medicine',
    'add_family_member',
    'save_diet_plan',
    'update_diet_meal',
  };

  static const _tabs = {
    'home': 0,
    'schedule': 1,
    'doctors': 2,
    'vault': 3,
    'profile': 4,
    'family': 5,
  };

  bool needsConfirmation(String name) => changing.contains(name);

  /// The question shown before a change, e.g. "Mark Vitamin D3 1000 IU (12:30 PM) as taken?".
  /// Null when the request is not valid (unknown dose, missing values): the tool then reports the
  /// problem to the model instead of asking the user.
  String? confirmation(String name, Map<String, dynamic> a) {
    switch (name) {
      case 'mark_dose':
        final dose = _dose(a['dose_id']);
        if (dose == null) return null;
        final taken = a['taken'] != false;
        return taken
            ? 'Mark ${dose.medicineName} (${dose.timeString}) as taken?'
            : 'Mark ${dose.medicineName} (${dose.timeString}) as not taken?';
      case 'add_medicine':
        if (_addMedicineProblem(a) != null) return null;
        return 'Add ${a['name']} ${a['dosage']}: ${a['quantity']} ${a['form']}, '
            '${a['timing']}, every day at ${a['time']}, for ${a['member_name']}?';
      case 'refill_medicine':
        final med = store.medicineById('${a['medicine_id']}');
        final amount = _int(a['amount']);
        if (med == null || amount == null || amount <= 0) return null;
        return 'Add $amount to ${med.name} ${med.dosage} stock '
            '(now ${med.stockCount})?';
      case 'add_family_member':
        final name = '${a['name'] ?? ''}'.trim();
        if (name.isEmpty) return null;
        return 'Add $name (${a['relation'] ?? 'Family'}) to your family?';
      case 'save_diet_plan':
        final plan = _planFrom(a);
        if (plan == null) return null;
        final kcal = plan.totalKcal == null
            ? ''
            : ', about ${plan.totalKcal} kcal';
        return 'Save "${plan.title}" as ${plan.memberName}\'s diet plan '
            '(${plan.meals.length} meals$kcal, estimated)?';
      case 'update_diet_meal':
        final change = _mealChange(a);
        if (change == null) return null;
        final (plan, meal, remove) = change;
        final which = plan.isSample ? 'the sample plan' : '"${plan.title}"';
        return remove
            ? 'Remove ${meal.name} from $which?'
            : 'Change ${meal.name} in $which to: ${meal.items.join(', ')}?';
    }
    return null;
  }

  /// A plan from `save_diet_plan` arguments; null when there are no usable meals.
  PersonalDietPlan? _planFrom(Map<String, dynamic> a) {
    final meals = [
      for (final m in (a['meals'] as List?) ?? const [])
        if (m is Map) _meal(m.cast<String, dynamic>()),
    ].whereType<PlanMeal>().toList();
    if (meals.isEmpty) return null;
    final who = '${a['member_name'] ?? ''}'.trim();
    return PersonalDietPlan(
      title: '${a['title'] ?? ''}'.trim().isEmpty
          ? 'Diet plan'
          : '${a['title']}'.trim(),
      memberName: who.isEmpty ? store.userName : who,
      goal: '${a['goal'] ?? ''}'.trim(),
      dietType: '${a['diet_type'] ?? ''}'.trim(),
      cuisine: '${a['cuisine'] ?? ''}'.trim(),
      likes: _strings(a['likes']),
      dislikes: _strings(a['dislikes']),
      allergies: _strings(a['allergies']),
      notes: '${a['notes'] ?? ''}'.trim(),
      meals: meals,
    );
  }

  PlanMeal? _meal(Map<String, dynamic> m) {
    final items = _strings(m['items']);
    final name = '${m['name'] ?? ''}'.trim();
    if (items.isEmpty || name.isEmpty) return null;
    return PlanMeal(
      name: name,
      time: '${m['time'] ?? ''}'.trim(),
      items: items,
      kcal: _int(m['kcal']),
      proteinG: _int(m['protein_g']),
    );
  }

  /// The plan, the new meal, and whether it is removed, for `update_diet_meal`.
  (PersonalDietPlan, PlanMeal, bool)? _mealChange(Map<String, dynamic> a) {
    final id = '${a['plan_id'] ?? ''}';
    final plan = id == 'sample' || id == PersonalDietPlan.sampleId
        ? store.sampleDietPlan
        : store.dietPlanById(id);
    if (plan == null) return null;
    final name = '${a['meal_name'] ?? ''}'.trim();
    if (name.isEmpty) return null;
    final old = plan.meals
        .where((m) => m.name.toLowerCase() == name.toLowerCase())
        .firstOrNull;
    if (a['remove'] == true) {
      return old == null ? null : (plan, old, true);
    }
    final items = _strings(a['items']);
    if (items.isEmpty) return null;
    return (
      plan,
      PlanMeal(
        name: old?.name ?? name,
        time: '${a['time'] ?? old?.time ?? ''}'.trim(),
        items: items,
        kcal: _int(a['kcal']) ?? (a.containsKey('kcal') ? null : old?.kcal),
        proteinG:
            _int(a['protein_g']) ??
            (a.containsKey('protein_g') ? null : old?.proteinG),
      ),
      false,
    );
  }

  Map<String, dynamic> _planJson(PersonalDietPlan p) => {
    'id': p.isSample ? 'sample' : p.id,
    'title': p.title,
    'for': p.isSample ? 'sample (anyone)' : p.memberName,
    'goal': p.goal,
    'diet_type': p.dietType,
    'cuisine': p.cuisine,
    'likes': p.likes,
    'dislikes': p.dislikes,
    'allergies': p.allergies,
    'meals': [
      for (final m in p.meals)
        {
          'name': m.name,
          'time': m.time,
          'items': m.items,
          'kcal': m.kcal,
          'protein_g': m.proteinG,
        },
    ],
  };

  static List<String> _strings(Object? v) => [
    for (final s in (v is List ? v : const []))
      if ('$s'.trim().isNotEmpty) '$s'.trim(),
  ];

  /// Today's doses and the medicine list, sent with every question so the assistant can answer the
  /// most common questions without a tool round trip (`snapshot` in Backend/agent.py).
  Map<String, dynamic> snapshot() => {
    'today_schedule': run('get_today_schedule', const {}),
    'medicines': run('get_medicines', const {}),
  };

  /// Runs [name] and returns a JSON-able result for the model.
  Object? run(String name, Map<String, dynamic> a) {
    switch (name) {
      case 'get_today_schedule':
        return [
          for (final d in store.todaySchedule)
            {
              'id': d.id,
              'time': DateFormat('HH:mm').format(d.scheduledTime),
              'medicine': d.medicineName,
              'how': d.doseDescription,
              'for': d.assignedMemberName,
              'taken': d.isTaken,
              if (d.takenByName != null) 'taken_by': d.takenByName,
            },
        ];
      case 'get_medicines':
        return [
          for (final m in store.medicines)
            {
              'id': m.id,
              'name': m.name,
              'dosage': m.dosage,
              'form': m.form.value,
              'for': m.assignedMemberName,
              'pills_left': m.stockCount,
              'low_stock': m.isLowStock,
              'expiry': DateFormat('yyyy-MM-dd').format(m.expiryDate),
              'expiring_soon': m.isExpiringSoon(store.now),
            },
        ];
      case 'get_family_members':
        return [
          for (final m in store.familyMembers)
            {
              'name': m.name,
              'relation': store.isThisPhone(m) ? 'You' : m.relation,
              if (m.age > 0) 'age': m.age,
              'condition': m.primaryCondition,
            },
        ];
      case 'get_vitals':
        return [
          for (final type in VitalType.values)
            if (store.latestVital(type) case final v?)
              {
                'type': type.value,
                'value': v.displayValue,
                'unit': type.unit,
                'status': v.status,
                'date': DateFormat('yyyy-MM-dd HH:mm').format(v.date),
              },
        ];
      case 'get_documents':
        return [
          for (final d in store.medicalDocuments.take(20))
            {
              'title': d.title,
              'category': d.category.value,
              'date': DateFormat('yyyy-MM-dd').format(d.date),
              'by': d.doctorOrLabName,
              'summary': d.summary.length > 200
                  ? '${d.summary.substring(0, 200)}...'
                  : d.summary,
            },
        ];
      case 'get_doctor_summary':
        return {'summary': store.generateDoctorShiftSummary()};
      case 'open_screen':
        final tab = _tabs['${a['screen']}'];
        if (tab == null) return {'error': 'unknown screen'};
        store.selectedTab = tab;
        openedScreen = true;
        return {'status': 'opened', 'screen': a['screen']};
      case 'mark_dose':
        final dose = _dose(a['dose_id']);
        if (dose == null) return {'error': 'no dose with that id today'};
        final taken = a['taken'] != false;
        if (dose.isTaken != taken) store.toggleDoseTaken(dose.id);
        return {
          'status': 'done',
          'medicine': dose.medicineName,
          'taken': taken,
        };
      case 'add_medicine':
        final problem = _addMedicineProblem(a);
        if (problem != null) return {'error': problem};
        final time = _time('${a['time']}')!;
        store.addMedicine(
          name: '${a['name']}'.trim(),
          dosage: '${a['dosage']}'.trim(),
          form: MedicineForm.values.firstWhere((f) => f.value == a['form']),
          quantity: _int(a['quantity'])!,
          timing: MealTiming.values.firstWhere((t) => t.value == a['timing']),
          time: atTimeOn(store.now, time.$1, time.$2),
          memberName: '${a['member_name']}'.trim(),
        );
        return {'status': 'added'};
      case 'refill_medicine':
        final med = store.medicineById('${a['medicine_id']}');
        final amount = _int(a['amount']);
        if (med == null) return {'error': 'no medicine with that id'};
        if (amount == null || amount <= 0) {
          return {'error': 'amount must be positive'};
        }
        store.refillMedicine(med.id, amount: amount);
        return {'status': 'done', 'pills_left': med.stockCount};
      case 'add_family_member':
        final name = '${a['name'] ?? ''}'.trim();
        if (name.isEmpty) return {'error': 'name is required'};
        store.addFamilyMember(
          name: name,
          relation: '${a['relation'] ?? 'Family'}'.trim(),
          age: _int(a['age']) ?? 0,
          condition: '${a['condition'] ?? 'General'}'.trim(),
          phone: '${a['phone'] ?? ''}'.trim(),
        );
        return {'status': 'added'};
      case 'get_diet_plans':
        return {
          'plans': [for (final p in store.personalDietPlans) _planJson(p)],
          'sample': _planJson(store.sampleDietPlan),
        };
      case 'get_health_profile':
        final me = store.familyMembers.where(store.isThisPhone).firstOrNull;
        return {
          'name': store.userName,
          'allergies': store.userAllergies,
          'blood_group': store.userBloodGroup,
          'notes': store.emergencyNotes,
          if (me != null) 'main_condition': me.primaryCondition,
          'family': [
            for (final m in store.familyMembers)
              {'name': m.name, 'condition': m.primaryCondition},
          ],
        };
      case 'save_diet_plan':
        final plan = _planFrom(a);
        if (plan == null) {
          return {
            'error':
                'a plan needs meals with items; ask the user what is missing',
          };
        }
        store.saveDietPlan(plan);
        return {'status': 'saved', 'plan_id': plan.id};
      case 'update_diet_meal':
        final change = _mealChange(a);
        if (change == null) {
          return {
            'error':
                'unknown plan or meal, or no items given; read the plans first',
          };
        }
        final (plan, meal, remove) = change;
        final meals = [
          for (final m in plan.meals)
            if (m.name.toLowerCase() != meal.name.toLowerCase()) m,
        ];
        if (!remove) {
          final at = plan.meals.indexWhere(
            (m) => m.name.toLowerCase() == meal.name.toLowerCase(),
          );
          meals.insert(at < 0 ? meals.length : at, meal);
        }
        store.saveDietPlan(plan.copyWith(meals: meals));
        return {'status': 'changed'};
      case 'open_diet_plan':
        openSheet = 'diet';
        return {'status': 'opening'};
    }
    return {'error': 'unknown action $name'};
  }

  dynamic _dose(Object? id) {
    for (final d in store.todaySchedule) {
      if (d.id == '$id') return d;
    }
    return null;
  }

  String? _addMedicineProblem(Map<String, dynamic> a) {
    for (final k in ['name', 'dosage', 'member_name']) {
      if ('${a[k] ?? ''}'.trim().isEmpty) return '$k is missing; ask the user';
    }
    if (!MedicineForm.values.any((f) => f.value == a['form'])) {
      return 'form is missing or unknown; ask the user';
    }
    if (!MealTiming.values.any((t) => t.value == a['timing'])) {
      return 'timing is missing or unknown; ask the user';
    }
    final q = _int(a['quantity']);
    if (q == null || q <= 0) return 'quantity is missing; ask the user';
    if (_time('${a['time'] ?? ''}') == null) {
      return 'time must be HH:MM; ask the user';
    }
    return null;
  }

  static int? _int(Object? v) =>
      v is int ? v : (v is num ? v.toInt() : int.tryParse('$v'));

  static (int, int)? _time(String s) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(s.trim());
    if (m == null) return null;
    final h = int.parse(m.group(1)!);
    final min = int.parse(m.group(2)!);
    if (h > 23 || min > 59) return null;
    return (h, min);
  }
}
