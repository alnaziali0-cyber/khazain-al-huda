import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/sync_api_client.dart';
import '../../../core/sync/sync_providers.dart';

class AdminConsolePage extends ConsumerStatefulWidget {
  const AdminConsolePage({super.key});

  @override
  ConsumerState<AdminConsolePage> createState() => _AdminConsolePageState();
}

class _AdminConsolePageState extends ConsumerState<AdminConsolePage> {
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String _role = 'user';
  String _tab = 'content';
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _audit = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final api = ref.read(syncApiClientProvider);
      final profile = await api.authorizedGet('/api/v1/auth/me');
      final role = profile['role'];
      if (role is! String || !{'editor', 'admin'}.contains(role)) {
        throw const SyncApiException('هذا القسم متاح للمحررين والمديرين فقط.', statusCode: 403);
      }
      final items = await api.fetchEditorialItems();
      final users = role == 'admin' ? await api.fetchAdminUsers(limit: 100) : <Map<String, dynamic>>[];
      final audit = role == 'admin' ? await api.fetchAdminAudit(limit: 100) : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _role = role;
        _items = items;
        _users = users;
        _audit = audit;
      });
    } on Object catch (error) {
      if (mounted) setState(() => _error = _friendly(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _friendly(Object error) => error is SyncApiException ? error.message : 'تعذر تنفيذ العملية: $error';

  Future<void> _run(Future<void> Function() action) async {
    setState(() { _busy = true; _error = null; });
    try {
      await action();
      await _loadAfterAction();
    } on Object catch (error) {
      if (mounted) setState(() => _error = _friendly(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadAfterAction() async {
    final api = ref.read(syncApiClientProvider);
    final items = await api.fetchEditorialItems();
    final users = _role == 'admin' ? await api.fetchAdminUsers(limit: 100) : _users;
    final audit = _role == 'admin' ? await api.fetchAdminAudit(limit: 100) : _audit;
    if (!mounted) return;
    setState(() { _items = items; _users = users; _audit = audit; });
  }

  Future<void> _createItem() async {
    final key = TextEditingController();
    final title = TextEditingController();
    final body = TextEditingController();
    final source = TextEditingController(text: '{}');
    var contentType = 'dua';
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('إنشاء مادة تحريرية'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      value: contentType,
                      items: const [
                        DropdownMenuItem(value: 'quran', child: Text('القرآن')),
                        DropdownMenuItem(value: 'dua', child: Text('دعاء')),
                        DropdownMenuItem(value: 'ziyarat', child: Text('زيارة')),
                        DropdownMenuItem(value: 'library', child: Text('كتاب')),
                        DropdownMenuItem(value: 'audio', child: Text('صوتيات')),
                        DropdownMenuItem(value: 'tasbih', child: Text('تسبيح')),
                        DropdownMenuItem(value: 'article', child: Text('مقال')),
                      ],
                      onChanged: (value) => setDialogState(() => contentType = value ?? 'dua'),
                      decoration: const InputDecoration(labelText: 'نوع المحتوى'),
                    ),
                    TextFormField(controller: key, decoration: const InputDecoration(labelText: 'المعرّف الفريد'), validator: _required),
                    TextFormField(controller: title, decoration: const InputDecoration(labelText: 'العنوان'), validator: _required),
                    TextFormField(controller: body, minLines: 3, maxLines: 7, decoration: const InputDecoration(labelText: 'النص / الوصف'), validator: _required),
                    TextFormField(
                      controller: source,
                      minLines: 3,
                      maxLines: 8,
                      decoration: const InputDecoration(
                        labelText: 'بيانات المصدر والحقوق بصيغة JSON',
                        helperText: 'يلزم source_name وauthor وedition وlocator وrights_status وrights_reference للاعتماد.',
                      ),
                      validator: (value) {
                        try {
                          final decoded = jsonDecode(value ?? '');
                          if (decoded is! Map<String, dynamic>) return 'يجب أن يكون JSON كائناً.';
                          return null;
                        } on FormatException {
                          return 'صيغة JSON غير صحيحة.';
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, formKey.currentState?.validate() == true), child: const Text('حفظ كمسودة')),
          ],
        ),
      ),
    );
    if (!mounted || confirmed != true) {
      key.dispose(); title.dispose(); body.dispose(); source.dispose();
      return;
    }
    await _run(() async {
      final metadata = jsonDecode(source.text) as Map<String, dynamic>;
      await ref.read(syncApiClientProvider).createEditorialItem(
        contentType: contentType,
        contentKey: key.text.trim(),
        title: title.text.trim(),
        body: body.text.trim(),
        sourceMetadata: Map<String, Object?>.from(metadata),
      );
    });
    key.dispose(); title.dispose(); body.dispose(); source.dispose();
  }

  Future<void> _editItem(Map<String, dynamic> item) async {
    final id = item['id'] as String? ?? '';
    final expectedVersion = item['version'] is int ? item['version'] as int : 0;
    if (id.isEmpty || expectedVersion < 1) return;
    final title = TextEditingController(text: item['title'] as String? ?? '');
    final body = TextEditingController(text: item['body'] as String? ?? '');
    final source = TextEditingController(
      text: const JsonEncoder.withIndent('  ').convert(item['source_metadata'] is Map ? item['source_metadata'] : <String, Object?>{}),
    );
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تحرير المسودة'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(controller: title, decoration: const InputDecoration(labelText: 'العنوان'), validator: _required),
                TextFormField(controller: body, minLines: 4, maxLines: 9, decoration: const InputDecoration(labelText: 'النص'), validator: _required),
                TextFormField(
                  controller: source,
                  minLines: 3,
                  maxLines: 8,
                  decoration: const InputDecoration(labelText: 'بيانات المصدر والحقوق JSON'),
                  validator: (value) {
                    try {
                      if (jsonDecode(value ?? '') is! Map<String, dynamic>) return 'يجب إدخال كائن JSON.';
                      return null;
                    } on FormatException {
                      return 'صيغة JSON غير صحيحة.';
                    }
                  },
                ),
                const SizedBox(height: 8),
                Text('نسخة السجل الحالية: $expectedVersion. إذا عدّل شخص آخر المادة، سيرفض الخادم هذه النسخة القديمة.', style: Theme.of(context).textTheme.bodySmall),
              ]),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, formKey.currentState?.validate() == true), child: const Text('حفظ التعديلات')),
        ],
      ),
    );
    if (confirmed == true) {
      await _run(() async {
        final metadata = jsonDecode(source.text) as Map<String, dynamic>;
        await ref.read(syncApiClientProvider).updateEditorialItem(
          id,
          expectedVersion: expectedVersion,
          title: title.text.trim(),
          body: body.text.trim(),
          sourceMetadata: Map<String, Object?>.from(metadata),
        );
      });
    }
    title.dispose();
    body.dispose();
    source.dispose();
  }

  String? _required(String? value) => value == null || value.trim().isEmpty ? 'هذا الحقل مطلوب.' : null;

  Future<void> _submitItem(String id) => _run(() async {
    await ref.read(syncApiClientProvider).editorialAction(id, 'submit');
  });

  Future<void> _approveItem(String id) => _run(() async {
    await ref.read(syncApiClientProvider).editorialAction(id, 'approve');
  });

  Future<void> _rejectItem(String id) async {
    final reason = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('رفض المادة'),
        content: TextField(controller: reason, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'سبب الرفض (5 أحرف على الأقل)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, reason.text.trim().length >= 5), child: const Text('تأكيد الرفض')),
        ],
      ),
    );
    if (accepted == true) {
      await _run(() async {
        await ref.read(syncApiClientProvider).editorialAction(id, 'reject', data: {'reason': reason.text.trim()});
      });
    }
    reason.dispose();
  }

  Future<void> _changeRole(String userId, String role) async {
    final label = switch (role) { 'admin' => 'مدير', 'editor' => 'محرر', _ => 'مستخدم' };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تأكيد تغيير الصلاحية'),
        content: Text('سيتم تغيير صلاحية هذا الحساب إلى $label. ستُطبق الصلاحيات الجديدة على الطلبات القادمة.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('تأكيد')),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(() async {
      await ref.read(syncApiClientProvider).changeUserRole(userId, role);
    });
  }

  Future<void> _setActive(String userId, bool active) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(active ? 'إعادة تفعيل الحساب؟' : 'تعطيل الحساب؟'),
        content: Text(active
            ? 'سيتم السماح لهذا المستخدم بتسجيل الدخول من جديد.'
            : 'سيُمنع المستخدم من الدخول وتُبطل جلساته النشطة على الخادم.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('تأكيد')),
        ],
      ),
    );
    if (confirmed != true) return;
    await _run(() async {
      await ref.read(syncApiClientProvider).setUserActive(userId, active);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('إدارة خزائن الهدى'),
        actions: [IconButton(onPressed: _busy || _loading ? null : _load, icon: const Icon(Icons.refresh), tooltip: 'تحديث')],
      ),
      floatingActionButton: !_loading && _error == null && _tab == 'content'
          ? FloatingActionButton.extended(onPressed: _busy ? null : _createItem, icon: const Icon(Icons.add), label: const Text('مادة جديدة'))
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!, textAlign: TextAlign.center), const SizedBox(height: 12), OutlinedButton(onPressed: _load, child: const Text('إعادة المحاولة'))])))
              : Column(
                  children: [
                    if (_busy) const LinearProgressIndicator(minHeight: 2),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Row(children: [
                        Chip(label: Text(_role == 'admin' ? 'مدير النظام' : 'محرر المحتوى')),
                        const SizedBox(width: 8),
                        Expanded(child: Text('كل قرارات النشر تُراجع على الخادم وتُسجّل في سجل تدقيق.', style: Theme.of(context).textTheme.bodySmall)),
                      ]),
                    ),
                    if (_role == 'admin') Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'content', label: Text('المحتوى'), icon: Icon(Icons.article_outlined)),
                          ButtonSegment(value: 'users', label: Text('المستخدمون'), icon: Icon(Icons.manage_accounts_outlined)),
                          ButtonSegment(value: 'audit', label: Text('التدقيق'), icon: Icon(Icons.fact_check_outlined)),
                        ],
                        selected: {_tab},
                        onSelectionChanged: (values) => setState(() => _tab = values.first),
                      ),
                    ),
                    Expanded(
                      child: _tab == 'users' && _role == 'admin'
                          ? _buildUsers()
                          : _tab == 'audit' && _role == 'admin'
                              ? _buildAudit()
                              : _buildContent(),
                    ),
                  ],
                ),
    );
  }

  Widget _buildContent() {
    if (_items.isEmpty) return const Center(child: Text('لا توجد مواد تحريرية على الخادم بعد.'));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
        itemCount: _items.length,
        itemBuilder: (context, index) {
          final item = _items[index];
          final id = item['id'] as String? ?? '';
          final status = item['status'] as String? ?? 'draft';
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Expanded(child: Text(item['title'] as String? ?? 'بدون عنوان', style: const TextStyle(fontWeight: FontWeight.w800))), Chip(label: Text(_statusLabel(status))) ]),
                Text('${item['content_type'] ?? ''} • ${item['content_key'] ?? ''}', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 10),
                Text((item['body'] as String? ?? '').length > 180 ? '${(item['body'] as String).substring(0, 180)}…' : item['body'] as String? ?? ''),
                if (status == 'draft' || status == 'rejected')
                  Wrap(alignment: WrapAlignment.end, spacing: 8, children: [
                    TextButton.icon(onPressed: _busy ? null : () => _editItem(item), icon: const Icon(Icons.edit_outlined), label: const Text('تحرير')),
                    TextButton.icon(onPressed: _busy ? null : () => _submitItem(id), icon: const Icon(Icons.send_outlined), label: const Text('إرسال للمراجعة')),
                  ]),
                if (status == 'in_review' && _role == 'admin')
                  Wrap(alignment: WrapAlignment.end, children: [
                    TextButton.icon(onPressed: _busy ? null : () => _rejectItem(id), icon: const Icon(Icons.cancel_outlined), label: const Text('رفض')),
                    const SizedBox(width: 8),
                    FilledButton.icon(onPressed: _busy ? null : () => _approveItem(id), icon: const Icon(Icons.verified_outlined), label: const Text('اعتماد')),
                  ]),
                if (status == 'rejected' && item['rejection_reason'] is String)
                  Text('سبب الرفض: ${item['rejection_reason']}', style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
              ]),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAudit() {
    if (_audit.isEmpty) return const Center(child: Text('لا توجد أحداث إدارية مسجلة.'));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _audit.length,
        itemBuilder: (context, index) {
          final event = _audit[index];
          final details = event['details'];
          final detailsText = details is Map ? const JsonEncoder.withIndent(' ').convert(details) : '';
          return Card(
            child: ListTile(
              leading: const Icon(Icons.fact_check_outlined),
              title: Text(event['action'] as String? ?? 'حدث إداري'),
              subtitle: Text('المنفذ: ${event['actor_user_id'] ?? 'غير معروف'}\nالمستهدف: ${event['target_user_id'] ?? '—'}\n$detailsText'),
              isThreeLine: true,
            ),
          );
        },
      ),
    );
  }

  Widget _buildUsers() {
    if (_users.isEmpty) return const Center(child: Text('لا توجد حسابات مسجلة.'));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _users.length,
        itemBuilder: (context, index) {
          final user = _users[index];
          final id = user['id'] as String? ?? '';
          final role = user['role'] as String? ?? 'user';
          final active = user['is_active'] == true;
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(user['email'] as String? ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('البريد ${user['email_verified'] == true ? 'متحقق' : 'غير متحقق'} · ${active ? 'نشط' : 'معطل'}', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: DropdownButtonFormField<String>(
                    value: role,
                    decoration: const InputDecoration(labelText: 'الصلاحية', isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'user', child: Text('مستخدم')),
                      DropdownMenuItem(value: 'editor', child: Text('محرر')),
                      DropdownMenuItem(value: 'admin', child: Text('مدير')),
                    ],
                    onChanged: _busy ? null : (value) { if (value != null && value != role) _changeRole(id, value); },
                  )),
                  const SizedBox(width: 12),
                  TextButton(onPressed: _busy ? null : () => _setActive(id, !active), child: Text(active ? 'تعطيل' : 'تفعيل')),
                ]),
              ]),
            ),
          );
        },
      ),
    );
  }

  String _statusLabel(String value) => switch (value) {
    'draft' => 'مسودة',
    'in_review' => 'قيد المراجعة',
    'approved' => 'معتمد',
    'rejected' => 'مرفوض',
    _ => value,
  };
}
