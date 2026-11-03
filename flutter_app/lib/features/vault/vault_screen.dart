import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/platform/haptics.dart';
import '../../core/theme/app_theme.dart';
import '../../models/medical_document.dart';
import '../../store/app_store.dart';
import '../../store/signatures.dart';
import 'vault_sheets.dart';

extension DocumentCategoryIcon on DocumentCategory {
  /// `DocumentCategory.iconName` (Models.swift:297-305), nearest Material icons.
  IconData get icon => switch (this) {
    DocumentCategory.prescription => Icons.description,
    DocumentCategory.labReport => Icons.science,
    DocumentCategory.diagnosticScan => Icons.monitor_heart,
    DocumentCategory.dischargeSummary => Icons.newspaper,
    DocumentCategory.vaccineCertificate => Icons.verified,
  };
}

/// Apple `ByteCountFormatter(.file)` style (decimal units): "432 KB", "1.4 MB".
String formatFileSize(int bytes) {
  if (bytes < 1000) return '$bytes bytes';
  if (bytes < 1000 * 1000) return '${(bytes / 1000).round()} KB';
  if (bytes < 1000 * 1000 * 1000) {
    return '${(bytes / 1e6).toStringAsFixed(bytes < 10e6 ? 1 : 0)} MB';
  }
  return '${(bytes / 1e9).toStringAsFixed(1)} GB';
}

/// Swift `String.capitalized`: first letter of every word upper-case, the rest lower-case.
String swiftCapitalized(String s) => s
    .split(' ')
    .map(
      (w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1).toLowerCase(),
    )
    .join(' ');

/// Builds the document the Swift file importer creates (MedicalHistoryVaultView.swift:281-323),
/// with the over-claiming wording softened (your Q6 decision):
/// - "Imported Health Archive (NABL Lab)" -> "Imported Document"
/// - summary "...parsed, cryptographically verified, and archived into encrypted vault." -> "...was added to your vault on this device."
/// - tags "Imported, PDF, Verified" -> "Imported, PDF"; metrics drop "Integrity: SHA-256"
/// - report text drops "Integrity: SHA-256 Verified Medical Record" and the ISO 15189 claim.
MedicalDocument documentFromImportedFile({
  required String fileName,
  required int sizeBytes,
  required DateTime now,
  String patientName = '',
}) {
  final fileSize = formatFileSize(sizeBytes);
  final cleanTitle = swiftCapitalized(
    fileName
        .replaceAll('.pdf', '')
        .replaceAll('.png', '')
        .replaceAll('.jpg', '')
        .replaceAll('_', ' '),
  );
  final lower = fileName.toLowerCase();
  final isScan =
      lower.contains('scan') ||
      lower.contains('xray') ||
      lower.contains('echo');
  return MedicalDocument(
    title: cleanTitle,
    category: isScan
        ? DocumentCategory.diagnosticScan
        : DocumentCategory.labReport,
    doctorOrLabName: 'Imported Document',
    date: now,
    summary:
        "Digital medical document '$fileName' was added to your vault on this device.",
    patientName: patientName,
    tags: ['Imported', 'PDF'],
    isFlaggedForDoctorShift: true,
    keyMetrics: {'Status': 'Archived', 'Source': 'Device files'},
    rawClinicalReportText:
        'DOCUMENT IMPORTED FROM DEVICE STORAGE:\nFile: $fileName\nFilesize: $fileSize\n'
        'Date Archived: ${DateFormat.yMMMMEEEEd().add_jm().format(now)}\n\n'
        'This file was added to the vault as-is. Its contents have not been read or checked by the app.',
    fileName: fileName,
    fileSizeString: fileSize,
  );
}

/// Vault tab, ported from `MedicalHistoryVaultView` (Views/MedicalHistoryVaultView.swift:3-331).
/// Number of times the screen's `build` ran; tests use it to prove unrelated store changes do not rebuild it.
@visibleForTesting
int debugVaultBuilds = 0;

class VaultScreen extends StatefulWidget {
  const VaultScreen({super.key, this.pickFile});

  /// Replaces the system file chooser in tests.
  final Future<({String name, int size})?> Function()? pickFile;

  @override
  State<VaultScreen> createState() => _VaultScreenState();
}

class _VaultScreenState extends State<VaultScreen> {
  DocumentCategory? _category;
  final _search = TextEditingController();

  Palette get _p => Palette.of(context);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// `filteredDocuments` (:14-23).
  List<MedicalDocument> _filtered(AppStore s) {
    final q = _search.text.toLowerCase();
    return s.medicalDocuments.where((d) {
      final matchesCategory = _category == null || d.category == _category;
      final matchesSearch =
          q.isEmpty ||
          d.title.toLowerCase().contains(q) ||
          d.doctorOrLabName.toLowerCase().contains(q) ||
          d.tags.any((t) => t.toLowerCase().contains(q));
      return matchesCategory && matchesSearch;
    }).toList();
  }

  Future<({String name, int size})?> _defaultPick() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty) return null;
    // length() can be null if the size is unknown; Swift falls back to "1.6 MB" (:289).
    final size = await files.first.length();
    return (name: files.first.name, size: size ?? 1600000);
  }

  Future<void> _import(AppStore store) async {
    Haptics.medium();
    final picked = await (widget.pickFile ?? _defaultPick)();
    if (picked == null) return; // cancelled
    store.addMedicalDocument(
      documentFromImportedFile(
        fileName: picked.name,
        sizeBytes: picked.size,
        now: store.now,
        patientName: store.userName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.select<AppStore, int>((s) => s.vaultSignature);
    final store = context.read<AppStore>();
    debugVaultBuilds++;
    final p = _p;
    final docs = _filtered(store);

    return Scaffold(
      backgroundColor: p.screen,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header (:33-76)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Medical History Vault',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              color: p.text,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Health records & quick sharing with your doctor',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: p.secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      key: const Key('vault-import'),
                      onTap: () => _import(store),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.cyberCyan.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.note_add_outlined,
                              size: 16,
                              color: AppColors.cyberCyan,
                            ),
                            SizedBox(width: 4),
                            Text(
                              'Import File',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.cyberCyan,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    GestureDetector(
                      key: const Key('vault-add'),
                      onTap: () {
                        Haptics.medium();
                        showAddRecordSheet(context);
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.primaryRed,
                        ),
                        child: const Icon(
                          Icons.add,
                          size: 18,
                          color: Colors.white,
                          weight: 700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              // Sub navigation (:80-110)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        key: const Key('vault-find-doctors'),
                        onTap: () {
                          Haptics.light();
                          store.selectedTab = 2;
                        },
                        child: Container(
                          height: 38,
                          decoration: BoxDecoration(
                            color: p.secondary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(100),
                          ),
                          alignment: Alignment.center,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.medical_services_outlined,
                                  size: 14,
                                  color: p.text,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Find Doctors',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: p.text,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.primaryRed,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        alignment: Alignment.center,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.folder,
                                size: 14,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Vault (${store.medicalDocuments.length})',
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _transmissionCard(context),
              const SizedBox(height: 18),
              // Search (:170-188)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 20),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: p.isDark ? const Color(0xFF161C2C) : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(Icons.search, color: p.secondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        key: const Key('vault-search'),
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: p.text,
                        ),
                        decoration: InputDecoration(
                          hintText:
                              'Search reports, doctors, blood tests, X-rays...',
                          hintStyle: TextStyle(
                            color: p.secondary.withValues(alpha: 0.5),
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 11,
                          ),
                        ),
                      ),
                    ),
                    if (_search.text.isNotEmpty)
                      GestureDetector(
                        onTap: () => setState(_search.clear),
                        child: Icon(Icons.cancel, color: p.secondary, size: 18),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              // Category filters (:191-230)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    _catPill(
                      key: const Key('cat-all'),
                      label: 'All Records (${store.medicalDocuments.length})',
                      selected: _category == null,
                      onTap: () => setState(() => _category = null),
                    ),
                    for (final c in DocumentCategory.values) ...[
                      const SizedBox(width: 8),
                      _catPill(
                        key: Key('cat-${c.name}'),
                        icon: c.icon,
                        label: c.value,
                        selected: _category == c,
                        onTap: () => setState(() => _category = c),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 18),
              // Records (:233-255)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                child: docs.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.only(top: 30),
                        child: Column(
                          children: [
                            Icon(
                              Icons.find_in_page_outlined,
                              size: 40,
                              color: p.secondary.withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No medical records found',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: p.text,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Add prescriptions, blood tests, or diagnostic imaging to build your vault.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: p.secondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        children: [
                          for (final (i, d) in docs.indexed) ...[
                            if (i > 0) const SizedBox(height: 14),
                            DocumentRowCard(
                              key: ValueKey(d.id),
                              doc: d,
                              onTap: () => showRecordDetailSheet(context, d),
                            ),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _catPill({
    Key? key,
    IconData? icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final p = _p;
    final fg = selected ? Colors.white : p.text;
    return GestureDetector(
      key: key,
      onTap: () {
        onTap();
        Haptics.light();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primaryRed
              : (p.isDark ? const Color(0xFF1A2234) : Colors.white),
          borderRadius: BorderRadius.circular(100),
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: fg),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Doctor-shift card (:113-167)
  Widget _transmissionCard(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.heroRedGradient,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryRed.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.assignment_returned_outlined,
                  size: 24,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SHIFTING DOCTORS?',
                      style: mono(
                        11,
                        FontWeight.w800,
                        Colors.white.withValues(alpha: 0.85),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      '1-Tap Medical History Beam',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Share a summary of your medicines, allergies & saved records with your new doctor in 1 tap.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 1.3,
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          GestureDetector(
            key: const Key('vault-transfer'),
            onTap: () {
              Haptics.warning();
              showDoctorTransitionSheet(context);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(100),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.qr_code_scanner,
                    size: 16,
                    color: AppColors.primaryRed,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Generate Doctor Transfer Passport',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primaryRed,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward,
                    size: 14,
                    color: AppColors.primaryRed,
                    weight: 700,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// `DocumentRowCard` (:334-410). Key metrics: the first three in insertion order (Swift
/// dictionaries have no order, so the iOS order varies between launches).
class DocumentRowCard extends StatelessWidget {
  const DocumentRowCard({super.key, required this.doc, required this.onTap});

  final MedicalDocument doc;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.isDark ? const Color(0xFF161C2C) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 16,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primaryRed.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    doc.category.icon,
                    size: 22,
                    color: AppColors.primaryRed,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doc.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: p.text,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${doc.doctorOrLabName} • ${doc.patientName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: p.secondary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        doc.formattedDate,
                        style: mono(11, FontWeight.w600, AppColors.cyberCyan),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, size: 18, color: p.secondary),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              doc.summary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: p.secondary),
            ),
            if (doc.keyMetrics.isNotEmpty) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final e in doc.keyMetrics.entries.take(3))
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: p.secondary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${e.key}:',
                            style: mono(10, FontWeight.w500, p.secondary),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            e.value,
                            style: mono(
                              10,
                              FontWeight.bold,
                              AppColors.neonGreen,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
