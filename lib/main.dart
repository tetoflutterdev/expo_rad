import 'package:camera/camera.dart';
import 'package:expo_rad/features/patient_form/presentation/pages/patient_form_page.dart';
import 'package:expo_rad/shared/models/xray_study_model.dart';
import 'package:flutter/material.dart';
import 'features/scanner/presentation/pages/scanner_page.dart';
import 'features/physics_analyzer/presentation/pages/physics_analyzer_page.dart';
import 'core/database/local_db_service.dart';
import 'features/archive/presentation/pages/archive_page.dart';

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
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.cyanAccent,
          brightness: Brightness.dark,
        ),
      ),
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

  void _handleXrayCaptured(CapturedXrayBundle bundle) {
    setState(() => _capturedBundle = bundle);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          bundle.extractedKvp != null
              ? 'تم استخراج البيانات (${bundle.extractedKvp!.round()} kVp / ${bundle.extractedMas} mAs)'
              : 'تم التقاط الأشعة وفردها بنجاح',
        ),
        action: SnackBarAction(
          label: 'مراجعة الاستمارة',
          onPressed: () => setState(() => _currentIndex = 1),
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
    final List<Widget> tabs = [
      ScannerPage(cameras: _cameras, onXrayCaptured: _handleXrayCaptured),
      PatientFormPage(
        onGoToScanner: () => setState(() => _currentIndex = 0),
        capturedBundle: _capturedBundle,
        onStudyConfirmed: _handleStudyConfirmed,
      ),
      PhysicsAnalyzerPage(
        onGoToScanner: () => setState(() => _currentIndex = 0),
        capturedBundle: _capturedBundle,
        confirmedStudy: _confirmedStudy,
      ),
      ArchivePage(
        refreshTrigger: _archiveRefreshCounter,
        onGoToScanner: () => setState(() => _currentIndex = 0),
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
        title: const Text('ExpoRad • الفيزياء الإشعاعية'),
        centerTitle: true,
      ),
      body: IndexedStack(index: _currentIndex, children: tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.document_scanner_outlined),
            selectedIcon: Icon(Icons.document_scanner),
            label: 'المسح الذكي',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'بيانات الحالة',
          ),
          NavigationDestination(
            icon: Icon(Icons.science_outlined),
            selectedIcon: Icon(Icons.science),
            label: 'التحليل الفيزيائي',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'الأرشيف',
          ),
        ],
      ),
    );
  }
}
