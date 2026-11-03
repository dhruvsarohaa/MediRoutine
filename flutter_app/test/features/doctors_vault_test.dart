import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mediroutine/core/api/api_client.dart';
import 'package:mediroutine/core/config/launch_options.dart';
import 'package:mediroutine/features/doctors/book_doctor_sheet.dart';
import 'package:mediroutine/features/doctors/clinic_pass_sheet.dart';
import 'package:mediroutine/features/vault/vault_screen.dart';
import 'package:mediroutine/features/vault/vault_sheets.dart';
import 'package:mediroutine/main.dart';
import 'package:mediroutine/models/app_notification.dart';
import 'package:mediroutine/models/medical_document.dart';
import 'package:mediroutine/store/app_store.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late AppStore store;

  Future<void> pumpApp(WidgetTester tester, {int tab = 2}) async {
    SharedPreferences.setMockInitialValues({});
    store = AppStore(
      await SharedPreferences.getInstance(),
      clock: () => DateTime(2026, 10, 27, 14, 7),
    )..load();
    final launch = LaunchOptions(noSplash: true, tab: tab);
    launch.applyTo(store);
    tester.view.physicalSize = const Size(390 * 3, 2800 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediRoutineApp(
        store: store,
        api: ApiClient(baseUrl: 'http://localhost:8000'),
        launch: launch,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final f = find.byKey(Key(key));
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  group('Doctors', () {
    testWidgets('lists 6 doctors with the iOS texts; header wording softened', (
      tester,
    ) async {
      await pumpApp(tester);
      expect(find.text('Doctor Consultations'), findsOneWidget);
      expect(find.text('Book specialists & clinic visits'), findsOneWidget);
      expect(find.text('Bookings (1)'), findsOneWidget);
      expect(find.text('Vault (4)'), findsOneWidget);
      expect(find.text('Dr. Rajesh K. Sharma'), findsOneWidget);
      expect(
        find.text('Cardiology • MBBS, MD, DM (Cardiology)'),
        findsOneWidget,
      );
      expect(find.text('3 Open'), findsWidgets);
      expect(
        find.text('Typical queue: 4 waiting • ~14m avg wait'),
        findsOneWidget,
      );
      expect(find.text('₹1,200'), findsOneWidget);
    });

    testWidgets('specialty pills and search filter the list', (tester) async {
      await pumpApp(tester);
      await tapKey(tester, 'specialty-Neurology');
      expect(find.text('Dr. Arvind Hegde'), findsOneWidget);
      expect(find.text('Dr. Rajesh K. Sharma'), findsNothing);

      await tapKey(tester, 'specialty-All');
      await tester.enterText(find.byKey(const Key('doctors-search')), 'apollo');
      await tester.pumpAndSettle();
      expect(find.text('Dr. Priya Nair'), findsOneWidget);
      expect(find.text('Dr. Amit Verma'), findsNothing);
    });

    testWidgets('Bookings tab shows the seeded appointment and its pass', (
      tester,
    ) async {
      await pumpApp(tester);
      await tapKey(tester, 'doctors-tab-bookings');
      expect(find.text('CONFIRMED'), findsOneWidget);
      expect(find.text('TOKEN-#CARD-04'), findsOneWidget);
      expect(find.text('Patient: Ayush'), findsOneWidget);
      expect(find.text('Wed, Oct 28, 2026'), findsOneWidget);
      await tapKey(tester, 'view-pass-${store.appointments.first.id}');
      expect(find.byType(ClinicPassSheet), findsOneWidget);
      expect(find.text('CLINIC ENTRY PASS'), findsOneWidget);
      expect(
        find.text('Scan at clinic reception for priority check-in'),
        findsOneWidget,
      );
      expect(find.text('Reason:'), findsOneWidget);
    });

    testWidgets('Vault pill switches to tab 3', (tester) async {
      await pumpApp(tester);
      await tapKey(tester, 'doctors-tab-vault');
      expect(store.selectedTab, 3);
    });

    testWidgets(
      'booking: slot moves open -> booked, appointment + notification added',
      (tester) async {
        await pumpApp(tester);
        final cardiology = store.doctors.first;
        expect(cardiology.availableSlots, ['09:30 AM', '11:00 AM', '05:00 PM']);
        await tapKey(tester, 'book-slot-${cardiology.id}');
        expect(find.byType(BookDoctorSheet), findsOneWidget);
        expect(find.text('Confirm Booking (₹1,200)'), findsOneWidget);

        await tapKey(tester, 'slot-05:00 PM');
        await tapKey(tester, 'book-confirm');
        expect(find.text('Appointment Confirmed!'), findsOneWidget);
        expect(find.textContaining('confirmed for 05:00 PM'), findsOneWidget);
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        expect(find.byType(BookDoctorSheet), findsNothing);
        expect(cardiology.availableSlots, ['09:30 AM', '11:00 AM']);
        expect(cardiology.filledSlots.last, '05:00 PM');
        expect(store.appointments, hasLength(2));
        final a = store.appointments.first;
        expect(a.timeSlot, '05:00 PM');
        expect(
          a.tokenNumber,
          matches(RegExp(r'^TOKEN-#CARD-(1[2-9]|[2-3]\d|4[0-8])$')),
        );
        expect(
          a.appointmentDate,
          DateTime(2026, 10, 27, 14, 7),
          reason: 'Swift stores today, not the picked date',
        );
        expect(a.isVirtual, isFalse);
        expect(
          a.doctor.availableSlots,
          contains('05:00 PM'),
          reason: 'appointment keeps the doctor as he was (struct copy)',
        );
        expect(
          store.notifications.first.title,
          'Appointment Booked: Dr. Rajesh K. Sharma',
        );
        expect(
          store.notifications.first.type,
          NotificationType.doctorAppointment,
        );
        expect(store.unreadNotificationsCount, 4);
      },
    );

    testWidgets(
      'booked and OT slots are not selectable; default slot is 11:00 AM',
      (tester) async {
        await pumpApp(tester);
        await tapKey(
          tester,
          'book-slot-${store.doctors[1].id}',
        ); // Dr. Priya Nair: 12:00, 04:30 open
        expect(find.byKey(const Key('slot-12:00 PM')), findsOneWidget);
        expect(
          find.byKey(const Key('slot-10:15 AM')),
          findsNothing,
          reason: 'booked slot is not a button',
        );
        expect(find.text('Booked'), findsNWidgets(3));
        expect(find.text('In OT / Rounds'), findsOneWidget);
        expect(find.text('Lunch Break'), findsOneWidget);
        await tapKey(
          tester,
          'book-confirm',
        ); // default "11:00 AM", exactly like Swift
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        expect(store.appointments.first.timeSlot, '11:00 AM');
      },
    );

    testWidgets('empty reason becomes "Specialist Consultation"', (
      tester,
    ) async {
      await pumpApp(tester);
      store.bookAppointment(
        doctor: store.doctors.first,
        slot: '09:30 AM',
        reason: '',
      );
      expect(
        store.appointments.first.reasonForVisit,
        'Specialist Consultation',
      );
    });
  });

  group('Vault', () {
    testWidgets('shows the 4 seeded records, filters and counts', (
      tester,
    ) async {
      await pumpApp(tester, tab: 3);
      expect(find.text('Medical History Vault'), findsOneWidget);
      expect(find.text('Vault (4)'), findsOneWidget);
      expect(find.text('All Records (4)'), findsOneWidget);
      expect(find.text('Comprehensive Lipid Profile & HbA1c'), findsOneWidget);
      expect(find.text('23 Oct 2026'), findsOneWidget);
      expect(find.text('HbA1c:'), findsOneWidget);

      await tapKey(tester, 'cat-diagnosticScan');
      expect(find.text('2D Echocardiogram & Color Doppler'), findsOneWidget);
      expect(find.text('Chest X-Ray PA View'), findsOneWidget);
      expect(find.text('Hospital Discharge Summary'), findsNothing);

      await tapKey(tester, 'cat-all');
      await tester.enterText(find.byKey(const Key('vault-search')), 'doppler');
      await tester.pumpAndSettle();
      expect(find.text('2D Echocardiogram & Color Doppler'), findsOneWidget);
      expect(find.text('Chest X-Ray PA View'), findsNothing);

      await tester.enterText(
        find.byKey(const Key('vault-search')),
        'nabl',
      ); // matches a tag too
      await tester.pumpAndSettle();
      expect(find.text('Comprehensive Lipid Profile & HbA1c'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('vault-search')), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No medical records found'), findsOneWidget);
    });

    testWidgets('detail sheet shows summary, biomarkers and report text', (
      tester,
    ) async {
      await pumpApp(tester, tab: 3);
      await tester.tap(find.text('Chest X-Ray PA View'));
      await tester.pumpAndSettle();
      expect(find.text('Record Details'), findsOneWidget);
      expect(find.text('SCANS & IMAGING'), findsOneWidget);
      expect(find.text('CLINICAL SUMMARY'), findsOneWidget);
      expect(find.text('TELEMETRY BIOMARKERS'), findsOneWidget);
      expect(find.text('OFFICIAL DIAGNOSTIC REPORT TEXT'), findsOneWidget);
      expect(
        find.textContaining(
          'No active cardiopulmonary lesion detected.',
          findRichText: true,
        ),
        findsOneWidget,
      );
      expect(find.text('📎 Apollo_Chest_XRay_PA.dcm (8.5 MB)'), findsOneWidget);
    });

    testWidgets('detail share sends the Swift share text', (tester) async {
      await pumpApp(tester, tab: 3);
      String? shared;
      shareText = (t) async => shared = t;
      await tester.tap(find.text('Hospital Discharge Summary'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('record-share')));
      await tester.pump();
      expect(
        shared,
        startsWith(
          'MediRoutine Medical Report: Hospital Discharge Summary\nDoctor: Max Super Speciality Hospital\nDate: 27 Feb 2026\nFindings: Acute viral gastroenteritis.',
        ),
      );
    });

    testWidgets(
      'Add Medical Record: disabled until a title; defaults; tag split; inserted first',
      (tester) async {
        await pumpApp(tester, tab: 3);
        await tapKey(tester, 'vault-add');
        final save = find.byKey(const Key('rec-save'));
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();
        expect(
          store.medicalDocuments,
          hasLength(4),
          reason: 'save disabled with an empty title',
        );

        await tester.enterText(
          find.byKey(const Key('rec-title')),
          'Thyroid Panel',
        );
        await tester.enterText(
          find.byKey(const Key('rec-tags')),
          'Blood, Routine ,',
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(save);
        await tester.tap(save);
        await tester.pumpAndSettle();

        expect(store.medicalDocuments, hasLength(5));
        final d = store.medicalDocuments.first;
        expect(
          (d.title, d.category, d.doctorOrLabName, d.summary, d.patientName),
          (
            'Thyroid Panel',
            DocumentCategory.labReport,
            'Self Logged',
            'Uploaded diagnostic record',
            'Ayush',
          ),
        );
        expect(d.tags, [
          'Blood',
          'Routine',
          '',
        ], reason: 'Swift keeps the empty entry');
        expect(find.text('Thyroid Panel'), findsOneWidget);
        expect(find.text('Vault (5)'), findsOneWidget);
      },
    );

    testWidgets('Import File adds a softened imported record', (tester) async {
      SharedPreferences.setMockInitialValues({});
      store = AppStore(
        await SharedPreferences.getInstance(),
        clock: () => DateTime(2026, 10, 27, 14, 7),
      )..load();
      tester.view.physicalSize = const Size(390 * 3, 2800 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<AppStore>.value(
            value: store,
            child: VaultScreen(
              pickFile: () async => (name: 'chest_xray_scan.pdf', size: 432000),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('vault-import')));
      await tester.pumpAndSettle();
      final d = store.medicalDocuments.first;
      expect(d.title, 'Chest Xray Scan');
      expect(d.category, DocumentCategory.diagnosticScan);
      expect(d.fileName, 'chest_xray_scan.pdf');
      expect(d.fileSizeString, '432 KB');
      expect(d.doctorOrLabName, 'Imported Document');
      expect(d.tags, ['Imported', 'PDF']);
      expect(
        d.summary,
        "Digital medical document 'chest_xray_scan.pdf' was added to your vault on this device.",
      );
      expect(d.keyMetrics, {'Status': 'Archived', 'Source': 'Device files'});
      expect(d.rawClinicalReportText, isNot(contains('SHA-256')));
      expect(d.rawClinicalReportText, isNot(contains('ISO 15189')));
    });

    testWidgets('cancelled import adds nothing', (tester) async {
      SharedPreferences.setMockInitialValues({});
      store = AppStore(await SharedPreferences.getInstance())..load();
      await tester.pumpWidget(
        MaterialApp(
          home: ChangeNotifierProvider<AppStore>.value(
            value: store,
            child: VaultScreen(pickFile: () async => null),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('vault-import')));
      await tester.pumpAndSettle();
      expect(store.medicalDocuments, hasLength(4));
    });

    testWidgets(
      'Doctor Transition passport shows live counts and exports the summary',
      (tester) async {
        await pumpApp(tester, tab: 3);
        String? shared;
        shareText = (t) async => shared = t;
        await tapKey(tester, 'vault-transfer');
        expect(find.text('Doctor Transition'), findsOneWidget);
        expect(find.text('SUMMARY'), findsOneWidget);
        // Not onboarded in this test: honest placeholders, not invented values.
        expect(find.text('Ayush (Blood Group: Not set)'), findsOneWidget);
        expect(find.text('None recorded'), findsOneWidget);
        expect(find.text('4 Medications'), findsOneWidget);
        expect(find.text('4 Records Included'), findsOneWidget);
        await tapKey(tester, 'transition-export');
        expect(shared, contains('MEDIROUTINE HEALTH SUMMARY FOR YOUR DOCTOR'));
      },
    );
  });

  test('summary text: softened claims, vitals, vault and contacts (DataStore.swift:532-591)', () async {
    SharedPreferences.setMockInitialValues({});
    final s = AppStore(
      await SharedPreferences.getInstance(),
      clock: () => DateTime(2026, 10, 27, 14, 7),
    )..load();
    final text = s.generateDoctorShiftSummary();
    expect(
      text,
      contains(RegExp(r'Generated: Oct 27, 2026 2:07\s+PM')),
    ); // intl puts a narrow no-break space before PM
    expect(text, contains('• Name: Ayush'));
    expect(text, contains('• Known Drug Allergies: None recorded'));
    expect(
      text,
      contains(
        '• Paracetamol 500 mg (Tablet)\n  Directions: Take 1 tablet after food for body ache | Timing: After food\n  Batch: PCM-9421 | Expires in 7 days!',
      ),
    );
    expect(text, contains('• Heart Rate: 72 bpm (Normal)'));
    expect(text, contains('• Blood Pressure: 118/76 mmHg (Normal)'));
    expect(text, contains('• Temperature: 36.6 °C (Normal)'));
    expect(text, contains('• Blood Sugar: 92 mg/dL (Normal)'));
    expect(
      text,
      contains(
        '• [Lab Reports] Comprehensive Lipid Profile & HbA1c (23 Oct 2026) - Dr. Lal PathLabs (NABL ISO 15189)',
      ),
    );
    expect(
      text,
      contains('• Dr. Rajesh Sharma (Family Physician): +91 98111 22334'),
    );
    for (final removed in [
      'Encrypted & Patient-Authorized',
      'Hypertension',
      'Verified by MediRoutine Biotech',
      'VERIFIED MEDICAL VAULT',
    ]) {
      expect(text, isNot(contains(removed)), reason: removed);
    }
  });
}
