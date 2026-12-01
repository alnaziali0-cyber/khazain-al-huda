import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';
import '../../../core/sync/sync_api_client.dart';
import '../../../core/sync/sync_engine.dart';
import '../../../core/sync/sync_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../favorites/application/favorites_controller.dart';
import '../../favorites/domain/favorite_item.dart';
import '../../tasbih/application/tasbih_controller.dart';

class AccountSyncPage extends ConsumerStatefulWidget {
  const AccountSyncPage({super.key});

  @override
  ConsumerState<AccountSyncPage> createState() => _AccountSyncPageState();
}

class _AccountSyncPageState extends ConsumerState<AccountSyncPage> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _verificationCodeController = TextEditingController();
  bool _registerMode = false;
  bool _verificationRequired = false;
  String _role = 'user';
  bool _emailVerified = false;
  bool _busy = false;
  bool _signedIn = false;
  String? _email;
  String? _message;
  SyncRunSummary? _summary;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _verificationCodeController.dispose();
    super.dispose();
  }

  Future<void> _loadSession() async {
    final client = ref.read(syncApiClientProvider);
    final session = await client.sessionStore.hasSession();
    final email = await client.sessionStore.email();
    final role = await client.sessionStore.role();
    final emailVerified = await client.sessionStore.emailVerified();
    if (!mounted) return;
    setState(() {
      _signedIn = session;
      _email = email;
      _role = role ?? 'user';
      _emailVerified = emailVerified;
    });
  }

  Future<void> _authenticate() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final api = ref.read(syncApiClientProvider);
      final session = _registerMode
          ? await api.register(email: _emailController.text, password: _passwordController.text)
          : await api.login(email: _emailController.text, password: _passwordController.text);
      if (!mounted) return;
      _passwordController.clear();
      if (session == null) {
        setState(() {
          _verificationRequired = true;
          _registerMode = false;
          _message = 'أُنشئ الحساب. أدخل رمز التحقق الذي وصل إلى بريدك الإلكتروني قبل تسجيل الدخول.';
        });
        return;
      }
      setState(() {
        _signedIn = true;
        _email = session.email;
        _role = session.role;
        _emailVerified = session.emailVerified;
        _verificationRequired = false;
        _message = _registerMode ? 'أُنشئ الحساب وسُجل الدخول.' : 'تم تسجيل الدخول بنجاح.';
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _message = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyEmail() async {
    final token = _verificationCodeController.text.trim();
    if (token.length < 32) {
      setState(() => _message = 'أدخل رمز التحقق الكامل الذي وصلك بالبريد.');
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      await ref.read(syncApiClientProvider).verifyEmail(token);
      if (!mounted) return;
      _verificationCodeController.clear();
      setState(() {
        _verificationRequired = false;
        _registerMode = false;
        _message = 'تم التحقق من البريد. يمكنك تسجيل الدخول الآن.';
      });
    } on Object catch (error) {
      if (mounted) setState(() => _message = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendVerification() async {
    setState(() { _busy = true; _message = null; });
    try {
      await ref.read(syncApiClientProvider).resendVerification(_emailController.text);
      if (mounted) setState(() => _message = 'إذا كان الحساب يحتاج إلى تحقق، فسيصلك رمز جديد قريباً.');
    } on Object catch (error) {
      if (mounted) setState(() => _message = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _recoverPassword() async {
    final api = ref.read(syncApiClientProvider);
    final email = _emailController.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _message = 'أدخل بريدك الإلكتروني أولاً لطلب إعادة تعيين كلمة المرور.');
      return;
    }
    final tokenController = TextEditingController();
    final passwordController = TextEditingController();
    setState(() { _busy = true; _message = null; });
    try {
      await api.requestPasswordReset(email);
      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('استعادة كلمة المرور'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('إذا كان البريد مرتبطاً بحساب، فسيصلك رمز. أدخله مع كلمة المرور الجديدة.'),
              const SizedBox(height: 12),
              TextField(controller: tokenController, decoration: const InputDecoration(labelText: 'رمز الاستعادة')),
              const SizedBox(height: 8),
              TextField(controller: passwordController, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور الجديدة')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('تغيير كلمة المرور')),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      if (tokenController.text.trim().length < 32 || passwordController.text.length < 10) {
        setState(() => _message = 'تحقق من الرمز، ويجب ألا تقل كلمة المرور الجديدة عن 10 أحرف.');
        return;
      }
      await api.resetPassword(token: tokenController.text, newPassword: passwordController.text);
      if (!mounted) return;
      setState(() => _message = 'تم تغيير كلمة المرور وإبطال الجلسات السابقة. سجّل الدخول بكلمة المرور الجديدة.');
    } on Object catch (error) {
      if (mounted) setState(() => _message = _friendlyError(error));
    } finally {
      tokenController.dispose();
      passwordController.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportAccount() async {
    setState(() { _busy = true; _message = null; });
    try {
      final data = await ref.read(syncApiClientProvider).exportAccount();
      final pretty = const JsonEncoder.withIndent('  ').convert(data);
      await Clipboard.setData(ClipboardData(text: pretty));
      if (mounted) setState(() => _message = 'تم نسخ نسخة JSON من بيانات الحساب إلى الحافظة. احفظها في مكان آمن.');
    } on Object catch (error) {
      if (mounted) setState(() => _message = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteAccount() async {
    final password = TextEditingController();
    final phrase = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
        title: const Text('حذف الحساب نهائياً'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('سيُحذف الحساب وبيانات المزامنة الموجودة على الخادم. لن تُحذف الكتب أو المفضلة أو الملفات المحلية من هذا الجهاز.'),
              const SizedBox(height: 12),
              TextField(controller: password, obscureText: true, onChanged: (_) => setDialogState(() {}), decoration: const InputDecoration(labelText: 'كلمة المرور الحالية')),
              const SizedBox(height: 8),
              const Text('اكتب DELETE MY ACCOUNT للتأكيد.'),
              TextField(controller: phrase, onChanged: (_) => setDialogState(() {}), decoration: const InputDecoration(labelText: 'عبارة التأكيد')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton.tonal(
            onPressed: password.text.isNotEmpty && phrase.text.trim() == 'DELETE MY ACCOUNT'
                ? () => Navigator.pop(dialogContext, true)
                : null,
            child: const Text('حذف نهائي'),
          ),
        ],
        ),
      ),
    );
    if (!mounted || confirmed != true) {
      password.dispose();
      phrase.dispose();
      return;
    }
    setState(() { _busy = true; _message = null; });
    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      await ref.read(syncApiClientProvider).deleteAccount(password: password.text);
      if (!mounted) return;
      setState(() {
        _signedIn = false;
        _email = null;
        _role = 'user';
        _emailVerified = false;
        _summary = null;
        _message = 'حُذف الحساب من الخادم. يجري تنظيف ربط المزامنة المحلي مع الإبقاء على المحتوى الموجود على الجهاز.';
      });
      await database.clearSyncBinding();
      if (mounted) setState(() => _message = 'تم حذف الحساب ومسح ربط المزامنة. بقي المحتوى المحلي كما هو.');
    } on Object catch (error) {
      if (mounted) setState(() => _message = _friendlyError(error));
    } finally {
      password.dispose();
      phrase.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<SyncEngine> _createEngine() async {
    final database = await ref.read(khazaenDatabaseProvider.future);
    final api = ref.read(syncApiClientProvider);
    return SyncEngine(
      database: database,
      api: api,
      applyRemote: ({
        required entityType,
        required recordId,
        required action,
        required payload,
      }) async {
        if (entityType == 'favorite') {
          final controller = ref.read(favoritesProvider.notifier);
          if (action == 'delete') {
            await controller.applyRemoteDelete(recordId);
          } else if (payload != null) {
            await controller.applyRemoteUpsert(FavoriteItem.fromJson(payload));
          }
        } else if (entityType == 'tasbih_state') {
          final count = action == 'delete' ? 0 : payload?['count'];
          if (count is! int || count < 0 || count > 999999) {
            throw const SyncApiException('بيانات المسبحة المستلمة غير صالحة.');
          }
          await ref.read(tasbihCountProvider.notifier).applyRemoteCount(count);
        }
      },
    );
  }

  Future<void> _synchronize() async {
    setState(() {
      _busy = true;
      _message = null;
      _summary = null;
    });
    try {
      final database = await ref.read(khazaenDatabaseProvider.future);
      if (!mounted) return;
      final api = ref.read(syncApiClientProvider);
      final userId = await api.sessionStore.userId();
      if (userId == null || userId.isEmpty) {
        throw const SyncApiException('تعذر قراءة هوية الحساب. سجّل الدخول مرة أخرى.');
      }
      final boundUserId = await database.getBoundSyncUserId();
      var skippedDuringSeed = 0;
      if (boundUserId == null) {
        final consent = await _confirmInitialUpload();
        if (!mounted || consent != true) return;
        skippedDuringSeed = await _seedExistingLocalData(database);
      }
      final engine = await _createEngine();
      final summary = await engine.synchronize();
      if (!mounted) return;
      setState(() {
        _summary = summary;
        _message = 'اكتملت المزامنة. تم إرسال ${summary.pushed} واستلام ${summary.pulled} سجل، مع ${summary.conflicts} تعارض.'
            '${skippedDuringSeed > 0 ? ' تم تجاوز $skippedDuringSeed سجلاً محلياً غير مطابق لحدود المزامنة.' : ''}';
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _message = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool?> _confirmInitialUpload() {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('المزامنة الأولى'),
        content: const Text(
          'يمكن إرسال بياناتك الشخصية الموجودة على هذا الجهاز إلى حسابك: المفضلة، مواضع القراءة، العلامات المرجعية وعدّاد المسبحة. لا تُرسل نصوص القرآن أو الأدعية أو الكتب أو الملفات الصوتية. عند وجود سجل سابق للحساب، تعتمد المزامنة نسخة الخادم عند التعارض. هل توافق على رفع هذه البيانات؟',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('ليس الآن')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('موافقة ومزامنة')),
        ],
      ),
    );
  }

  Future<int> _seedExistingLocalData(KhazaenDatabase database) async {
    var skipped = 0;
    final favorites = ref.read(favoritesProvider);
    for (final item in favorites) {
      final payload = item.toJson();
      if (item.id.trim().isEmpty || item.id.length > 160 || item.title.trim().isEmpty ||
          item.title.length > 300 || item.category.trim().isEmpty || item.category.length > 80 ||
          item.route.length > 300 || item.description.length > 500 ||
          !item.route.startsWith('/') || item.route.startsWith('//') || item.route.contains('://')) {
        skipped++;
        continue;
      }
      await database.enqueueSyncOperation(
        entityType: 'favorite', recordId: item.id, action: 'upsert', payload: payload,
      );
    }

    final bookmarks = await database.listBookmarks();
    for (final item in bookmarks) {
      if (item.id.trim().isEmpty || item.id.length > 160 ||
          !{'quran_ayah', 'quran_surah', 'library_chapter', 'audio_track'}.contains(item.targetType) ||
          item.targetType.length > 40 || item.targetId.trim().isEmpty || item.targetId.length > 200 ||
          item.title.trim().isEmpty || item.title.length > 300 || (item.subtitle?.length ?? 0) > 300 ||
          (item.position != null && item.position! < 0)) {
        skipped++;
        continue;
      }
      await database.enqueueSyncOperation(
        entityType: 'reading_bookmark',
        recordId: item.id,
        action: 'upsert',
        payload: {
          'id': item.id,
          'targetType': item.targetType,
          'targetId': item.targetId,
          'title': item.title,
          'subtitle': item.subtitle,
          'position': item.position,
        },
      );
    }

    final progressItems = await database.listSyncableReadingProgress();
    for (final item in progressItems) {
      final progressRecordId = '${item.scope}::${item.targetId}';
      if (item.targetId.trim().isEmpty || item.targetId.length > 160 ||
          progressRecordId.length > 160 || item.position < 0 ||
          (item.totalUnits != null && item.totalUnits! < item.position)) {
        skipped++;
        continue;
      }
      await database.enqueueSyncOperation(
        entityType: 'reading_progress',
        recordId: progressRecordId,
        action: 'upsert',
        payload: {
          'scope': item.scope,
          'targetId': item.targetId,
          'position': item.position,
          'totalUnits': item.totalUnits,
        },
      );
    }
    await database.enqueueSyncOperation(
      entityType: 'tasbih_state',
      recordId: 'main',
      action: 'upsert',
      payload: {'count': ref.read(tasbihCountProvider)},
    );
    return skipped;
  }

  Future<void> _logout() async {
    setState(() => _busy = true);
    try {
      final serverRevoked = await ref.read(syncApiClientProvider).logout();
      if (!mounted) return;
      setState(() {
        _signedIn = false;
        _email = null;
        _role = 'user';
        _emailVerified = false;
        _summary = null;
        _message = serverRevoked
            ? 'تم تسجيل الخروج وإبطال جلسة الخادم. بقيت بياناتك المحلية دون حذف.'
            : 'حُذفت بيانات الجلسة من هذا الجهاز، لكن تعذر تأكيد إبطال جلسة الخادم بسبب الاتصال. قد تبقى صالحة حتى انتهاء مدتها.';
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _message = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rebindAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إعادة ربط بيانات المزامنة؟'),
        content: const Text(
          'سيُحذف طابور المزامنة المعلّق وإصدارات السجل المحلية المرتبطة بالحساب السابق. لن تُحذف الكتب أو العلامات أو المفضلة من الجهاز. بعد الربط ستُجهّز المفضلة والعلامات ومواضع القراءة وعدّاد المسبحة للمزامنة مع الحساب الجديد.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('متابعة')),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final api = ref.read(syncApiClientProvider);
      final userId = await api.sessionStore.userId();
      if (userId == null || userId.isEmpty) throw const SyncApiException('لا توجد جلسة نشطة.');
      final database = await ref.read(khazaenDatabaseProvider.future);
      if (!mounted) return;
      await database.resetSyncBinding(newUserId: userId);
      final skipped = await _seedExistingLocalData(database);
      if (!mounted) return;
      setState(() => _message = 'أُعيد ربط الجهاز. ابدأ المزامنة لإرسال البيانات المحلية التي وافقت عليها.'
          '${skipped > 0 ? ' تم تجاوز $skipped سجلاً غير مطابق.' : ''}');
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _message = _friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _friendlyError(Object error) {
    if (error is SyncApiException) return error.message;
    if (error is StateError && error.message == 'SYNC_ACCOUNT_MISMATCH') {
      return 'بيانات الجهاز مرتبطة بحساب آخر. استخدم إعادة ربط الحساب بعد مراجعة التنبيه.';
    }
    return 'تعذرت العملية: $error';
  }

  @override
  Widget build(BuildContext context) {
    final api = ref.watch(syncApiClientProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('الحساب والمزامنة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.navyDeep, AppColors.navySoft],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.cloud_sync_outlined, color: AppColors.goldSoft, size: 34),
                SizedBox(height: 12),
                Text('مزامنة بياناتك الشخصية', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 19)),
                SizedBox(height: 6),
                Text('المفضلة، مواضع القراءة، العلامات المرجعية وعدّاد المسبحة. يعمل التطبيق محلياً حتى عند عدم الاتصال.', style: TextStyle(color: Colors.white70, height: 1.5)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(api.isConfigured ? Icons.cloud_done_outlined : Icons.info_outline, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(child: Text(api.configurationMessage, style: Theme.of(context).textTheme.bodySmall)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (!_signedIn) _buildAuthForm(api) else _buildSignedInPanel(),
          if (!_signedIn && _verificationRequired) _buildVerificationForm(api),
          if (_message != null) ...[
            const SizedBox(height: 12),
            Card(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: Padding(padding: const EdgeInsets.all(14), child: Text(_message!)),
            ),
          ],
          if (_summary != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('نتيجة آخر مزامنة', style: TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 10),
                    _SummaryRow(label: 'عمليات أُرسلت', value: _summary!.pushed),
                    _SummaryRow(label: 'تغييرات استُقبلت', value: _summary!.pulled),
                    _SummaryRow(label: 'تعارضات حُسمت لصالح الخادم', value: _summary!.conflicts),
                    _SummaryRow(label: 'عمليات معلّقة', value: _summary!.remaining),
                    _SummaryRow(label: 'مؤشر الخادم', value: _summary!.cursor),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Text(
            'معلومات الخصوصية: لا تُرفع نصوص القرآن أو الأدعية أو الكتب أو الملفات الصوتية إلى خادم المزامنة. تُرسل فقط عناصر التفضيل ومواضع القراءة والعدادات المصرح بها. سجّل الخروج قبل تسليم جهازك لشخص آخر.',
            style: TextStyle(fontSize: 12, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _buildAuthForm(SyncApiClient api) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_registerMode ? 'إنشاء حساب' : 'تسجيل الدخول', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailController,
                enabled: !_busy && api.isConfigured,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(labelText: 'البريد الإلكتروني', prefixIcon: Icon(Icons.email_outlined)),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (!text.contains('@') || !text.contains('.')) return 'أدخل بريداً إلكترونياً صحيحاً.';
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _passwordController,
                enabled: !_busy && api.isConfigured,
                obscureText: true,
                autofillHints: _registerMode ? const [AutofillHints.newPassword] : const [AutofillHints.password],
                decoration: const InputDecoration(labelText: 'كلمة المرور', prefixIcon: Icon(Icons.lock_outline)),
                validator: (value) {
                  final password = value ?? '';
                  if (password.length < 10) return 'يجب أن تتكون كلمة المرور من 10 أحرف على الأقل.';
                  if (password.length > 128) return 'كلمة المرور طويلة جداً.';
                  return null;
                },
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _busy || !api.isConfigured ? null : _authenticate,
                icon: _busy ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.lock_open),
                label: Text(_registerMode ? 'إنشاء الحساب' : 'تسجيل الدخول'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              ),
              TextButton(
                onPressed: _busy ? null : () => setState(() => _registerMode = !_registerMode),
                child: Text(_registerMode ? 'لديك حساب؟ تسجيل الدخول' : 'إنشاء حساب جديد'),
              ),
              if (!_registerMode)
                TextButton.icon(
                  onPressed: _busy || !api.isConfigured ? null : _recoverPassword,
                  icon: const Icon(Icons.lock_reset_outlined),
                  label: const Text('نسيت كلمة المرور؟'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVerificationForm(SyncApiClient api) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('التحقق من البريد الإلكتروني', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('الحساب: ${_emailController.text.trim()}'),
            const SizedBox(height: 8),
            TextField(
              controller: _verificationCodeController,
              enabled: !_busy,
              decoration: const InputDecoration(labelText: 'رمز التحقق المستلم بالبريد'),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _busy || !api.isConfigured ? null : _verifyEmail,
              icon: const Icon(Icons.verified_outlined),
              label: const Text('تأكيد البريد'),
            ),
            TextButton(
              onPressed: _busy || !api.isConfigured ? null : _resendVerification,
              child: const Text('إرسال رمز جديد'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignedInPanel() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(children: [Icon(Icons.verified_user_outlined, color: AppColors.gold), SizedBox(width: 8), Text('الجلسة نشطة', style: TextStyle(fontWeight: FontWeight.w800))]),
            const SizedBox(height: 6),
            Text(_email ?? 'حساب مسجل الدخول'),
            const SizedBox(height: 4),
            Text('الصلاحية: ${_role == 'admin' ? 'مدير' : _role == 'editor' ? 'محرر' : 'مستخدم'} · البريد ${_emailVerified ? 'متحقق' : 'غير متحقق'}', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _synchronize,
              icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.sync),
              label: const Text('مزامنة الآن'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : _rebindAccount,
              icon: const Icon(Icons.switch_account_outlined),
              label: const Text('إعادة ربط الجهاز بحساب آخر'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : _exportAccount,
              icon: const Icon(Icons.download_outlined),
              label: const Text('تصدير بيانات المزامنة ونسخ JSON'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
            ),
            if (_role == 'admin' || _role == 'editor') ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => context.push('/admin-console'),
                icon: const Icon(Icons.admin_panel_settings_outlined),
                label: const Text('إدارة المحتوى والحسابات'),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
              ),
            ],
            const SizedBox(height: 8),
            TextButton.icon(onPressed: _busy ? null : _logout, icon: const Icon(Icons.logout), label: const Text('تسجيل الخروج')),
            TextButton.icon(
              onPressed: _busy ? null : _deleteAccount,
              icon: const Icon(Icons.delete_forever_outlined, color: Colors.redAccent),
              label: const Text('حذف الحساب نهائياً', style: TextStyle(color: Colors.redAccent)),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [Expanded(child: Text(label)), Text('$value', style: const TextStyle(fontWeight: FontWeight.w800))],
        ),
      );
}
