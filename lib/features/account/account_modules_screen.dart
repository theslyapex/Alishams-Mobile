import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme/app_colors.dart';
import '../../widgets/icon8_glyph.dart';
import '../ai/alishams_ai_screen.dart';
import '../web/in_app_web_screen.dart';

class AccountModulesScreen extends StatefulWidget {
  const AccountModulesScreen({super.key, required this.section});
  final String section;

  @override
  State<AccountModulesScreen> createState() => _AccountModulesScreenState();
}

class _AccountModulesScreenState extends State<AccountModulesScreen> {
  final _client = Supabase.instance.client;
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _data = {};
  List<Map<String, dynamic>> _items = [];

  static const _titles = {
    'finance': 'امور مالی و تراکنش‌ها',
    'documents': 'اسناد و مدارک',
    'credentials': 'کدها و کلیدهای پیگیری',
    'referrals': 'دعوت دوستان',
    'websiteCare': 'نگهداری وب‌سایت',
    'wheel': 'تخفیفات گردونه',
    'baladi': 'بازی بلدی؟',
    'aiHistory': 'تاریخچه Alishams AI',
    'activity': 'فعالیت حساب',
    'siteBuilder': 'قالب‌های وب‌سایت',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<Map<String, dynamic>> _asMaps(dynamic value) {
    if (value is! List) return [];
    return value.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
  }

  Future<Map<String, dynamic>> _invoke(String function, Map<String, dynamic> body) async {
    final response = await _client.functions.invoke(
      function,
      headers: {'Origin': 'https://alishams.ir'},
      body: body,
    );
    final data = response.data;
    if (response.status < 200 || response.status >= 300 || data is! Map || data['ok'] != true) {
      throw Exception(data is Map ? (data['error'] ?? 'دریافت اطلاعات انجام نشد.').toString() : 'پاسخ سرویس معتبر نیست.');
    }
    return Map<String, dynamic>.from(data);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _data = {};
      _items = [];
    });
    try {
      switch (widget.section) {
        case 'websiteCare':
          _data = await _invoke('website-care-subscriptions', {'action': 'mine'});
          _items = _asMaps(_data['subscriptions']);
          break;
        case 'wheel':
          _data = await _invoke('lucky-wheel', {'action': 'history'});
          _items = _asMaps(_data['history'] ?? _data['spins'] ?? _data['recent_spins'] ?? _data['discounts'])
              .where((item) => item['discount_code'] != null)
              .toList();
          break;
        case 'baladi':
          _data = await _invoke('baladi-game', {'action': 'summary'});
          _items = _asMaps(_data['sessions']);
          break;
        case 'aiHistory':
          final user = _client.auth.currentUser;
          if (user == null) throw Exception('برای مشاهده تاریخچه مکالمات وارد حساب کاربری شو.');
          final rows = await _client
              .from('ai_conversations')
              .select('id,title,created_at,last_message_at')
              .eq('user_id', user.id)
              .order('last_message_at', ascending: false)
              .limit(100);
          _items = _asMaps(rows);
          break;
        case 'siteBuilder':
          final user = _client.auth.currentUser;
          if (user == null) throw Exception('برای مشاهده پروژه‌های سایت‌ساز وارد حساب کاربری شو.');
          final rows = await _client
              .from('site_builder_projects')
              .select('id,title,category,current_version,updated_at')
              .eq('user_id', user.id)
              .order('updated_at', ascending: false)
              .limit(50);
          _items = _asMaps(rows);
          break;
        default:
          _data = await _invoke('customer-account', {'action': 'dashboard'});
          if (widget.section == 'finance' || widget.section == 'activity') {
            try {
              _data['plus'] = await _invoke('plus-membership', {'action': 'status'});
            } catch (_) {}
            try {
              final paymentData = await _invoke('bale-payment', {'action': 'list'});
              _data['paymentIntents'] = paymentData['intents'] ?? [];
            } catch (_) {
              _data['paymentIntents'] = [];
            }
            try {
              final careData = await _invoke('website-care-subscriptions', {'action': 'mine'});
              _data['websiteCareSubscriptions'] = careData['subscriptions'] ?? [];
            } catch (_) {
              _data['websiteCareSubscriptions'] = [];
            }
          }
          switch (widget.section) {
            case 'documents':
              _items = _asMaps(_data['projectFiles']);
              break;
            case 'credentials':
              _items = _asMaps(_data['credentials']);
              break;
            case 'referrals':
              _data = Map<String, dynamic>.from(_data['referral'] is Map ? _data['referral'] : {});
              _items = _asMaps(_data['invitations']);
              break;
            case 'activity':
              _items = _buildActivity(_data);
              break;
            case 'finance':
              _items = _buildFinance(_data);
              break;
          }
      }
    } catch (error) {
      _error = error.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> _buildFinance(Map<String, dynamic> data) {
    final rows = <Map<String, dynamic>>[];
    final representedSourceIds = <String>{};
    final projects = _asMaps(data['projects']);
    final payments = _asMaps(data['payments']);
    final projectName = {
      for (final project in projects)
        project['id'].toString(): (project['title'] ?? 'پرداخت پروژه').toString(),
    };

    for (final item in payments) {
      rows.add({
        'title': projectName[item['project_id']?.toString()] ?? 'پرداخت پروژه',
        'source_id': item['id'],
        'amount': item['amount'],
        'status': item['confirmed'] == true ? 'paid' : 'pending',
        'date': item['paid_at'] ?? item['created_at'],
        'detail': item['note'] ?? 'پرداخت ثبت‌شده برای پروژه',
      });
      if (item['id'] != null) representedSourceIds.add(item['id'].toString());
    }

    final confirmedIntentIds = payments
        .where((item) => item['confirmed'] == true && item['payment_intent_id'] != null)
        .map((item) => item['payment_intent_id'].toString())
        .toSet();
    for (final item in _asMaps(data['paymentIntents'])) {
      if (confirmedIntentIds.contains(item['id']?.toString())) continue;
      rows.add({
        'title': 'درخواست پرداخت پروژه',
        'source_id': item['id'],
        'amount': item['amount_toman'] ?? item['amount'],
        'status': item['payment_status'] ?? item['status'] ?? 'pending',
        'date': item['paid_at'] ?? item['created_at'],
        'detail': item['invoice_url'] ?? 'درخواست پرداخت',
      });
      if (item['id'] != null) representedSourceIds.add(item['id'].toString());
    }

    for (final order in _asMaps(data['orders'])) {
      if (order['project_id'] != null) continue;
      final amount = num.tryParse((order['payable_amount'] ?? order['quoted_price'] ?? 0).toString()) ?? 0;
      if (amount <= 0) continue;
      rows.add({
        'title': 'پیشنهاد مالی سفارش · ${order['title'] ?? 'سفارش'}',
        'amount': amount,
        'status': order['status'] ?? 'quoted',
        'date': order['updated_at'] ?? order['created_at'],
        'detail': 'مبلغ اعلام‌شده توسط استودیو · وضعیت: ${_status(order['status'])}',
      });
    }

    final plus = data['plus'] is Map ? Map<String, dynamic>.from(data['plus']) : <String, dynamic>{};
    final plusHistory = _asMaps(plus['purchase_history']);
    for (final item in plusHistory) {
      rows.add({
        'title': 'خرید یا تمدید پلاس+',
        'source_id': item['id'],
        'amount': item['amount_toman'],
        'status': item['payment_status'] ?? 'pending',
        'date': item['paid_at'] ?? item['created_at'],
        'detail': 'عضویت پلاس+ · تخفیف ${_fa(item['discount_percent'])}٪',
      });
      if (item['id'] != null) representedSourceIds.add(item['id'].toString());
    }
    final manualPayment = plus['latest_manual_payment'];
    if (manualPayment is Map &&
        !plusHistory.any((item) => item['id'] != null && item['id'].toString() == manualPayment['id']?.toString())) {
      rows.add({
        'title': 'رسید پرداخت پلاس+',
        'source_id': manualPayment['id'],
        'amount': manualPayment['amount_toman'],
        'status': manualPayment['payment_status'] ?? 'pending',
        'date': manualPayment['created_at'],
        'detail': manualPayment['admin_note'] ?? 'رسید ارسالی برای بررسی',
      });
      if (manualPayment['id'] != null) representedSourceIds.add(manualPayment['id'].toString());
    }

    for (final item in _asMaps(data['baladiCoinRequests'])) {
      rows.add({
        'title': 'خرید سکه بلدی؟ · ${_fa(item['coins'])} سکه',
        'source_id': item['id'],
        'amount': item['amount_toman'],
        'status': item['payment_status'] ?? item['status'] ?? 'pending',
        'date': item['reviewed_at'] ?? item['created_at'],
        'detail': item['request_code'] ?? 'درخواست شارژ بازی',
      });
      if (item['id'] != null) representedSourceIds.add(item['id'].toString());
    }
    for (final item in _asMaps(data['bazaarPurchases'])) {
      rows.add({
        'title': item['diamonds'] != null && (item['diamonds'] as num) > 0
            ? 'خرید الماس بلدی؟ · ${_fa(item['diamonds'])} الماس'
            : 'خرید درون‌برنامه‌ای بلدی؟ · ${_fa(item['coins'])} سکه',
        'source_id': item['id'],
        'amount': _bazaarAmount(item['product_id']?.toString()),
        'status': item['status'] ?? 'credited',
        'date': item['credited_at'] ?? item['created_at'],
        'detail': 'بازار · ${item['product_id'] ?? 'بسته سکه'}',
      });
      if (item['id'] != null) representedSourceIds.add(item['id'].toString());
    }
    for (final item in _asMaps(data['websiteCareSubscriptions'])) {
      rows.add({
        'title': 'اشتراک نگهداری وب‌سایت',
        'amount': item['final_price'],
        'status': item['payment_status'] ?? 'pending',
        'date': item['created_at'],
        'detail': item['website_url'] ?? item['plan_name'] ?? 'نگهداری وب‌سایت',
      });
      if (item['id'] != null) representedSourceIds.add(item['id'].toString());
    }

    // Gateway attempts are the authoritative source for online payment outcomes,
    // including failed, canceled, expired and still-pending transactions.
    for (final item in _asMaps(data['zibalTransactions'])) {
      final sourceId = item['source_id']?.toString();
      if (sourceId != null && representedSourceIds.contains(sourceId)) continue;
      final sourceType = (item['source_type'] ?? '').toString().toLowerCase();
      final title = sourceType.contains('donat') || sourceType.contains('support') || sourceType.contains('contribution')
          ? 'حمایت مالی از استودیو'
          : sourceType.contains('baladi') || sourceType.contains('coin')
              ? 'خرید سکه و الماس بلدی؟'
              : sourceType.contains('plus')
                  ? 'خرید عضویت پلاس+'
                  : sourceType.contains('project')
                      ? 'پرداخت پروژه'
                      : 'پرداخت آنلاین';
      final trackId = item['zibal_track_id']?.toString();
      final refNumber = item['zibal_ref_number']?.toString();
      final message = item['zibal_message']?.toString();
      rows.add({
        'title': title,
        'amount': item['amount_toman'],
        'status': item['status'] ?? 'pending',
        'date': item['verified_at'] ?? item['updated_at'] ?? item['created_at'],
        'detail': [
          'زیبال',
          if (trackId != null && trackId.isNotEmpty) 'کد پیگیری: $trackId',
          if (refNumber != null && refNumber.isNotEmpty) 'شماره مرجع: $refNumber',
          if (message != null && message.isNotEmpty) message,
        ].join(' · '),
      });
    }

    rows.sort((a, b) {
      final left = DateTime.tryParse((a['date'] ?? '').toString()) ?? DateTime(1970);
      final right = DateTime.tryParse((b['date'] ?? '').toString()) ?? DateTime(1970);
      return right.compareTo(left);
    });
    return rows;
  }

  List<Map<String, dynamic>> _buildActivity(Map<String, dynamic> data) {
    final rows = <Map<String, dynamic>>[];
    void addAll(dynamic values, String title, String Function(Map<String, dynamic>) detail) {
      for (final item in _asMaps(values)) {
        rows.add({
          'title': title,
          'detail': detail(item),
          'date': item['updated_at'] ?? item['created_at'] ?? item['paid_at'],
        });
      }
    }

    addAll(data['orders'], 'سفارش', (item) => item['title']?.toString() ?? _status(item['status']));
    addAll(data['orderEvents'], 'به‌روزرسانی سفارش', (item) => item['public_message']?.toString() ?? _status(item['status']));
    addAll(data['projects'], 'پروژه', (item) => item['title']?.toString() ?? _status(item['status']));
    addAll(data['projectHistory'], 'به‌روزرسانی پروژه', (item) => item['public_message']?.toString() ?? item['description']?.toString() ?? _status(item['status']));
    addAll(data['payments'], 'پرداخت', (item) => '${_fa(item['amount'])} تومان · ${item['confirmed'] == true ? 'تأییدشده' : 'در انتظار بررسی'}');
    addAll(data['paymentIntents'], 'درخواست پرداخت', (item) => '${_fa(item['amount_toman'] ?? item['amount'])} تومان · ${_status(item['payment_status'] ?? item['status'])}');
    addAll(data['projectFiles'], 'سند پروژه', (item) => item['file_name']?.toString() ?? 'فایل به پروژه اضافه شد');
    addAll(data['requests'], 'پشتیبانی', (item) => item['subject']?.toString() ?? _status(item['status']));
    addAll(data['messages'], 'پیام پشتیبانی', (item) => item['message_body']?.toString() ?? 'پیام جدید');
    addAll(data['notifications'], 'اعلان', (item) => item['title']?.toString() ?? item['body']?.toString() ?? 'اعلان حساب');

    final plus = data['plus'] is Map ? Map<String, dynamic>.from(data['plus']) : <String, dynamic>{};
    addAll(plus['purchase_history'], 'تراکنش Plus+', (item) => '${_fa(item['amount_toman'])} تومان · ${_status(item['payment_status'])}');
    addAll(plus['reels'], 'درخواست بازدید ریلز', (item) => _status(item['status']));
    addAll(plus['domains'], 'درخواست بررسی دامنه', (item) => item['desired_domain']?.toString() ?? _status(item['status']));
    final referral = data['referral'] is Map ? Map<String, dynamic>.from(data['referral']) : <String, dynamic>{};
    addAll(referral['invitations'], 'دعوت دوست', (item) => _status(item['status']));
    addAll(data['baladiCoinRequests'], 'خرید سکه بلدی؟', (item) => '${_fa(item['coins'])} سکه · ${_status(item['payment_status'] ?? item['status'])}');
    addAll(data['websiteCareSubscriptions'], 'اشتراک نگهداری وب‌سایت', (item) => item['website_url']?.toString() ?? _status(item['status']));

    rows.sort((a, b) {
      final left = DateTime.tryParse((a['date'] ?? '').toString()) ?? DateTime(1970);
      final right = DateTime.tryParse((b['date'] ?? '').toString()) ?? DateTime(1970);
      return right.compareTo(left);
    });
    return rows;
  }

  num? _bazaarAmount(String? productId) {
    const prices = <String, int>{
      'alishams_baladi_coin_1000': 20000,
      'alishams_baladi_coin_2500': 45000,
      'alishams_baladi_coin_6000': 162000,
      'alishams_baladi_coin_12000': 225000,
      'alishams_baladi_coin_25000': 455000,
      'alishams_baladi_coin_100000': 1500000,
      'alishams_baladi_diamond_10': 99000,
    };
    return prices[productId];
  }

  String _fa(dynamic value) => (int.tryParse(value?.toString() ?? '') ?? (value is num ? value.toInt() : 0)).toString().replaceAllMapped(
        RegExp(r'\d'),
        (match) => String.fromCharCode(match.group(0)!.codeUnitAt(0) + 1728),
      );

  String _date(dynamic value) {
    final date = DateTime.tryParse((value ?? '').toString())?.toLocal();
    if (date == null) return '—';
    return '${_fa(date.year)}/${_fa(date.month)}/${_fa(date.day)} · ${_fa(date.hour.toString().padLeft(2, '0'))}:${_fa(date.minute.toString().padLeft(2, '0'))}';
  }

  String _status(dynamic value) {
    final raw = (value ?? '').toString().toLowerCase();
    return {
      'paid': 'پرداخت تأییدشده',
      'paid_review': 'پرداخت تأیید شده، در انتظار تطبیق',
      'sandbox_paid': 'پرداخت آزمایشی',
      'test_paid': 'پرداخت آزمایشی',
      'verification_pending': 'در انتظار تأیید پرداخت',
      'confirmed': 'تأییدشده',
      'verified': 'تأییدشده',
      'approved': 'تأییدشده',
      'credited': 'اعتبار واریزشده',
      'consumed': 'خرید تکمیل‌شده',
      'pending': 'در انتظار بررسی',
      'reviewing': 'در حال بررسی',
      'precheckout': 'در حال پرداخت',
      'failed': 'ناموفق',
      'rejected': 'ردشده',
      'cancelled': 'لغوشده',
      'canceled': 'لغوشده',
      'requested': 'در انتظار پرداخت',
      'processing': 'در حال پردازش',
      'refunded': 'مستردشده',
      'reversed': 'برگشت‌خورده',
      'timeout': 'مهلت پرداخت تمام شد',
      'aborted': 'لغوشده',
      'expired': 'منقضی‌شده',
      'active': 'فعال',
      'contacted': 'در حال هماهنگی',
      'new': 'ثبت‌شده',

      'awaiting_customer': 'در انتظار پاسخ شما',
      'quoted': 'پیشنهاد قیمت ارسال شده',
      'accepted': 'پذیرفته‌شده',
      'converted': 'تبدیل‌شده به پروژه',
      'open': 'باز',
      'answered': 'پاسخ داده‌شده',
      'closed': 'بسته‌شده',
      'in_progress': 'در حال اجرا',
      'not_started': 'شروع نشده',
      'on_hold': 'متوقف‌شده',
      'qualified': 'تأییدشده',
      'unqualified': 'واجد شرایط نیست',
      'redeemed': 'استفاده‌شده',
      'completed': 'تکمیل‌شده',
    }[raw] ?? (raw.isEmpty ? 'ثبت‌شده' : raw);
  }

  Future<void> _copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('کپی شد.')));
  }

  void _openWeb(String title, String path) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => InAppWebScreen(title: title, url: 'https://alishams.ir/$path'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(
          title: Text(_titles[widget.section] ?? 'مرکز حساب'),
          actions: [IconButton(onPressed: _loading ? null : _load, tooltip: 'به‌روزرسانی', icon: const Icon(Icons.refresh_rounded))],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? _errorState(c)
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
                      children: _content(c),
                    ),
                  ),
      ),
    );
  }

  Widget _errorState(AppColors c) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, size: 42, color: c.muted),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: c.muted)),
              const SizedBox(height: 16),
              FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('تلاش دوباره')),
            ],
          ),
        ),
      );

  List<Widget> _content(AppColors c) {
    switch (widget.section) {
      case 'finance':
        return _financeContent(c);
      case 'documents':
        return _documentsContent(c);
      case 'credentials':
        return _credentialsContent(c);
      case 'referrals':
        return _referralsContent(c);
      case 'websiteCare':
        return _websiteCareContent(c);
      case 'wheel':
        return _wheelContent(c);
      case 'baladi':
        return _baladiContent(c);
      case 'aiHistory':
        return _aiHistoryContent(c);
      case 'activity':
        return _activityContent(c);
      case 'siteBuilder':
        return _siteBuilderContent(c);
      default:
        return [_empty('این بخش هنوز آماده نشده است.', c)];
    }
  }

  List<Widget> _financeContent(AppColors c) {
    final paid = _items.where((x) => ['paid', 'confirmed', 'verified', 'approved', 'credited', 'consumed'].contains((x['status'] ?? '').toString().toLowerCase())).fold<num>(0, (sum, x) => sum + (num.tryParse((x['amount'] ?? 0).toString()) ?? 0));
    final pending = _items.where((x) => ['pending', 'reviewing', 'precheckout', 'verification_pending', 'paid_review'].contains((x['status'] ?? '').toString().toLowerCase())).fold<num>(0, (sum, x) => sum + (num.tryParse((x['amount'] ?? 0).toString()) ?? 0));
    final projects = _asMaps(_data['projects']);
    final payments = _asMaps(_data['payments']);
    final outstanding = projects.fold<num>(0, (sum, project) {
      final projectPayments = payments.where((payment) => payment['project_id']?.toString() == project['id']?.toString() && payment['confirmed'] == true);
      final paidForProject = projectPayments.fold<num>(0, (total, payment) => total + (num.tryParse((payment['amount'] ?? 0).toString()) ?? 0));
      final total = num.tryParse((project['total_price'] ?? 0).toString()) ?? 0;
      final discount = num.tryParse((project['discount_amount'] ?? 0).toString()) ?? 0;
      return sum + (total - discount - paidForProject).clamp(0, double.infinity);
    });
    return [
      _heroCard(c, 'سوابق مالی حساب', 'تراکنش‌ها و درخواست‌های پرداخت متصل به حساب وب‌سایت'),
      const SizedBox(height: 13),
      Row(children: [
        Expanded(child: _metric(c, 'پرداخت‌های تأییدشده', '${_fa(paid)} تومان', const Color(0xFFB8F36B))),
        const SizedBox(width: 10),
        Expanded(child: _metric(c, 'در انتظار بررسی', '${_fa(pending)} تومان', const Color(0xFFFFC078))),
      ]),
      const SizedBox(height: 10),
      _metric(c, 'مانده تسویه پروژه‌ها', '${_fa(outstanding)} تومان', const Color(0xFF8DBBFF)),
      const SizedBox(height: 18),
      _sectionHeader('تراکنش‌ها', '${_fa(_items.length)} مورد'),
      if (_items.isEmpty) _empty('هنوز تراکنش یا درخواست مالی برای این حساب ثبت نشده است.', c),
      ..._items.map((item) => _recordCard(c, item['title']?.toString() ?? 'تراکنش', item['detail']?.toString() ?? '', item['amount'] == null ? '' : '${_fa(item['amount'])} تومان', _status(item['status']), _date(item['date']))),
      const SizedBox(height: 16),
      _actionButton(c, 'خرید سکه و الماس بلدی؟', () => _openWeb('فروشگاه بلدی؟', 'game-coins.html')),
    ];
  }

  List<Widget> _documentsContent(AppColors c) {
    final projects = _asMaps(_data['projects']);
    final names = {for (final p in projects) p['id'].toString(): (p['title'] ?? 'پروژه').toString()};
    return [
      _heroCard(c, 'مرکز اسناد و مدارک', 'فایل‌ها و رسیدهای مرتبط با پروژه‌های حساب'),
      const SizedBox(height: 14),
      if (_items.isEmpty) _empty('هنوز سندی برای این حساب ثبت نشده است.', c),
      ..._items.map((item) {
        final title = item['file_name'] ?? item['name'] ?? 'سند پروژه';
        final project = names[item['project_id']?.toString()] ?? 'پروژه';
        final detail = [project, item['description'], _date(item['created_at'])].where((x) => x != null && x.toString().isNotEmpty).join(' · ');
        final url = (item['download_url'] ?? item['public_url'] ?? item['external_url'] ?? item['url'])?.toString();
        final fileId = item['id']?.toString();
        final canDownload = item['file_type'] == null || item['file_type'] == 'upload';
        final action = url != null && url.isNotEmpty
            ? () => _openUrl(url)
            : canDownload && fileId != null
                ? () => _downloadProjectFile(fileId)
                : null;
        return _recordCard(c, title.toString(), detail, item['file_size'] == null ? '' : '${_fa(item['file_size'])} بایت', item['file_type']?.toString() ?? 'سند', _date(item['created_at']), onTap: action);
      }),
    ];
  }

  List<Widget> _credentialsContent(AppColors c) => [
        _heroCard(c, 'کدها و کلیدهای پیگیری', 'اطلاعات پیگیری سفارش‌ها، پروژه‌ها و گفت‌وگوهای متصل به حساب'),
        const SizedBox(height: 14),
        if (_items.isEmpty) _empty('هنوز کد پیگیری برای این حساب ثبت نشده است.', c),
        ..._items.map((item) => Container(
              margin: const EdgeInsets.only(bottom: 11),
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(17), border: Border.all(color: c.line)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item['title']?.toString() ?? 'کد پیگیری', style: const TextStyle(fontWeight: FontWeight.w900)),
                const SizedBox(height: 9),
                _copyRow(c, 'کد پیگیری', item['tracking_code']?.toString() ?? ''),
                if ((item['private_key'] ?? '').toString().isNotEmpty) _copyRow(c, 'کلید خصوصی', item['private_key'].toString()),
                if ((item['private_key'] ?? '').toString().isEmpty) ...[
                  Text('کلید خصوصی قبلی قابل بازیابی نیست. با صدور کلید جدید، کلید قبلی باطل می‌شود.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted, height: 1.8)),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _rotateCredential(item),
                    icon: const Icon(Icons.key_rounded, size: 17),
                    label: const Text('صدور کلید جدید'),
                  ),
                ],
              ]),
            )),
      ];

  List<Widget> _referralsContent(AppColors c) {
    final code = (_data['code'] ?? '').toString();
    final link = code.isEmpty ? '' : 'https://alishams.ir/register.html?ref=$code';
    final qualified = _items.where((x) => x['status'] == 'qualified').length;
    final reward = _data['reward'] is Map ? Map<String, dynamic>.from(_data['reward']) : null;
    return [
      _heroCard(c, 'دعوت دوستان', 'با دعوت دوستان، پس از تکمیل شرایط برنامه پاداش دریافت کن.'),
      const SizedBox(height: 14),
      _metric(c, 'کد دعوت اختصاصی', code.isEmpty ? 'در دسترس نیست' : code, c.secondary, action: code.isEmpty ? null : () => _copy(code)),
      const SizedBox(height: 10),
      _metric(c, 'پیوند دعوت', link.isEmpty ? 'در دسترس نیست' : 'کپی پیوند دعوت', c.tertiary, action: link.isEmpty ? null : () => _copy(link)),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _metric(c, 'دعوت‌های ثبت‌شده', _fa(_items.length), c.secondary)),
        const SizedBox(width: 10),
        Expanded(child: _metric(c, 'دعوت‌های تأییدشده', _fa(qualified), const Color(0xFFB8F36B))),
      ]),
      const SizedBox(height: 16),
      if (reward != null) _recordCard(c, 'پاداش دعوت', 'کد تخفیف: ${reward['discount_code'] ?? '—'}', '${_fa(reward['discount_percent'])}٪', _status(reward['status']), '', onTap: reward['discount_code'] == null ? null : () => _copy(reward['discount_code'].toString())),
      if (_items.isEmpty) _empty('هنوز دعوتی با کد اختصاصی تو ثبت نشده است.', c),
      ..._items.map((item) => _recordCard(c, 'دعوت ثبت‌شده', 'تاریخ ثبت: ${_date(item['created_at'])}', '', _status(item['status']), _date(item['created_at']))),
    ];
  }

  List<Widget> _websiteCareContent(AppColors c) => [
        _heroCard(c, 'نگهداری وب‌سایت', 'وضعیت اشتراک، درخواست‌ها و سوابق خدمات نگهداری'),
        const SizedBox(height: 14),
        if (_items.isEmpty) _empty('هنوز اشتراک یا درخواستی برای این حساب ثبت نشده است.', c),
        ..._items.map((item) {
          final endsAt = DateTime.tryParse((item['ends_at'] ?? '').toString());
          final remaining = endsAt == null ? '' : endsAt.isAfter(DateTime.now())
              ? ' · ${_fa(endsAt.difference(DateTime.now()).inDays)} روز باقی‌مانده'
              : ' · پایان‌یافته';
          final detail = [
            item['website_url'] == null ? null : 'وب‌سایت: ${item['website_url']}',
            'شروع: ${_date(item['starts_at'])}',
            'پایان: ${_date(item['ends_at'])}$remaining',
            (item['discount_percent'] ?? 0) == 0 ? null : 'تخفیف: ${_fa(item['discount_percent'])}٪',
          ].where((part) => part != null).join(' · ');
          return _recordCard(
            c,
            item['plan_name']?.toString() ?? 'پلن نگهداری سایت',
            detail,
            '${_fa(item['final_price'])} تومان',
            '${_status(item['status'])} · ${_status(item['payment_status'])}',
            _date(item['created_at']),
          );
        }),
        const SizedBox(height: 12),
        _actionButton(c, 'مشاهده پلن‌های نگهداری', () => _openWeb('نگهداری وب‌سایت', 'website-care.html')),
      ];

  List<Widget> _wheelContent(AppColors c) => [
        _heroCard(c, 'کدهای تخفیف گردونه', 'کدهای اختصاصی حساب، مهلت استفاده و وضعیت هر جایزه'),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: _metric(c, 'چرخش مصرف‌شده', _fa(_data['spins_used']), c.secondary)),
          const SizedBox(width: 10),
          Expanded(child: _metric(c, 'سهمیه چرخش', _fa(_data['spins_limit']), const Color(0xFFB8F36B))),
        ]),
        const SizedBox(height: 14),
        if (_items.isEmpty) _empty('در حال حاضر کد تخفیف قابل نمایشی برای این حساب برنگشته است. وضعیت سهمیه چرخش در بالا نمایش داده می‌شود.', c),
        ..._items.map((item) {
          final created = DateTime.tryParse((item['created_at'] ?? '').toString());
          final expiry = created?.add(const Duration(days: 7));
          final expired = expiry != null && expiry.isBefore(DateTime.now());
          return _recordCard(
            c,
            item['reward_label']?.toString() ?? 'جایزه گردونه',
            'کد تخفیف: ${item['discount_code']} · ویژه خدمت: ${item['service_key'] ?? 'همه خدمات'}',
            '${_fa(item['discount_percent'])}٪',
            expired ? 'منقضی‌شده' : 'قابل استفاده',
            expiry == null ? _date(item['created_at']) : 'اعتبار تا ${_date(expiry.toIso8601String())}',
            onTap: item['discount_code'] == null ? null : () => _copy(item['discount_code'].toString()),
          );
        }),
        const SizedBox(height: 8),
        _actionButton(c, 'مشاهده گردونه تخفیف', () => _openWeb('گردونه تخفیف', 'lucky-wheel.html')),
      ];

  List<Widget> _baladiContent(AppColors c) {
    final profile = _data['profile'] is Map ? Map<String, dynamic>.from(_data['profile']) : <String, dynamic>{};
    final coinHistory = _asMaps(_data['coin_history']);
    final totalSeconds = int.tryParse((profile['total_play_seconds'] ?? 0).toString()) ?? 0;
    final totalHours = totalSeconds ~/ 3600;
    final totalMinutes = (totalSeconds % 3600) ~/ 60;
    final totalDuration = totalHours > 0
        ? '${_fa(totalHours)} ساعت و ${_fa(totalMinutes)} دقیقه'
        : totalSeconds > 0 && totalMinutes == 0
            ? 'کمتر از یک دقیقه'
            : '${_fa(totalMinutes)} دقیقه';
    final stats = [
      ['موجودی سکه', '${_fa(profile['coins'])}'],
      ['موجودی الماس', _fa(profile['diamonds'])],
      ['مرحله فعلی', _fa(profile['current_level'])],
      ['مراحل تکمیل‌شده', _fa(profile['levels_completed'])],
      ['کلمات پیدا‌شده', _fa(profile['words_found'])],
      ['واژه‌های اضافه', _fa(profile['bonus_words_found'])],
      ['راهنماهای مصرف‌شده', _fa(profile['hints_used'])],
      ['دفعات بازی', _fa(profile['sessions_count'])],
      ['بردها', _fa(profile['wins'])],
      ['باخت‌ها', _fa(profile['losses'])],
      ['روزهای ورود متوالی', _fa(profile['daily_streak'])],
      ['زمان کل بازی', totalDuration],
      ['آخرین بازی', profile['last_played_at'] == null ? 'هنوز بازی نکرده‌ای' : _date(profile['last_played_at'])],
    ];
    return [
      _heroCard(c, 'آمار بازی بلدی؟', 'نمایی از وضعیت بازی و رویدادهای حساب متصل به این کاربر'),
      const SizedBox(height: 14),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.8,
        children: stats.map((item) => _metric(c, item[0], item[1], c.secondary)).toList(),
      ),
      const SizedBox(height: 16),
      _sectionHeader('نشست‌های بازی', '${_fa(_items.length)} مورد'),
      if (_items.isEmpty) _empty('هنوز نشست بازی ثبت نشده است.', c),
      ..._items.map((item) => _recordCard(c, 'نشست بازی', 'مرحله ${_fa(item['start_level'])} تا ${_fa(item['end_level'])}', '', item['ended_at'] == null ? 'باز' : 'پایان‌یافته', _date(item['started_at']))),
      const SizedBox(height: 16),
      _sectionHeader('تاریخچه سکه‌ها', '${_fa(coinHistory.length)} رویداد'),
      if (coinHistory.isEmpty) _empty('هنوز رویدادی برای موجودی سکه ثبت نشده است.', c),
      ...coinHistory.map((item) {
        final type = item['event_type']?.toString() ?? '';
        final title = {
          'level_completed': 'پاداش تکمیل مرحله',
          'hint_used': 'مصرف راهنما',
          'hint_clue_used': 'مصرف راهنمای مرحله',
          'daily_streak_reward': 'پاداش ورود متوالی',
          'bonus_word_found': 'پاداش واژه اضافه',
          'word_found': 'کشف واژه',
        }[type] ?? 'تغییر موجودی سکه';
        final delta = num.tryParse((item['coin_delta'] ?? 0).toString()) ?? 0;
        final amount = '${delta > 0 ? '+' : ''}${_fa(delta)} سکه';
        return _recordCard(c, title, item['level_number'] == null ? '' : 'مرحله ${_fa(item['level_number'])}', amount, delta >= 0 ? 'افزایش موجودی' : 'کاهش موجودی', _date(item['created_at']));
      }),
      const SizedBox(height: 12),
      _actionButton(c, 'خرید سکه و الماس', () => _openWeb('فروشگاه سکه بلدی؟', 'game-coins.html')),
    ];
  }

  List<Widget> _aiHistoryContent(AppColors c) => [
        _heroCard(c, 'تاریخچه مکالمات Alishams AI', 'مکالمات ذخیره‌شده حساب در این بخش قابل مشاهده و ادامه هستند؛ حذف مکالمه در دسترس نیست.'),
        const SizedBox(height: 14),
        if (_items.isEmpty) _empty('هنوز مکالمه‌ای برای این حساب ذخیره نشده است.', c),
        ..._items.map((item) => _recordCard(
              c,
              item['title']?.toString() ?? 'مکالمه جدید',
              'آخرین فعالیت: ${_date(item['last_message_at'] ?? item['created_at'])}',
              '',
              'ذخیره‌شده',
              _date(item['created_at']),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AlishamsAiScreen(conversationId: item['id'].toString()))),
            )),
        const SizedBox(height: 10),
        _actionButton(c, 'شروع مکالمه جدید', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AlishamsAiScreen()))),
      ];

  List<Widget> _activityContent(AppColors c) => [
        _heroCard(c, 'فعالیت حساب', 'رویدادهای اصلی سفارش‌ها، پروژه‌ها، پرداخت‌ها و اعلان‌ها'),
        const SizedBox(height: 14),
        if (_items.isEmpty) _empty('هنوز فعالیتی برای این حساب ثبت نشده است.', c),
        ..._items.map((item) => _recordCard(c, item['title']?.toString() ?? 'فعالیت حساب', item['detail']?.toString() ?? '', '', 'ثبت‌شده', _date(item['date']))),
      ];

  List<Widget> _siteBuilderContent(AppColors c) => [
        _heroCard(c, 'قالب‌ها و پروژه‌های سایت‌ساز', 'پروژه‌های ذخیره‌شده متصل به حساب وب‌سایت'),
        const SizedBox(height: 14),
        if (_items.isEmpty) _empty('هنوز وب‌سایتی در سایت‌ساز ذخیره نکرده‌ای.', c),
        ..._items.map((item) => _recordCard(
              c,
              item['title']?.toString() ?? 'وب‌سایت ذخیره‌شده',
              '${item['category'] ?? 'بدون دسته‌بندی'} · نسخه ${_fa(item['current_version'])}',
              '',
              'ذخیره‌شده',
              _date(item['updated_at']),
            )),
        const SizedBox(height: 8),
        _empty('برای ادامه ویرایش پروژه‌های حساب، اتصال امن نشست وب‌سایت به اپلیکیشن باید فعال شود. تا پیش از تکمیل این اتصال، اطلاعات پروژه‌ها فقط به‌صورت خواندنی نمایش داده می‌شوند.', c),
      ];

  Widget _heroCard(AppColors c, String title, String subtitle) => Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF33245E), Color(0xFF172A42), Color(0xFF102C32)]),
          border: Border.all(color: c.line),
        ),
        child: Row(children: [
          const Icon8Glyph(name: 'account', size: 34, color: Color(0xFFB8F36B), fallback: Icons.account_circle_outlined),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 14)),
            const SizedBox(height: 5),
            Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 10, height: 1.8)),
          ])),
        ]),
      );

  Widget _metric(AppColors c, String label, String value, Color accent, {VoidCallback? action}) => InkWell(
        onTap: action,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted)),
            const SizedBox(height: 7),
            Text(value, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: accent, fontWeight: FontWeight.w900)),
            if (action != null) const Align(alignment: Alignment.centerLeft, child: Icon(Icons.copy_rounded, size: 13)),
          ]),
        ),
      );

  Widget _sectionHeader(String title, String trailing) => Row(
        children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900))),
          Text(trailing, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.of(context).muted)),
        ],
      );

  Widget _recordCard(AppColors c, String title, String detail, String amount, String status, String date, {VoidCallback? onTap}) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: c.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: c.line)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12))),
                  if (amount.isNotEmpty) Text(amount, style: TextStyle(color: c.secondary, fontWeight: FontWeight.w900, fontSize: 11)),
                ]),
                if (detail.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 5), child: Text(detail, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted, height: 1.7))),
                const SizedBox(height: 7),
                Row(children: [
                  Expanded(child: Text(status, style: TextStyle(color: c.secondary, fontSize: 10, fontWeight: FontWeight.w700))),
                  Text(date, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c.muted, fontSize: 9)),
                  if (onTap != null) Padding(padding: const EdgeInsets.only(right: 6), child: Icon(Icons.chevron_left_rounded, color: c.muted, size: 17)),
                ]),
              ]),
            ),
          ),
        ),
      );

  Widget _copyRow(AppColors c, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 7),
        child: Row(children: [
          Expanded(child: Text('$label: $value', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted))),
          IconButton(onPressed: value.isEmpty ? null : () => _copy(value), icon: const Icon(Icons.copy_rounded, size: 17), tooltip: 'کپی'),
        ]),
      );

  Widget _actionButton(AppColors c, String title, VoidCallback action) => Padding(
        padding: const EdgeInsets.only(bottom: 9),
        child: SizedBox(width: double.infinity, child: OutlinedButton(onPressed: action, child: Text(title))),
      );

  Widget _empty(String message, AppColors c) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(17), border: Border.all(color: c.line)),
        child: Column(children: [
          Icon(Icons.inbox_outlined, size: 34, color: c.muted),
          const SizedBox(height: 9),
          Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted, height: 1.8)),
        ]),
      );

  Future<void> _downloadProjectFile(String fileId) async {
    try {
      final result = await _invoke('customer-account', {
        'action': 'download_project_file',
        'file_id': fileId,
      });
      final signedUrl = result['signed_url']?.toString();
      if (signedUrl == null || signedUrl.isEmpty) throw Exception('پیوند امن سند دریافت نشد.');
      _openUrl(signedUrl);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _rotateCredential(Map<String, dynamic> item) async {
    final type = item['item_type']?.toString() ?? '';
    final code = item['tracking_code']?.toString() ?? '';
    if (type.isEmpty || code.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('صدور کلید جدید'),
        content: const Text('با صدور کلید تازه، کلید خصوصی قبلی فوراً باطل می‌شود. ادامه می‌دهی؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('صدور کلید')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _invoke('customer-account', {
        'action': 'rotate_credential',
        'item_type': type,
        'tracking_code': code,
      });
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('کلید جدید صادر شد؛ کلید قبلی دیگر معتبر نیست.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  void _openUrl(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => InAppWebScreen(title: 'سند پروژه', url: uri.toString()),
    ));
  }
}
