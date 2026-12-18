import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/file_attachment.dart';

class FileUploadService {
  static const _bucket = 'submissions';
  final SupabaseClient _supabase = Supabase.instance.client;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) throw Exception('يجب تسجيل الدخول قبل رفع الملف');
    return user.uid;
  }

  Future<FileAttachment> uploadFile({
    required String assignmentId,
    required Uint8List bytes,
    required String originalName,
    required String mimeType,
    void Function(double progress)? onProgress,
  }) async {
    if (bytes.length > FileAttachment.maxFileSizeBytes) {
      throw Exception(
        'حجم الملف أكبر من ${FileAttachment.maxFileSizeBytes ~/ (1024 * 1024)}MB',
      );
    }
    if (!FileAttachment.allowedMimeTypes.contains(mimeType)) {
      throw Exception('نوع الملف غير مسموح: $mimeType');
    }

    final user = _auth.currentUser;
    if (user == null) {
      throw Exception('يجب تسجيل الدخول قبل رفع الملف');
    }
    final uid = user.uid;
    // Keep the Firebase UID first for Storage policies, then use readable names.
    final userIdentifier = FileAttachment.sanitizeFileName(
      user.displayName ?? user.email?.split('@').first ?? 'student',
    ).replaceAll(RegExp(r'\s+'), '_');
    final cleanName = FileAttachment.sanitizeFileName(originalName);
    final safeAssignmentId = assignmentId
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .replaceAll(RegExp(r'^_+$'), 'submission');
    // Keep the bound below 2^31: Dart's web compiler can wrap `1 << 32`
    // to zero, causing Random.nextInt to throw before the upload starts.
    final uuid =
        '${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(0x7fffffff).toRadixString(16)}';
    final storagePath =
        '$uid/$userIdentifier/$safeAssignmentId/${DateTime.now().microsecondsSinceEpoch}_$cleanName';

    onProgress?.call(0.05);
    try {
      await _supabase.storage
          .from(_bucket)
          .uploadBinary(
            storagePath,
            bytes,
            fileOptions: FileOptions(
              contentType: mimeType,
              cacheControl: '3600',
              upsert: false,
            ),
          )
          .timeout(const Duration(minutes: 2));
      onProgress?.call(1);
    } on TimeoutException {
      throw Exception('انتهت مهلة رفع الملف. تحقق من الاتصال ثم أعد المحاولة.');
    } on StorageException catch (error) {
      throw Exception(_friendlyStorageError(error));
    }

    return FileAttachment(
      id: uuid,
      originalName: cleanName,
      mimeType: mimeType,
      sizeBytes: bytes.length,
      storagePath: storagePath,
      uploadedAt: DateTime.now(),
    );
  }

  Future<void> deleteFile(String storagePath) async {
    _assertOwnPath(storagePath);
    await _supabase.storage.from(_bucket).remove([storagePath]);
  }

  Future<String> getDownloadUrl(String storagePath) async {
    if (_auth.currentUser == null) {
      throw Exception('يجب تسجيل الدخول لفتح المرفق');
    }
    final result = await _supabase.functions.invoke(
      'get-submission-signed-url',
      body: {'storagePath': storagePath},
    );
    final data = result.data;
    final url = data is Map ? data['url'] as String? : null;
    if (url == null || url.isEmpty) {
      throw Exception('تعذر إنشاء رابط مؤقت للملف');
    }
    return url;
  }

  Future<Uint8List> downloadFile(
    String storagePath, {
    String? signedUrl,
  }) async {
    final url = signedUrl ?? await getDownloadUrl(storagePath);
    final response = await http.get(Uri.parse(url));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('تعذر تنزيل الملف (HTTP ${response.statusCode})');
    }
    return response.bodyBytes;
  }

  void _assertOwnPath(String storagePath) {
    final firstFolder = storagePath.split('/').first;
    if (firstFolder != _uid && !firstFolder.endsWith('_${_uid}')) {
      throw Exception('غير مسموح بالوصول إلى هذا الملف');
    }
  }

  String _friendlyStorageError(StorageException error) {
    final message = error.message.toLowerCase();
    if (message.contains('row-level security') ||
        message.contains('unauthorized') ||
        message.contains('permission')) {
      return 'رفض Supabase رفع الملف. تحقق من ربط Firebase وسياسات bucket submissions.';
    }
    if (message.contains('payload') || message.contains('size')) {
      return 'حجم الملف يتجاوز الحد المسموح به.';
    }
    return 'تعذر رفع الملف إلى Supabase: ${error.message}';
  }
}
