import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/platform/haptics.dart';
import '../../core/theme/app_theme.dart';
import '../../models/doctor.dart';
import '../../store/app_store.dart';
import 'book_doctor_sheet.dart';
import 'clinic_pass_sheet.dart';

/// Doctors tab, ported from `DoctorAppointmentsView` (Views/DoctorAppointmentsView.swift:3-188).
class DoctorsScreen extends StatefulWidget {
  const DoctorsScreen({super.key});

  @override
  State<DoctorsScreen> createState() => _DoctorsScreenState();
}

class _DoctorsScreenState extends State<DoctorsScreen> {
  static const specialties = [
    'All',
    'Cardiology',
    'Diabetology',
    'General Medicine',
    'Pediatrics',
    'Neurology',
    'Orthopedics',
  ]; // :14

  int _tab = 0; // 0: Find Doctors, 1: My Appointments
  String _specialty = 'All';
  final _search = TextEditingController();

  Palette get _p => Palette.of(context);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// `filteredDoctors` (:16-22).
  List<Doctor> _filtered(AppStore s) {
    final q = _search.text.toLowerCase();
    return s.doctors.where((d) {
      final matchesSpecialty =
          _specialty == 'All' ||
          d.specialty.toLowerCase().contains(_specialty.toLowerCase());
      final matchesSearch =
          q.isEmpty ||
          d.name.toLowerCase().contains(q) ||
          d.hospital.toLowerCase().contains(q);
      return matchesSpecialty && matchesSearch;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final p = _p;
    return Scaffold(
      backgroundColor: p.screen,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header (:31-62). The wording "certified specialists" is softened (Q6).
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Doctor Consultations',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: p.text,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Book specialists & clinic visits',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: p.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  GestureDetector(
                    key: const Key('doctors-book'),
                    onTap: () {
                      if (store.doctors.isNotEmpty) {
                        showBookDoctorSheet(context, store.doctors.first);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryRed,
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.add,
                            size: 14,
                            color: Colors.white,
                            weight: 700,
                          ),
                          SizedBox(width: 5),
                          Text(
                            'Book',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Sub navigation (:65-82)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: _TabPill(
                      key: const Key('doctors-tab-find'),
                      title: 'Find Doctors',
                      icon: Icons.search,
                      selected: _tab == 0,
                      onTap: () => setState(() => _tab = 0),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TabPill(
                      key: const Key('doctors-tab-bookings'),
                      title: 'Bookings (${store.appointments.length})',
                      icon: Icons.edit_calendar,
                      selected: _tab == 1,
                      onTap: () => setState(() => _tab = 1),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TabPill(
                      key: const Key('doctors-tab-vault'),
                      title: 'Vault (${store.medicalDocuments.length})',
                      icon: Icons.folder,
                      selected: false,
                      onTap: () => store.selectedTab = 3,
                    ),
                  ),
                ],
              ),
            ),
            if (_tab == 0) ...[
              _searchAndSpecialties(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
                  children: [
                    for (final (i, d) in _filtered(store).indexed) ...[
                      if (i > 0) const SizedBox(height: 14),
                      DoctorCard(
                        key: ValueKey(d.id),
                        doctor: d,
                        onBook: () => showBookDoctorSheet(context, d),
                      ),
                    ],
                  ],
                ),
              ),
            ] else
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 120),
                  children: [
                    if (store.appointments.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(40, 40, 40, 0),
                        child: Column(
                          children: [
                            Icon(
                              Icons.event_busy,
                              size: 44,
                              color: p.secondary.withValues(alpha: 0.5),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'No Appointments Booked Yet',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: p.text,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Find a doctor and book an instant consultation with digital token pass.',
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
                    else
                      for (final (i, a) in store.appointments.indexed) ...[
                        if (i > 0) const SizedBox(height: 16),
                        AppointmentPassCard(
                          key: ValueKey(a.id),
                          appointment: a,
                          onViewPass: () => showClinicPassSheet(context, a),
                        ),
                      ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Search + specialty pills (:85-131)
  Widget _searchAndSpecialties() {
    final p = _p;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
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
                    key: const Key('doctors-search'),
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: p.text,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search doctor, hospital, condition...',
                      hintStyle: TextStyle(
                        color: p.secondary.withValues(alpha: 0.5),
                      ),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 11),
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
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                for (final spec in specialties) ...[
                  GestureDetector(
                    key: Key('specialty-$spec'),
                    onTap: () {
                      setState(() => _specialty = spec);
                      Haptics.light();
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: _specialty == spec
                            ? AppColors.primaryRed
                            : (p.isDark
                                  ? const Color(0xFF1A2234)
                                  : Colors.white),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        spec,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _specialty == spec ? Colors.white : p.text,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// `TabPill` (:748-774).
class _TabPill extends StatelessWidget {
  const _TabPill({
    super.key,
    required this.title,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final fg = selected ? Colors.white : p.text;
    return GestureDetector(
      onTap: () {
        Haptics.light();
        onTap();
      },
      child: Container(
        height: 38,
        decoration: BoxDecoration(
          color: selected
              ? AppColors.primaryRed
              : p.secondary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(100),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Icon(icon, size: 14, color: fg),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// `DoctorCardView` (:191-348). "Live Queue" is softened to "Typical queue" (Q6): the numbers
/// are static demo data, not a live feed.
class DoctorCard extends StatelessWidget {
  const DoctorCard({super.key, required this.doctor, required this.onBook});

  final Doctor doctor;
  final VoidCallback onBook;

  static const _blue = Color(0xFF0EA5E9);
  static const _orange = Color(0xFFFF9500); // SwiftUI Color.orange

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final d = doctor;
    Widget chip(
      Color color,
      String text, {
      double fs = 10,
      FontWeight w = FontWeight.bold,
      Color? textColor,
      double pad = 6,
    }) => Container(
      padding: EdgeInsets.symmetric(horizontal: pad, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: fs,
              fontWeight: w,
              color: textColor ?? color,
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: liquidGlassDecoration(
        radius: 18,
        elevation: 4,
        dark: p.isDark,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.cyberCyan.withValues(alpha: 0.15),
                ),
                child: const Icon(
                  Icons.badge,
                  size: 28,
                  color: AppColors.cyberCyan,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            d.name,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: p.text,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.verified,
                          size: 15,
                          color: AppColors.neonGreen,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${d.specialty} • ${d.degrees}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.primaryRed,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      d.hospital,
                      style: TextStyle(fontSize: 12, color: p.secondary),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star,
                              size: 12,
                              color: Color(0xFFFFCC00),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              d.rating.toStringAsFixed(1),
                              style: mono(12, FontWeight.bold, p.text),
                            ),
                          ],
                        ),
                        Text('•', style: TextStyle(color: p.secondary)),
                        Text(
                          '${d.experienceYears} yrs exp',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: p.secondary,
                          ),
                        ),
                        Text('•', style: TextStyle(color: p.secondary)),
                        Text(
                          d.roomNumber,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _blue,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.alertOrange.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.groups,
                  size: 12,
                  color: AppColors.alertOrange,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Typical queue: ${d.waitingQueueCount} waiting • ~${d.avgWaitMinutes}m avg wait',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: p.text.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Wraps onto a second line on narrow phones instead of overflowing.
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    chip(
                      AppColors.neonGreen,
                      '${d.availableSlots.length} Open',
                    ),
                    chip(
                      p.secondary,
                      '${d.filledSlots.length} Booked',
                      w: FontWeight.w600,
                    ),
                    if (d.surgerySlots.isNotEmpty)
                      chip(
                        _orange,
                        '${d.surgerySlots.length} in OT',
                        w: FontWeight.w600,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Next: ${d.availableSlots.isEmpty ? 'Tomorrow' : d.availableSlots.first}',
                style: mono(11, FontWeight.bold, AppColors.primaryRed),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: p.secondary.withValues(alpha: 0.25)),
          const SizedBox(height: 14),
          Row(
            children: [
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'CONSULTATION FEE',
                      style: mono(9, FontWeight.w800, p.secondary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      d.consultationFee,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: p.text,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              GestureDetector(
                key: Key('book-slot-${d.id}'),
                onTap: () {
                  Haptics.medium();
                  onBook();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    gradient: AppColors.heroRedGradient,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primaryRed.withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.edit_calendar, size: 15, color: Colors.white),
                      SizedBox(width: 6),
                      Text(
                        'Book Slot',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// `AppointmentPassCard` (:351-443).
class AppointmentPassCard extends StatelessWidget {
  const AppointmentPassCard({
    super.key,
    required this.appointment,
    required this.onViewPass,
  });

  final DoctorAppointment appointment;
  final VoidCallback onViewPass;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final a = appointment;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: liquidGlassDecoration(
        radius: 18,
        elevation: 4,
        dark: p.isDark,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.neonGreen.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: AppColors.neonGreen,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        a.status.value.toUpperCase(),
                        style: mono(10, FontWeight.w800, AppColors.neonGreen),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryRed.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      a.tokenNumber,
                      style: mono(13, FontWeight.w800, AppColors.primaryRed),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.primaryRed.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.medical_services_outlined,
                  size: 24,
                  color: AppColors.primaryRed,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.doctor.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${a.doctor.specialty} • ${a.doctor.hospital}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: p.secondary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Patient: ${a.patientName}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.cyberCyan,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: p.secondary.withValues(alpha: 0.25)),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(Icons.calendar_today_outlined, size: 14, color: p.secondary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  a.formattedDate,
                  style: mono(12, FontWeight.bold, p.text),
                ),
              ),
              const Spacer(),
              Icon(Icons.schedule, size: 14, color: p.secondary),
              const SizedBox(width: 6),
              Text(a.timeSlot, style: mono(12, FontWeight.bold, p.text)),
            ],
          ),
          const SizedBox(height: 14),
          GestureDetector(
            key: Key('view-pass-${a.id}'),
            onTap: onViewPass,
            child: Container(
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: AppColors.heroRedGradient,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.qr_code_2, size: 16, color: Colors.white),
                  SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'View Digital Clinic Pass',
                        style: TextStyle(
                          fontSize: 13,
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
        ],
      ),
    );
  }
}
