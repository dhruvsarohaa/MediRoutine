import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/pill_button.dart';
import '../../core/widgets/reference_widgets.dart';
import '../../core/widgets/sheet_scaffold.dart';
import '../../models/welfare.dart';
import '../../store/app_store.dart';
import '../../store/welfare_seed_data.dart';

Future<void> showDietPlan(BuildContext context) =>
    showIosSheet(context, (_) => const DietPlanSheet());
int addExampleWater(int water) => min(water + 250, 4000);

/// DietPlanView.swift:3-262, source examples with no personalized nutrition advice.
class DietPlanSheet extends StatefulWidget {
  const DietPlanSheet({super.key});
  @override
  State<DietPlanSheet> createState() => _DietPlanSheetState();
}

class _DietPlanSheetState extends State<DietPlanSheet> {
  int water = 1250, condition = 0;
  static const conditions = [
    'Diabetes & Cardiac',
    'Low-Sodium BP',
    'Digestive & GERD',
  ];
  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final meals = context.watch<AppStore>().dietMealPlans;
    return ReferenceSheet(
      title: 'Diet Plan',
      icon: Icons.restaurant,
      accent: AppColors.alertOrange,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Container(
            height: 34,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: p.secondary.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                for (var i = 0; i < conditions.length; i++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: condition == i,
                      child: GestureDetector(
                        key: Key('diet-condition-$i'),
                        onTap: () => setState(() => condition = i),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: condition == i ? p.card : null,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                              ),
                              child: Text(
                                conditions[i],
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: condition == i
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const ReviewText('Source nutrition examples; unverified.'),
          const SizedBox(height: 12),
          GlassPanel(
            child: Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: AppColors.cyberCyan.withValues(
                        alpha: .18,
                      ),
                      child: const Icon(
                        Icons.water_drop,
                        color: AppColors.cyberCyan,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SectionLabel(
                            'HYDRATION EXAMPLE',
                            color: AppColors.cyberCyan,
                          ),
                          Text(
                            '$water / 2500 mL',
                            key: const Key('example-water'),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PillButton(
                      label: '250 mL',
                      icon: Icons.add,
                      foreground: AppColors.onAccent,
                      background: AppColors.cyberCyan,
                      onTap: () =>
                          setState(() => water = addExampleWater(water)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: min(water / 2500, 1),
                    minHeight: 6,
                    color: AppColors.cyberCyan,
                    backgroundColor: p.secondary.withValues(alpha: .15),
                  ),
                ),
                const SizedBox(height: 8),
                const ReviewText('Session-only example; not a target.'),
              ],
            ),
          ),
          const SizedBox(height: 18),
          GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('SOURCE MACRO EXAMPLE (medical review)'),
                const SizedBox(height: 5),
                const Text(
                  '1,850 kcal / day (source example)',
                  style: TextStyle(fontSize: 12, color: AppColors.alertOrange),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final item in [
                      ('Carbs', '210g', '45%', AppColors.alertOrange),
                      ('Protein', '85g', '25%', AppColors.neonGreen),
                      ('Fats', '45g', '20%', AppColors.cyberCyan),
                      ('Fiber', '38g', 'High', AppColors.quantumPurple),
                    ])
                      Expanded(child: _MacroTile(item: item)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.medical_information,
                      color: AppColors.cyberCyan,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${conditions[condition]} source notes (medical review)',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (final note in kDietNotes[condition])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ReviewText(note),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const SectionLabel('SOURCE MEAL EXAMPLES (medical review)'),
          const SizedBox(height: 12),
          for (final meal in meals)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _MealCard(meal: meal),
            ),
          GlassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Source medicine & food notes (medical review)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                for (final note in kFoodNotes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ReviewText('Source note (unverified): $note'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// MealCardView, DietPlanView.swift:265-386. Medicine references are static, not a schedule.
class _MacroTile extends StatelessWidget {
  const _MacroTile({required this.item});
  final (String, String, String, Color) item;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 3),
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: BoxDecoration(
      color: item.$4.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Column(
      children: [
        Text(
          item.$1,
          style: TextStyle(fontSize: 10, color: Palette.of(context).secondary),
        ),
        Text(item.$2, style: mono(13, FontWeight.bold, item.$4)),
        Text(item.$3, style: mono(9, FontWeight.w500, item.$4)),
      ],
    ),
  );
}

class _MealCard extends StatelessWidget {
  const _MealCard({required this.meal});
  final DietMealPlan meal;
  @override
  Widget build(BuildContext context) {
    final m = meal;
    final p = Palette.of(context);
    final color = AppColors.fromHex(m.accentColorHex);
    final title = switch (m.mealTime) {
      'Breakfast' => 'Oats bowl (source example)',
      'Lunch' => 'Quinoa & dal thali (source example)',
      'Evening Snack' => 'Green tea & roasted seeds (source example)',
      _ => 'Steamed bowl (source example)',
    };
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: color.withValues(alpha: .18),
                child: Icon(
                  m.mealTime == 'Breakfast'
                      ? Icons.local_cafe
                      : m.mealTime == 'Evening Snack'
                      ? Icons.eco
                      : m.mealTime == 'Dinner'
                      ? Icons.nightlight_round
                      : Icons.restaurant,
                  color: color,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${m.mealTime.toUpperCase()} • ${m.optimalTime}',
                      style: mono(10, FontWeight.bold, color),
                    ),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${m.calories} kcal',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    m.glycemicIndex,
                    style: const TextStyle(
                      fontSize: 9,
                      color: AppColors.neonGreen,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const Divider(),
          const SectionLabel('FOODS IN SOURCE EXAMPLE (medical review)'),
          const SizedBox(height: 8),
          for (final food in m.recommendedFoods)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.circle_outlined,
                    color: AppColors.neonGreen,
                    size: 12,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(food, style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
          if (m.medicinesToTakeWith.isNotEmpty)
            Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.primaryRed.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.primaryRed.withValues(alpha: .2),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionLabel(
                    'SOURCE MEDICINE REFERENCES (medical review)',
                    color: AppColors.primaryRed,
                  ),
                  for (final med in m.medicinesToTakeWith)
                    Text(med, style: const TextStyle(fontSize: 11)),
                ],
              ),
            ),
          ReviewText('Source benefit claim (unverified): ${m.clinicalBenefit}'),
          Text(
            'These examples are not linked to your medicine schedule.',
            style: TextStyle(fontSize: 10, color: p.secondary),
          ),
        ],
      ),
    );
  }
}
