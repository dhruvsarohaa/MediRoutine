import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/platform/haptics.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/motion.dart';
import '../../core/widgets/form_section.dart';
import '../../core/widgets/sheet_scaffold.dart';
import '../../models/medical_document.dart';
import '../../store/app_store.dart';

/// Shares text through the platform share sheet (`RealLifeActivityView` / UIActivityViewController
/// on iOS). Replaceable in tests. On web this uses the browser's Web Share API where it exists.
Future<void> Function(String text) shareText = (text) =>
    SharePlus.instance.share(ShareParams(text: text));

Future<void> showAddRecordSheet(BuildContext context) =>
    showIosSheet(context, (_) => const AddRecordSheet());
Future<void> showRecordDetailSheet(BuildContext context, MedicalDocument d) =>
    showIosSheet(context, (_) => RecordDetailSheet(document: d));
Future<void> showDoctorTransitionSheet(BuildContext context) =>
    showIosSheet(context, (_) => const DoctorTransitionSheet());

// MARK: - Doctor Shift Transfer Passport (MedicalHistoryVaultView.swift:413-564)

/// The QR image is a decorative glyph, as in Swift: it does not encode anything. The "VERIFIED"
/// badge is softened to "SUMMARY" (Q6): nothing is verified.
class DoctorTransitionSheet extends StatefulWidget {
  const DoctorTransitionSheet({super.key});

  @override
  State<DoctorTransitionSheet> createState() => _DoctorTransitionSheetState();
}

class _DoctorTransitionSheetState extends State<DoctorTransitionSheet>
    with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // `.easeInOut(duration: 2).repeatForever(autoreverses: true)` on the QR card (:455)
    if (!_pulse.isAnimating && Motion.of(context)) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final p = Palette.of(context);
    Widget row(String label, String value, [Color? color]) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: p.secondary),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: color ?? p.text,
              ),
            ),
          ),
        ],
      ),
    );

    return IosSheetScaffold(
      title: 'Doctor Transition',
      trailing: SheetPillButton(
        label: 'Close',
        bold: true,
        onTap: () => Navigator.of(context).pop(),
      ),
      child: ListView(
        padding: const EdgeInsets.only(top: 10, bottom: 30),
        children: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: p.isDark ? const Color(0xFF1C1C1E) : Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 28,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CLINICAL TRANSITION DOSSIER',
                            style: mono(
                              10,
                              FontWeight.w800,
                              AppColors.primaryRed,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Digital Health Passport',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: p.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.cyberCyan.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        'SUMMARY',
                        style: mono(
                          10,
                          FontWeight.w800,
                          const Color(0xFF0891B2),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Divider(height: 1, color: p.secondary.withValues(alpha: 0.25)),
                const SizedBox(height: 16),
                Center(
                  child: ScaleTransition(
                    scale: Tween(begin: 0.98, end: 1.02).animate(
                      CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
                    ),
                    child: Container(
                      width: 190,
                      height: 190,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primaryRed.withValues(alpha: 0.2),
                            blurRadius: 18,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.qr_code_2,
                        size: 160,
                        color: Colors.black,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'Use the button below to share your health summary with a new doctor or hospital.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: p.secondary,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Divider(height: 1, color: p.secondary.withValues(alpha: 0.25)),
                row(
                  'Patient:',
                  '${store.userName} (Blood Group: ${store.bloodGroupLabel})',
                ),
                row(
                  'Known Allergies:',
                  store.allergiesLabel,
                  AppColors.alertOrange,
                ),
                row(
                  'Active Prescriptions:',
                  '${store.medicines.length} Medications',
                  AppColors.primaryRed,
                ),
                row(
                  'Stored Clinical Documents:',
                  '${store.medicalDocuments.length} Records Included',
                  AppColors.neonGreen,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: GestureDetector(
              key: const Key('transition-export'),
              onTap: () => shareText(store.generateDoctorShiftSummary()),
              child: Container(
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: AppColors.heroRedGradient,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryRed.withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.ios_share, size: 16, color: Colors.white),
                    SizedBox(width: 8),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Export Full Clinical Summary (Text)',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: GestureDetector(
              key: const Key('transition-done'),
              onTap: () {
                Haptics.success();
                Navigator.of(context).pop();
              },
              child: Text(
                'Done',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: p.secondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// MARK: - Add Medical Record (:567-648)

class AddRecordSheet extends StatefulWidget {
  const AddRecordSheet({super.key});

  @override
  State<AddRecordSheet> createState() => _AddRecordSheetState();
}

class _AddRecordSheetState extends State<AddRecordSheet> {
  final _title = TextEditingController();
  final _lab = TextEditingController();
  final _summary = TextEditingController();
  final _tags = TextEditingController(text: 'Routine, Checked');
  DocumentCategory _category = DocumentCategory.labReport;
  late DateTime _date = context.read<AppStore>().now;
  late String _patient = context.read<AppStore>().userName;

  @override
  void dispose() {
    for (final c in [_title, _lab, _summary, _tags]) {
      c.dispose();
    }
    super.dispose();
  }

  /// `saveDocument` (:633-647): tags are split on commas and trimmed (empty entries are kept, as in Swift).
  void _save() {
    final tags = _tags.text.split(',').map((t) => t.trim()).toList();
    context.read<AppStore>().addMedicalDocument(
      MedicalDocument(
        title: _title.text,
        category: _category,
        doctorOrLabName: _lab.text.isEmpty ? 'Self Logged' : _lab.text,
        date: _date,
        summary: _summary.text.isEmpty
            ? 'Uploaded diagnostic record'
            : _summary.text,
        patientName: _patient,
        tags: tags,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final p = Palette.of(context);

    InputDecoration deco(String hint) => InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: p.secondary.withValues(alpha: 0.5)),
      border: InputBorder.none,
      isDense: true,
      contentPadding: EdgeInsets.zero,
    );

    Widget pickerRow<T>({
      required Key key,
      required String label,
      required String shown,
      required List<PopupMenuEntry<T>> items,
      required ValueChanged<T> onSelected,
    }) => Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(fontSize: 17, color: p.text)),
        ),
        PopupMenuButton<T>(
          key: key,
          onSelected: onSelected,
          itemBuilder: (_) => items,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                shown,
                style: const TextStyle(fontSize: 17, color: Color(0xFF007AFF)),
              ),
              const Icon(Icons.unfold_more, size: 18, color: Color(0xFF007AFF)),
            ],
          ),
        ),
      ],
    );

    return IosSheetScaffold(
      title: 'Add Medical Record',
      leading: SheetPillButton(
        label: 'Cancel',
        onTap: () => Navigator.of(context).pop(),
      ),
      child: ListView(
        padding: const EdgeInsets.only(top: 4),
        children: [
          FormSection(
            header: 'Document Details',
            children: [
              TextField(
                key: const Key('rec-title'),
                controller: _title,
                onChanged: (_) => setState(() {}),
                style: TextStyle(fontSize: 17, color: p.text),
                decoration: deco('Report Title (e.g. HbA1c Blood Test)'),
              ),
              pickerRow<DocumentCategory>(
                key: const Key('rec-category'),
                label: 'Category',
                shown: _category.value,
                items: [
                  for (final c in DocumentCategory.values)
                    PopupMenuItem(value: c, child: Text(c.value)),
                ],
                onSelected: (c) => setState(() => _category = c),
              ),
              TextField(
                key: const Key('rec-lab'),
                controller: _lab,
                style: TextStyle(fontSize: 17, color: p.text),
                decoration: deco('Doctor or Diagnostic Lab Name'),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Document Date',
                      style: TextStyle(fontSize: 17, color: p.text),
                    ),
                  ),
                  GestureDetector(
                    key: const Key('rec-date'),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: _date,
                        firstDate: DateTime(1990),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) setState(() => _date = picked);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0x1F767680),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        DateFormat('d MMM yyyy').format(_date),
                        style: TextStyle(fontSize: 17, color: p.text),
                      ),
                    ),
                  ),
                ],
              ),
              pickerRow<String>(
                key: const Key('rec-patient'),
                label: 'Family Member',
                shown: () {
                  final m = store.familyMembers.where(
                    (m) => m.name == _patient,
                  );
                  return m.isEmpty
                      ? _patient
                      : context.read<AppStore>().memberLabel(m.first);
                }(),
                items: [
                  for (final m in store.familyMembers)
                    PopupMenuItem(
                      value: m.name,
                      child: Text(context.read<AppStore>().memberLabel(m)),
                    ),
                ],
                onSelected: (v) => setState(() => _patient = v),
              ),
            ],
          ),
          FormSection(
            header: 'Clinical Findings & Summary',
            children: [
              SizedBox(
                height: 80,
                child: TextField(
                  key: const Key('rec-summary'),
                  controller: _summary,
                  maxLines: null,
                  expands: true,
                  style: TextStyle(fontSize: 17, color: p.text),
                  decoration: deco(''),
                ),
              ),
              TextField(
                key: const Key('rec-tags'),
                controller: _tags,
                style: TextStyle(fontSize: 17, color: p.text),
                decoration: deco('Tags (comma separated)'),
              ),
            ],
          ),
          GradientActionButton(
            key: const Key('rec-save'),
            label: 'Save to Medical Vault',
            enabled: _title.text.isNotEmpty,
            onTap: _save,
          ),
        ],
      ),
    );
  }
}

// MARK: - Record Details (:651-788)

class RecordDetailSheet extends StatelessWidget {
  const RecordDetailSheet({super.key, required this.document});

  final MedicalDocument document;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final d = document;
    final card = p.isDark ? const Color(0xFF1C1C1E) : Colors.white;

    Widget box({required Widget child}) => Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
      ),
      child: child,
    );

    return IosSheetScaffold(
      title: 'Record Details',
      leading: SheetPillButton(
        label: 'Close',
        onTap: () => Navigator.of(context).pop(),
      ),
      trailing: GestureDetector(
        key: const Key('record-share'),
        onTap: () => shareText(
          'MediRoutine Medical Report: ${d.title}\nDoctor: ${d.doctorOrLabName}\nDate: ${d.formattedDate}\nFindings: ${d.summary}',
        ),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: p.card,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(Icons.ios_share, size: 20, color: p.text),
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          box(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        d.category.value.toUpperCase(),
                        style: mono(11, FontWeight.w800, AppColors.primaryRed),
                      ),
                    ),
                    Text(
                      d.formattedDate,
                      style: mono(12, FontWeight.w600, p.secondary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  d.title,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: p.text,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${d.doctorOrLabName} • Patient: ${d.patientName}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: p.secondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          box(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'CLINICAL SUMMARY',
                  style: mono(11, FontWeight.w800, p.secondary),
                ),
                const SizedBox(height: 8),
                Text(
                  d.summary,
                  style: TextStyle(fontSize: 15, height: 1.3, color: p.text),
                ),
              ],
            ),
          ),
          if (d.keyMetrics.isNotEmpty) ...[
            const SizedBox(height: 18),
            box(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'TELEMETRY BIOMARKERS',
                    style: mono(11, FontWeight.w800, p.secondary),
                  ),
                  const SizedBox(height: 12),
                  for (final e in d.keyMetrics.entries) ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            e.key,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: p.text,
                            ),
                          ),
                        ),
                        Text(
                          e.value,
                          style: mono(14, FontWeight.bold, AppColors.neonGreen),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Divider(
                      height: 1,
                      color: p.secondary.withValues(alpha: 0.25),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ],
          if (d.rawClinicalReportText.isNotEmpty) ...[
            const SizedBox(height: 18),
            box(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'OFFICIAL DIAGNOSTIC REPORT TEXT',
                          style: mono(11, FontWeight.w800, p.secondary),
                        ),
                      ),
                      if (d.fileName != null)
                        Flexible(
                          child: Text(
                            '📎 ${d.fileName} (${d.fileSizeString})',
                            overflow: TextOverflow.ellipsis,
                            style: mono(
                              10,
                              FontWeight.w600,
                              AppColors.cyberCyan,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.secondary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Text(
                        d.rawClinicalReportText,
                        style: mono(
                          11,
                          FontWeight.normal,
                          p.text,
                        ).copyWith(height: 1.4),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          Container(
            height: 180,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.04),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.document_scanner,
                  size: 40,
                  color: AppColors.primaryRed.withValues(alpha: 0.8),
                ),
                const SizedBox(height: 8),
                Text(
                  'Placeholder preview (no image stored)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: p.secondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
