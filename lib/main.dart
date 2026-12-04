import 'package:camera/camera.dart';
import 'package:expo_rad/core/theme/app_theme.dart';
import 'package:expo_rad/features/patient_form/presentation/pages/patient_form_page.dart';
import 'package:expo_rad/shared/models/xray_study_model.dart';
import 'package:flutter/material.dart';
import 'core/database/local_db_service.dart';
import 'features/archive/presentation/pages/archive_page.dart';
import 'features/physics_analyzer/presentation/pages/physics_analyzer_page.dart';
import 'features/scanner/presentation/pages/scanner_page.dart';

late List<CameraDescription> _cameras;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _cameras = await availableCameras();
  runApp(const ExpoRadApp());
}

class ExpoRadApp extends StatelessWidget {
  const ExpoRadApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ExpoRad',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      home: const MainNavigationShell(),
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _currentIndex = 0;
  int _archiveRefreshCounter = 0;

  CapturedXrayBundle? _capturedBundle;
  XrayStudyRecord? _confirmedStudy;

  void _goToTab(int index) {
    if (_currentIndex == index) return;
    setState(() => _currentIndex = index);
  }

  void _handleXrayCaptured(CapturedXrayBundle bundle) {
    setState(() {
      _capturedBundle = bundle;
      _currentIndex = 1; // الانتقال التلقائي لتابة بيانات الحالة فور الالتقاط
    });

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Row(
            children: [
              const Icon(
                Icons.check_circle,
                color: Color(0xFF26E6D9),
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  bundle.extractedKvp != null
                      ? 'تم استخراج البيانات (${bundle.extractedKvp!.round()} kVp / ${bundle.extractedMas} mAs)'
                      : 'تم التقاط الأشعة وفردها بنجاح',
                ),
              ),
            ],
          ),
        ),
      );
  }

  Future<void> _handleStudyConfirmed(XrayStudyRecord record) async {
    await LocalDbService.instance.saveStudy(record);
    if (!mounted) return;
    setState(() {
      _confirmedStudy = record;
      _archiveRefreshCounter++;
      _currentIndex = 2;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool hasUnconfirmedScan =
        _capturedBundle != null &&
        (_confirmedStudy == null ||
            _capturedBundle!.capturedAt.isAfter(_confirmedStudy!.createdAt));

    final List<Widget> tabs = [
      ScannerPage(
        cameras: _cameras,
        onXrayCaptured: _handleXrayCaptured,
        onNext: () => _goToTab(1),
      ),
      PatientFormPage(
        onGoToScanner: () => _goToTab(0),
        capturedBundle: _capturedBundle,
        onStudyConfirmed: _handleStudyConfirmed,
      ),
      PhysicsAnalyzerPage(
        onGoToScanner: () => _goToTab(0),
        capturedBundle: _capturedBundle,
        confirmedStudy: _confirmedStudy,
      ),
      ArchivePage(
        refreshTrigger: _archiveRefreshCounter,
        onGoToScanner: () => _goToTab(0),
        onLoadStudyToAnalyzer: (study) {
          setState(() {
            _confirmedStudy = study;
            _currentIndex = 2;
          });
        },
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF26E6D9).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.verified_outlined,
                color: Color(0xFF26E6D9),
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            const Text('ExpoRad'),
            Text(
              '  •  الفيزياء الإشعاعية',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: Colors.white.withValues(alpha: 0.07),
          ),
        ),
      ),
      body: IndexedStack(index: _currentIndex, children: tabs),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF121D22),
          border: Border(
            top: BorderSide(
              color: const Color(0xFF26E6D9).withValues(alpha: 0.18),
              width: 1,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.45),
              blurRadius: 18,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: _goToTab,
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.document_scanner_outlined),
                selectedIcon: Icon(Icons.document_scanner),
                label: 'المسح الذكي',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: hasUnconfirmedScan,
                  backgroundColor: const Color(0xFF26E6D9),
                  child: const Icon(Icons.assignment_outlined),
                ),
                selectedIcon: const Icon(Icons.assignment),
                label: 'بيانات الحالة',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: _confirmedStudy != null,
                  backgroundColor: Colors.greenAccent,
                  child: const Icon(Icons.science_outlined),
                ),
                selectedIcon: const Icon(Icons.science),
                label: 'التحليل الفيزيائي',
              ),
              const NavigationDestination(
                icon: Icon(Icons.history_outlined),
                selectedIcon: Icon(Icons.history),
                label: 'الأرشيف',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
