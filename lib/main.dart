import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app_constants.dart';
import 'core/app_localizations.dart';
import 'core/app_theme.dart';
import 'screens/root_screen.dart';
import 'screens/test_viewer.dart';
import 'services/auth_service.dart';
import 'services/database_service.dart';
import 'state/app_state.dart';
import 'widgets/animus_background.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    await Firebase.initializeApp(options: AppConstants.firebaseWebOptions);
  } else {
    await Firebase.initializeApp();
  }
  // Supabase لتخفيف ضغط Firebase (قراءات/كتابات/تخزين) — يبقى Firebase Auth هو المصدر
  // يُهيأ Supabase في الخلفية حتى لا يؤخر ظهور أول إطار في التطبيق.
  _initSupabase();
  // Keep failed widgets inside the Animus palette instead of Flutter's default
  // large grey error surface, which looks like a broken settings panel.
  ErrorWidget.builder = (details) {
    // Keep the underlying exception in Android logcat and on-screen. The
    // generic Arabic-only fallback concealed the cause of broken mobile pages.
    debugPrint('Widget build failed: ${details.exceptionAsString()}');
    if (details.stack != null) debugPrintStack(stackTrace: details.stack);
    return Container(
      color: const Color(0xFF17171A),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'تعذر تحميل هذا القسم',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFFA8A39A),
                fontSize: 15,
                decoration: TextDecoration.none,
              ),
            ),
            const SizedBox(height: 10),
            SelectableText(
              details.exceptionAsString(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Color(0xFFC9C3BA),
                fontSize: 11,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ),
      ),
    );
  };
  runApp(const TamerAcademyApp());
}

/// تهيئة Supabase في الخلفية (قراءات/كتابات/تخزين فقط، Firebase Auth يبقى الأساس).
Future<void> _initSupabase() async {
  try {
    await Supabase.initialize(
      url: AppConstants.supabaseUrl,
      anonKey: AppConstants.supabaseAnonKey,
      // Reuse Firebase Auth as Supabase's trusted third-party identity.
      // The Supabase project must have the Firebase integration enabled.
      accessToken: () async => FirebaseAuth.instance.currentUser?.getIdToken(),
    );
  } catch (e) {
    debugPrint('Supabase init failed (fallback to Firebase): $e');
  }
}

class TamerAcademyApp extends StatelessWidget {
  const TamerAcademyApp({super.key});

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppState()),
        Provider(create: (_) => AuthService()),
        Provider(create: (_) => DatabaseService()),
      ],
      child: Consumer<AppState>(
        builder: (context, state, _) {
          return MaterialApp(
            navigatorKey: navigatorKey,
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: state.themeMode,
            locale: state.locale,
            scrollBehavior: AppTheme.scrollBehavior,
            onGenerateRoute: (settings) {
              if (settings.name == '/test') {
                return MaterialPageRoute(
                  builder: (_) => const TestViewerScreen(),
                );
              }
              return null;
            },
            builder: (context, child) => AnimusBackground(
              child: ScrollConfiguration(
                behavior: AppTheme.scrollBehavior,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  // Kill Flutter-web yellow underlines + avoid a global grey scrollbar track.
                  child: DefaultTextStyle.merge(
                    style: const TextStyle(
                      decoration: TextDecoration.none,
                      decorationColor: Colors.transparent,
                    ),
                    child: child ?? const SizedBox.shrink(),
                  ),
                ),
              ),
            ),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizationsDelegate(),
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const RootScreen(),
          );
        },
      ),
    );
  }
}
