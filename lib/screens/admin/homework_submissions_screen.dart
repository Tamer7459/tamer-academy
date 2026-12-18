import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_localizations.dart';
import '../../core/app_theme.dart';
import '../../models/course.dart';
import '../../models/homework_submission.dart';
import '../../services/database_service.dart';
import '../../widgets/file_upload_widget.dart';

class HomeworkSubmissionsScreen extends StatefulWidget {
  const HomeworkSubmissionsScreen({super.key});

  @override
  State<HomeworkSubmissionsScreen> createState() =>
      _HomeworkSubmissionsScreenState();
}

class _HomeworkSubmissionsScreenState extends State<HomeworkSubmissionsScreen> {
  String? _filterCourseId;
  String _filterStatus = 'all'; // all | pending | reviewed
  String _search = '';
  final _searchCtrl = TextEditingController();

  Color _gradeColor(double? g) {
    if (g == null) return AppColors.grayMedium;
    if (g >= 8) return AppColors.success;
    if (g >= 5) return AppColors.warning;
    return AppColors.danger;
  }

  String _formatGrade(double? g) {
    if (g == null) return '';
    final s = g.toStringAsFixed(g.truncateToDouble() == g ? 0 : 2);
    return s.replaceAll('.', ',');
  }

  double _parseGrade(String s) {
    final v = s.replaceAll(',', '.').trim();
    return double.tryParse(v) ?? 0;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations)!;
    final t = l10n.t;
    final db = context.watch<DatabaseService>();
    final lang = l10n.languageCode;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'رجوع',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('كل الواجبات'),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: '${t('search')} (name/email/lesson)',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _search.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () => setState(() {
                              _search = '';
                              _searchCtrl.clear();
                            }),
                          )
                        : null,
                    filled: true,
                    fillColor: const Color(0xFF1E1E22),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFF2B2B30)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFF2B2B30)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(
                        color: AppColors.tealPrimary,
                        width: 1.5,
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  onChanged: (v) =>
                      setState(() => _search = v.trim().toLowerCase()),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: StreamBuilder<List<Course>>(
                        stream: db.coursesStream(),
                        builder: (context, snap) {
                          final courses = snap.data ?? [];
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E1E22),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFF2B2B30),
                              ),
                            ),
                            child: DropdownButton<String?>(
                              value: _filterCourseId,
                              isExpanded: true,
                              underline: const SizedBox(),
                              dropdownColor: const Color(0xFF1E1E22),
                              hint: Text(t('allLevels')),
                              items: [
                                DropdownMenuItem(
                                  value: null,
                                  child: Text(t('allLevels')),
                                ),
                                ...courses.map(
                                  (c) => DropdownMenuItem(
                                    value: c.id,
                                    child: Text(
                                      c.title.getWithFallback(lang),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _filterCourseId = v),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E22),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF2B2B30)),
                      ),
                      child: DropdownButton<String>(
                        value: _filterStatus,
                        underline: const SizedBox(),
                        dropdownColor: const Color(0xFF1E1E22),
                        items: [
                          DropdownMenuItem(
                            value: 'all',
                            child: Text(t('allStatus')),
                          ),
                          DropdownMenuItem(
                            value: 'pending',
                            child: Text(t('pendingHomeworks')),
                          ),
                          DropdownMenuItem(
                            value: 'reviewed',
                            child: Text(t('reviewedHomeworks')),
                          ),
                        ],
                        onChanged: (v) => setState(() => _filterStatus = v!),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<HomeworkSubmission>>(
              stream: db.allHomeworkSubmissionsStream(),
              builder: (context, snap) {
                if (snap.hasError)
                  return Center(child: Text('${t('error')}: ${snap.error}'));
                if (!snap.hasData)
                  return const Center(child: CircularProgressIndicator());
                var list = snap.data!;
                if (_filterCourseId != null)
                  list = list
                      .where((s) => s.courseId == _filterCourseId)
                      .toList();
                if (_filterStatus != 'all')
                  list = list.where((s) => s.status == _filterStatus).toList();
                if (_search.isNotEmpty) {
                  list = list.where((s) {
                    final hay =
                        '${s.userName} ${s.userEmail} ${s.lessonTitle} ${s.courseTitle}'
                            .toLowerCase();
                    return hay.contains(_search);
                  }).toList();
                }
                if (list.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.assignment_outlined,
                          size: 48,
                          color: AppColors.grayLight,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          t('noSubmissions'),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.grayMedium,
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: list.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final s = list[i];
                    final isReviewed = s.isReviewed;
                    return Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Theme.of(
                            context,
                          ).colorScheme.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        s.userName.isEmpty
                                            ? s.userEmail
                                            : s.userName,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 14,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.onSurface,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                      Text(
                                        s.userEmail,
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: AppColors.grayMedium,
                                          decoration: TextDecoration.none,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        (isReviewed
                                                ? AppColors.success
                                                : AppColors.warning)
                                            .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(100),
                                  ),
                                  child: Text(
                                    isReviewed
                                        ? t('homeworkReviewed')
                                        : t('homeworkPending'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: isReviewed
                                          ? AppColors.success
                                          : AppColors.warning,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${s.courseTitle} • ${s.lessonTitle}',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.grayMedium,
                                decoration: TextDecoration.none,
                              ),
                            ),
                            Text(
                              '${s.createdAt.day}/${s.createdAt.month}/${s.createdAt.year} ${s.createdAt.hour}:${s.createdAt.minute.toString().padLeft(2, '0')}',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.grayLight,
                                decoration: TextDecoration.none,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surface,
                                border: Border.all(
                                  color: Theme.of(
                                    context,
                                  ).dividerColor.withValues(alpha: 0.2),
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Align(
                                    alignment: AlignmentDirectional.centerEnd,
                                    child: IconButton(
                                      icon: const Icon(
                                        Icons.copy_rounded,
                                        size: 16,
                                      ),
                                      tooltip: 'نسخ الكود',
                                      onPressed: () async {
                                        await Clipboard.setData(
                                          ClipboardData(text: s.codeAnswer),
                                        );
                                        if (context.mounted)
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text('تم نسخ الكود'),
                                              behavior:
                                                  SnackBarBehavior.floating,
                                            ),
                                          );
                                      },
                                    ),
                                  ),
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      s.codeAnswer,
                                      textDirection: TextDirection.ltr,
                                      textAlign: TextAlign.left,
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 12,
                                        height: 1.6,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onSurface,
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (s.attachments.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              UploadedFileLinks(
                                attachments: s.attachments,
                                ownerName: s.userName,
                                ownerEmail: s.userEmail,
                              ),
                            ],
                            if (isReviewed) ...[
                              const SizedBox(height: 8),
                              if (s.grade != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _gradeColor(
                                      s.grade,
                                    ).withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.star_rounded,
                                        size: 16,
                                        color: _gradeColor(s.grade),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${t('grade')}: ${_formatGrade(s.grade)}/10',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                          color: _gradeColor(s.grade),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (s.feedback.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  '${t('feedback')}: ${s.feedback}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    height: 1.5,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ],
                            ],
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                FilledButton.icon(
                                  onPressed: () => _openReviewDialog(s),
                                  icon: Icon(
                                    isReviewed
                                        ? Icons.edit_rounded
                                        : Icons.rate_review_rounded,
                                    size: 16,
                                  ),
                                  label: Text(t('review')),
                                  style: FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 8,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: () => _showFullCode(s),
                                  icon: const Icon(
                                    Icons.code_rounded,
                                    size: 16,
                                  ),
                                  label: Text(t('viewCode')),
                                ),
                                const Spacer(),
                                IconButton(
                                  onPressed: () => _confirmDelete(s),
                                  icon: const Icon(
                                    Icons.delete_rounded,
                                    color: Colors.red,
                                    size: 18,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showFullCode(HomeworkSubmission s) {
    showDialog(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(
          s.lessonTitle,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                s.codeAnswer,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.left,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                  height: 1.6,
                  decoration: TextDecoration.none,
                ),
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(
              Localizations.of<AppLocalizations>(
                context,
                AppLocalizations,
              )!.t('cancel'),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openReviewDialog(HomeworkSubmission s) async {
    final l10n = Localizations.of<AppLocalizations>(context, AppLocalizations)!;
    final t = l10n.t;
    double grade = s.grade ?? 7;
    final gradeCtrl = TextEditingController(text: _formatGrade(s.grade ?? 7));
    final feedbackCtrl = TextEditingController(text: s.feedback);
    final result = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (context, setState) {
          void syncGrade(String v) {
            final parsed = _parseGrade(v);
            if (parsed >= 0 && parsed <= 10) {
              setState(() => grade = parsed);
            }
          }

          return AlertDialog(
            title: Text(t('reviewHomework')),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${s.userName} — ${s.lessonTitle}',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.grayMedium,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _gradeColor(grade).withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.star_rounded,
                                color: _gradeColor(grade),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${t('grade')}: ${_formatGrade(grade)}/10',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                  color: _gradeColor(grade),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Slider(
                            value: grade.clamp(0, 10),
                            min: 0,
                            max: 10,
                            divisions: 20,
                            label: _formatGrade(grade),
                            onChanged: (v) => setState(() {
                              grade = v;
                              gradeCtrl.text = _formatGrade(v);
                            }),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '0',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.grayLight,
                                ),
                              ),
                              Text(
                                '10',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.grayLight,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: gradeCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: '${t('grade')} (0-10, استخدم , أو .)',
                              hintText: '7,5',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              prefixIcon: const Icon(Icons.edit_rounded),
                            ),
                            onChanged: syncGrade,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'يمكنك كتابة العلامة بالفاصلة مثل 7,5 أو 8,25',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.grayMedium,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // عرض كامل للكود بدون قص
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        border: Border.all(
                          color: Theme.of(
                            context,
                          ).dividerColor.withValues(alpha: 0.15),
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          s.codeAnswer,
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.left,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            height: 1.6,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: feedbackCtrl,
                      maxLines: 5,
                      decoration: InputDecoration(
                        labelText: t('feedback'),
                        hintText: t('feedback'),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(d, false),
                child: Text(t('cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(d, true),
                child: Text(t('save')),
              ),
            ],
          );
        },
      ),
    );
    if (result != true) return;
    final parsedGrade = _parseGrade(gradeCtrl.text);
    final finalGrade = parsedGrade.clamp(0, 10).toDouble();
    try {
      final db = context.read<DatabaseService>();
      await db.reviewHomework(
        s.id,
        grade: finalGrade,
        feedback: feedbackCtrl.text.trim(),
        reviewedBy: 'admin',
      );
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t('homeworkReviewSuccess')),
            backgroundColor: AppColors.success,
          ),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('${t('unknownError')}: $e')));
    }
  }

  void _confirmDelete(HomeworkSubmission s) {
    final t = Localizations.of<AppLocalizations>(context, AppLocalizations)!.t;
    showDialog(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(t('deleteConfirm')),
        content: Text(
          '${t('deleteWarning')}\n\n${s.userEmail} — ${s.lessonTitle}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d),
            child: Text(t('cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () async {
              await context.read<DatabaseService>().deleteHomeworkSubmission(
                s.id,
              );
              if (d.mounted) Navigator.pop(d);
            },
            child: Text(t('delete')),
          ),
        ],
      ),
    );
  }
}
