import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/web_utils_stub.dart' if (dart.library.html) '../utils/web_utils.dart' as web_utils;

import '../core/app_theme.dart';
import 'test_viewer.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../models/app_user.dart';
import 'home_shell.dart';
import 'landing/landing_screen.dart';

class RootScreen extends StatefulWidget {
  const RootScreen({super.key});

  @override
  State<RootScreen> createState() => _RootScreenState();
}

class _RootScreenState extends State<RootScreen> {
  AppUser? _appUser;
  bool _loading = true;
  bool _hookSetup = false;
  int _initialIndex = 1;
  String? _activeUid;
  String? _subscribedUid;

  @override
  void initState() {
    super.initState();
    _loadInitialIndex();
    _listenAuth();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        context.read<DatabaseService>().ensureAITrackExists();
      } catch (_) {}
    });
    if (kIsWeb) {
      web_utils.setupWebHashListener(() {
        if (mounted) setState(() {});
      });
    }
  }

  /// نقرأ فهرس الصفحة المحفوظ مسبقاً حتى لا نضطر لعرض مؤشر تحميل ثانٍ.
  Future<void> _loadInitialIndex() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getInt('home_shell_page_index') ?? 1;
      if (mounted) _initialIndex = saved.clamp(1, 5);
    } catch (_) {}
  }

  void _listenAuth() {
    final auth = context.read<AuthService>();
    final db = context.read<DatabaseService>();

    // مسار سريع: إذا كان Firebase يعرف المستخدم مباشرة (بدون انتظار أول حدث stream).
    final current = auth.currentUser;
    if (current != null) {
      _loadUser(current, db);
    }

    auth.userStream.listen((User? user) {
      if (user == null) {
        _activeUid = null;
        if (mounted) {
          setState(() {
            _appUser = null;
            _loading = false;
          });
        }
        return;
      }
      _loadUser(user, db);
    });
  }

  Future<void> _loadUser(User user, DatabaseService db) async {
    if (_activeUid == user.uid) return;
    _activeUid = user.uid;

    // 1) اعرض المستخدم من الكاش المحلي فوراً (بدون انتظار الشبكة).
    final cached = await _readCachedUser(user.uid);
    if (cached != null && mounted && _activeUid == user.uid) {
      setState(() {
        _appUser = cached;
        _loading = false;
      });
    }

    // 2) حدّث البيانات من Firestore في الخلفية.
    AppUser? appUser;
    try {
      appUser = await db.getUser(user.uid);
    } catch (_) {
      appUser = null;
    }
    if (appUser == null) {
      appUser = AppUser(
        uid: user.uid,
        name: user.displayName ?? user.email?.split('@').first ?? 'Student',
        email: user.email ?? '',
        photoUrl: user.photoURL ?? '',
        createdAt: DateTime.now(),
      );
      try {
        await db.createUser(appUser);
      } catch (_) {}
    }
    if (!mounted || _activeUid != user.uid) return;
    _writeCachedUser(appUser);
    setState(() {
      _appUser = appUser;
      _loading = false;
    });

    // 3) تابع التحديثات الحية.
    if (_subscribedUid != user.uid) {
      _subscribedUid = user.uid;
      db.userStream(user.uid).listen((u) {
        if (u != null && mounted && _activeUid == user.uid) {
          _writeCachedUser(u);
          setState(() => _appUser = u);
        }
      });
    }
  }

  Future<AppUser?> _readCachedUser(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('cached_app_user_$uid');
      if (raw == null) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return AppUser(
        uid: uid,
        name: map['name'] as String? ?? '',
        email: map['email'] as String? ?? '',
        photoUrl: map['photoUrl'] as String? ?? '',
        role: map['role'] as String? ?? 'student',
        accessCourses:
            (map['accessCourses'] as List?)?.cast<String>() ?? const [],
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (map['createdAtMs'] as num?)?.toInt() ?? 0,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  void _writeCachedUser(AppUser user) {
    try {
      SharedPreferences.getInstance().then((prefs) {
        prefs.setString(
          'cached_app_user_${user.uid}',
          jsonEncode({
            'name': user.name,
            'email': user.email,
            'photoUrl': user.photoUrl,
            'role': user.role,
            'accessCourses': user.accessCourses,
            'createdAtMs': user.createdAt.millisecondsSinceEpoch,
          }),
        );
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb && !_hookSetup) {
      _hookSetup = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          web_utils.setupWebTestHook(context);
        } catch (_) {}
      });
    }
    // Web test route: https://tamer-academy.web.app/#/test
    if (kIsWeb && web_utils.isTestRoute()) {
      return const TestViewerScreen();
    }
    if (_loading) {
      return const Scaffold(body: _SplashScreen());
    }
    if (_appUser == null) {
      return const LandingScreen();
    }
    return HomeShell(user: _appUser!, initialIndex: _initialIndex);
  }
}

/// شاشة البداية: شعار الهوية + اسم المنصة
class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppColors.tealPrimary.withValues(alpha: 0.3),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                'assets/logo.png',
                width: 64,
                height: 64,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Tamer Academy',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 28),
          const SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
        ],
      ),
    );
  }
}