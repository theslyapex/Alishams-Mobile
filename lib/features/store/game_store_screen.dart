import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../theme/app_colors.dart';
import '../../services/bazaar_billing_service.dart';
import '../../widgets/icon8_glyph.dart';
import '../web/in_app_web_screen.dart';

enum GameStoreKind { baladi, codm }

class GameStoreScreen extends StatefulWidget {
  const GameStoreScreen({super.key, required this.kind});
  final GameStoreKind kind;
  @override
  State<GameStoreScreen> createState() => _GameStoreScreenState();
}

class _GameStoreScreenState extends State<GameStoreScreen> {
  static const coinPacks = <int, int>{1000: 20000, 2500: 45000, 6000: 162000, 12000: 225000, 25000: 455000, 100000: 1500000};
  static const codmBase = <int, int>{80:279000,160:555000,240:835000,320:1120000,420:1750000,880:3500000,2400:8750000,5000:17500000,10800:35900000};
  final name = TextEditingController();
  final phone = TextEditingController();
  final gameEmail = TextEditingController();
  final gameName = TextEditingController();
  final gameLevel = TextEditingController();
  final gamePassword = TextEditingController();
  final uid = TextEditingController();
  final transactionRef = TextEditingController();
  int? selected;
  String productType = 'coins';
  String paymentMethod = 'zibal';
  String region = 'Global';
  bool twoFactor = false, otpReady = false, credentialConsent = false, confirmInfo = false, busy = false;
  PlatformFile? receipt;
  DateTime? paymentDate;
  TimeOfDay? paymentTime;
  String? notice;
  bool noticeError = false;

  bool get codm => widget.kind == GameStoreKind.codm;
  int total(int cp) {
    final base = codmBase[cp] ?? 0;
    return base + ((base * .07 / 1000).round() * 1000);
  }
  int get amount {
    if (codm) return total(selected ?? 0);
    if (productType == 'diamonds') return 99000;
    return coinPacks[selected] ?? 0;
  }
  String money(num n) => n.round().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '٬') + ' تومان';
  void message(String value, {bool error = false}) {
    if (!mounted) return;
    setState(() { notice = value; noticeError = error; });
  }

  @override
  void initState() {
    super.initState();
    final user = Supabase.instance.client.auth.currentUser;
    name.text = (user?.userMetadata?['full_name'] ?? user?.userMetadata?['name'] ?? '').toString();
    phone.text = (user?.userMetadata?['phone'] ?? '').toString();
    gameEmail.text = user?.email ?? '';
  }
  @override
  void dispose() {
    name.dispose(); phone.dispose(); gameEmail.dispose(); gameName.dispose(); gameLevel.dispose(); gamePassword.dispose(); uid.dispose(); transactionRef.dispose();
    super.dispose();
  }

  Future<PlatformFile?> pickReceipt() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['jpg','jpeg','png','webp','pdf']);
    if (file == null) return null;
    final fileSize = file.lengthSync() ?? await file.length() ?? 0;
    if (fileSize > (codm ? 5 : 4) * 1024 * 1024) {
      message('حجم رسید بیشتر از حد مجاز است.', error: true);
      return null;
    }
    return file;
  }
  String mime(PlatformFile f) {
    switch ((f.extension ?? '').toLowerCase()) {
      case 'pdf': return 'application/pdf';
      case 'png': return 'image/png';
      case 'webp': return 'image/webp';
      default: return 'image/jpeg';
    }
  }
  Future<List<int>> bytes(PlatformFile f) => f.readAsBytes();
  Future<Map<String,dynamic>> post(String url, Map<String,dynamic> body) async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) throw Exception('برای ادامه ابتدا وارد حساب کاربری شو.');
    final http = HttpClient();
    try {
      final req = await http.postUrl(Uri.parse(url));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      req.headers.set('apikey', 'sb_publishable_UW2Wzzp8Y-KKd82nZHQUKA_RGl876RB');
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer ' + session.accessToken);
      req.headers.set('Origin', 'https://alishams.ir');
      req.write(jsonEncode(body));
      final res = await req.close();
      final raw = await res.transform(utf8.decoder).join();
      final data = jsonDecode(raw);
      if (res.statusCode < 200 || res.statusCode >= 300 || data is! Map || data['ok'] != true) {
        throw Exception(data is Map ? (data['error'] ?? 'درخواست انجام نشد.').toString() : 'پاسخ سرور معتبر نیست.');
      }
      return Map<String,dynamic>.from(data);
    } finally { http.close(force: true); }
  }
  Future<void> openZibal(String source, String id) async {
    final data = await post('https://api.alishams.ir/create.php', {'source_type':source,'source_id':id});
    final uri = Uri.tryParse((data['payment_url'] ?? '').toString());
    if (uri == null || uri.scheme != 'https') throw Exception('لینک پرداخت معتبر دریافت نشد.');
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => InAppWebScreen(title:'پرداخت امن زیبال',url:uri.toString())));
  }

  String? baladiBazaarProductId() {
    if (productType == 'diamonds') return 'alishams_baladi_diamond_10';
    const ids = <int, String>{
      1000: 'alishams_baladi_coin_1000',
      2500: 'alishams_baladi_coin_2500',
      6000: 'alishams_baladi_coin_6000',
      12000: 'alishams_baladi_coin_12000',
      25000: 'alishams_baladi_coin_25000',
      100000: 'alishams_baladi_coin_100000',
    };
    return ids[selected];
  }

  Future<void> purchaseBaladiWithBazaar() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null || client.auth.currentSession == null) {
      throw Exception('برای خرید سکه یا الماس ابتدا وارد حساب کاربری شو.');
    }
    final productId = baladiBazaarProductId();
    if (productId == null) throw Exception('ابتدا یک بسته معتبر انتخاب کن.');
    await BazaarBillingService.connect();

    Map<String, String>? purchase;
    final previous = await BazaarBillingService.purchasedProducts();
    for (final item in previous) {
      if (item['productId'] == productId &&
          item['developerPayload'] == 'baladi:' + user.id) {
        purchase = item;
        break;
      }
    }
    purchase ??= await BazaarBillingService.purchase(
      productId: productId,
      developerPayload: 'baladi:' + user.id,
    );
    final token = purchase['purchaseToken'] ?? '';
    if (token.isEmpty) throw Exception('توکن خرید از بازار دریافت نشد.');

    final response = await client.functions.invoke(
      'mobile-baladi-bazaar-purchase',
      headers: const {'Origin': 'https://alishams.ir'},
      body: {
        'product_id': productId,
        'purchase_token': token,
        'order_id': purchase['orderId'] ?? '',
        'developer_payload': purchase['developerPayload'] ?? '',
      },
    );
    final data = response.data;
    if (response.status < 200 || response.status >= 300 || data is! Map || data['ok'] != true) {
      throw Exception(data is Map ? (data['error'] ?? 'تأیید خرید بازار انجام نشد.').toString() : 'پاسخ سرور خرید معتبر نیست.');
    }

    var consumed = true;
    if (data['consume_required'] == true) {
      try {
        await BazaarBillingService.consume(token);
      } catch (_) {
        consumed = false;
      }
    }
    final addedCoins = (data['coins_added'] as num?)?.toInt() ?? 0;
    final addedDiamonds = (data['diamonds_added'] as num?)?.toInt() ?? 0;
    final currentCoins = (data['coins'] as num?)?.toInt() ?? 0;
    final currentDiamonds = (data['diamonds'] as num?)?.toInt() ?? 0;
    message(
      (addedCoins > 0 ? ' $addedCoins سکه' : '') +
      (addedDiamonds > 0 ? ' $addedDiamonds الماس' : '') +
      ' به حساب بازی اضافه شد. موجودی: $currentCoins سکه و $currentDiamonds الماس.' +
      (consumed ? '' : ' تکمیل خرید در بازار در تلاش بعدی انجام می‌شود.'),
    );
  }

  Future<void> submitBaladi() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (client.auth.currentSession == null || user == null) throw Exception('برای ثبت سفارش وارد حساب کاربری شو.');
    if (name.text.trim().length < 2 || phone.text.trim().length < 8) throw Exception('نام و شماره تماس را کامل وارد کن.');
    if (user.email == null || user.email!.isEmpty) throw Exception('ایمیل حساب کاربری در دسترس نیست.');
    final diamond = productType == 'diamonds';
    final body = <String,dynamic>{
      'full_name':name.text.trim(),'email':user.email,'phone':phone.text.trim(),
      'product_type':productType,'coins':diamond ? 0 : selected,'diamonds':diamond ? 10 : 0,
      'transaction_reference':transactionRef.text.trim(),'description':'','payment_method':paymentMethod,
    };
    if (paymentMethod == 'card_transfer') {
      if (receipt == null) throw Exception('فایل رسید را انتخاب کن.');
      final fileBytes = await bytes(receipt!);
      body['receipt_mime'] = mime(receipt!);
      body['receipt_base64'] = base64Encode(fileBytes);
    }
    final response = await client.functions.invoke('baladi-coin-order', headers: const {'Origin':'https://alishams.ir'}, body:body);
    final data = response.data;
    if (response.status < 200 || response.status >= 300 || data is! Map || data['ok'] != true) {
      throw Exception(data is Map ? (data['error'] ?? 'ثبت سفارش انجام نشد.').toString() : 'پاسخ سرویس معتبر نیست.');
    }
    if (paymentMethod == 'zibal') {
      await openZibal('baladi_coin_order', data['id'].toString());
      message('درخواست ثبت شد. وضعیت پرداخت از حساب کاربری قابل پیگیری است.');
    } else {
      message('درخواست ثبت شد. کد پیگیری: ' + (data['request_code'] ?? '').toString() + '، مبلغ: ' + money(data['amount_toman'] ?? amount) + '.');
      setState(() => receipt = null);
    }
  }

  String? codmBazaarProductId() {
    const ids = <int, String>{
      80: 'alishams_codm_cp_80',
      160: 'alishams_codm_cp_160',
      240: 'alishams_codm_cp_240',
      320: 'alishams_codm_cp_320',
      420: 'alishams_codm_cp_420',
      880: 'alishams_codm_cp_880',
      2400: 'alishams_codm_cp_2400',
      5000: 'alishams_codm_cp_5000',
      10800: 'alishams_codm_cp_10800',
    };
    return ids[selected];
  }

  Future<void> purchaseCodmWithBazaar() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    if (user == null || client.auth.currentSession == null) {
      throw Exception('برای خرید CP ابتدا وارد حساب کاربری شو.');
    }
    if (selected == null) throw Exception('ابتدا یک بسته CP انتخاب کن.');
    if ([name.text, phone.text, gameEmail.text, gameName.text, gameLevel.text, gamePassword.text]
        .any((v) => v.trim().isEmpty)) {
      throw Exception('اطلاعات ضروری اکانت کالاف را کامل کن.');
    }
    if (!credentialConsent || !confirmInfo) {
      throw Exception('تأیید دسترسی موقت و صحت اطلاعات الزامی است.');
    }
    if (twoFactor && !otpReady) {
      throw Exception('برای دریافت کد دومرحله‌ای باید در دسترس باشی.');
    }
    final productId = codmBazaarProductId();
    if (productId == null) throw Exception('شناسه بسته CP معتبر نیست.');

    await BazaarBillingService.connect();
    Map<String, String>? purchase;
    final previous = await BazaarBillingService.purchasedProducts();
    for (final item in previous) {
      if (item['productId'] == productId &&
          item['developerPayload'] == 'codm:' + user.id) {
        purchase = item;
        break;
      }
    }
    purchase ??= await BazaarBillingService.purchase(
      productId: productId,
      developerPayload: 'codm:' + user.id,
    );
    final token = purchase['purchaseToken'] ?? '';
    if (token.isEmpty) throw Exception('توکن خرید از بازار دریافت نشد.');

    final response = await client.functions.invoke(
      'mobile-codm-bazaar-purchase',
      headers: const {'Origin': 'https://alishams.ir'},
      body: {
        'product_id': productId,
        'purchase_token': token,
        'order_id': purchase['orderId'] ?? '',
        'developer_payload': purchase['developerPayload'] ?? '',
        'package_cp': selected,
        'full_name': name.text.trim(),
        'phone': phone.text.trim(),
        'game_account_email': gameEmail.text.trim(),
        'game_account_name': gameName.text.trim(),
        'game_account_level': gameLevel.text.trim(),
        'game_account_password': gamePassword.text,
        'player_uid': uid.text.trim(),
        'region': region,
        'two_factor_enabled': twoFactor,
        'customer_online_for_otp': otpReady,
        'account_access_consent': credentialConsent,
      },
    );
    final data = response.data;
    if (response.status < 200 || response.status >= 300 || data is! Map || data['ok'] != true) {
      throw Exception(data is Map
          ? (data['error'] ?? 'تأیید خرید بازار انجام نشد.').toString()
          : 'پاسخ سرور خرید بازار معتبر نیست.');
    }

    var consumed = true;
    try {
      await BazaarBillingService.consume(token);
    } catch (_) {
      consumed = false;
    }
    final order = data['order'];
    final orderId = order is Map ? (order['id'] ?? '').toString() : '';
    gamePassword.clear();
    message(
      'پرداخت بازار تأیید شد و سفارش ' +
      (orderId.isEmpty ? 'CP' : orderId.substring(0, orderId.length < 8 ? orderId.length : 8).toUpperCase()) +
      ' ثبت شد. شارژ CP پس از بررسی و انجام سفارش تکمیل می‌شود.' +
      (consumed ? '' : ' تکمیل خرید در بازار در تلاش بعدی انجام می‌شود.'),
    );
  }

  Future<void> submitCodm() async {
    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) throw Exception('برای ثبت سفارش وارد حساب کاربری شو.');
    if (selected == null) throw Exception('ابتدا یک بسته CP انتخاب کن.');
    if ([name.text,phone.text,gameEmail.text,gameName.text,gameLevel.text,gamePassword.text].any((v) => v.trim().isEmpty)) throw Exception('اطلاعات ضروری اکانت را کامل کن.');
    if (!credentialConsent || !confirmInfo) throw Exception('تأیید دسترسی موقت و صحت اطلاعات الزامی است.');
    if (twoFactor && !otpReady) throw Exception('برای دریافت کد دومرحله‌ای باید در دسترس باشی.');
    if (paymentMethod == 'card_transfer' && (receipt == null || paymentDate == null || paymentTime == null)) throw Exception('رسید، تاریخ و ساعت پرداخت را کامل کن.');
    final fields = <String,String>{
      'package_cp':selected.toString(),'full_name':name.text.trim(),'phone':phone.text.trim(),
      'game_account_email':gameEmail.text.trim(),'game_account_name':gameName.text.trim(),
      'game_account_level':gameLevel.text.trim(),'game_account_password':gamePassword.text,
      'player_uid':uid.text.trim(),'region':region,'two_factor_enabled':twoFactor.toString(),
      'customer_online_for_otp':otpReady.toString(),'account_access_consent':'true',
      'confirm_info':'true','payment_method':paymentMethod,
    };
    if (paymentMethod == 'card_transfer') {
      final dt = DateTime(paymentDate!.year,paymentDate!.month,paymentDate!.day,paymentTime!.hour,paymentTime!.minute);
      fields['payment_date'] = dt.toIso8601String() + '+03:30';
      fields['transaction_ref'] = transactionRef.text.trim();
    }
    final http = HttpClient();
    try {
      final boundary = 'Alishams' + DateTime.now().microsecondsSinceEpoch.toString();
      final req = await http.postUrl(Uri.parse('https://srfldjfrzmtnlabusssq.supabase.co/functions/v1/codm-cp-orders'));
      req.headers.set('apikey','sb_publishable_UW2Wzzp8Y-KKd82nZHQUKA_RGl876RB');
      req.headers.set(HttpHeaders.authorizationHeader,'Bearer ' + session.accessToken);
      req.headers.set('Origin','https://alishams.ir');
      req.headers.set('Content-Type','multipart/form-data; boundary=' + boundary);
      for (final e in fields.entries) {
        req.write('--' + boundary + '\r\nContent-Disposition: form-data; name="' + e.key + '"\r\n\r\n' + e.value + '\r\n');
      }
      if (paymentMethod == 'card_transfer' && receipt != null) {
        final fileBytes = await bytes(receipt!);
        req.write('--' + boundary + '\r\nContent-Disposition: form-data; name="receipt"; filename="' + receipt!.name.replaceAll('"','') + '"\r\nContent-Type: ' + mime(receipt!) + '\r\n\r\n');
        req.add(fileBytes);
        req.write('\r\n');
      }
      req.write('--' + boundary + '--\r\n');
      final res = await req.close();
      final raw = await res.transform(utf8.decoder).join();
      final data = jsonDecode(raw);
      if (res.statusCode < 200 || res.statusCode >= 300 || data is! Map || data['ok'] != true) {
        throw Exception(data is Map ? (data['error'] ?? 'ثبت سفارش انجام نشد.').toString() : 'پاسخ سرویس سفارش معتبر نیست.');
      }
      final order = data['order'];
      final id = order is Map ? (order['id'] ?? '').toString() : '';
      if (id.isEmpty) throw Exception('شناسه سفارش از سرور دریافت نشد.');
      gamePassword.clear();
      if (paymentMethod == 'zibal') {
        await openZibal('codm_cp_order',id);
        message('سفارش ثبت شد. نتیجه پرداخت پس از تأیید سرور مشخص می‌شود.');
      } else {
        message('سفارش ثبت شد. کد پیگیری: ' + id.substring(0,id.length < 8 ? id.length : 8).toUpperCase() + '، مبلغ: ' + money(order['total_price'] ?? amount) + '.');
        setState(() => receipt = null);
      }
    } finally { http.close(force: true); }
  }

  Future<bool> vpnDetected() async {
    try {
      final interfaces = await NetworkInterface.list(includeLoopback: false);
      final pattern = RegExp(r'(tun|tap|ppp|wg|ipsec|vpn|utun|tailscale|wireguard|zerotier)', caseSensitive: false);
      return interfaces.any((item) => pattern.hasMatch(item.name));
    } catch (_) {
      return false;
    }
  }

  Future<void> submit() async {
    if (busy) return;
    if (paymentMethod == 'zibal' && await vpnDetected()) {
      message('برای پرداخت آنلاین، فیلترشکن را خاموش کن و دوباره تلاش کن.', error: true);
      return;
    }
    setState(() {busy = true; notice = null;});
    try {
      if (codm) {\n        if (paymentMethod == 'cafebazaar') { await purchaseCodmWithBazaar(); }\n        else { await submitCodm(); }\n      }
      else {
        if (productType != 'diamonds' && selected == null) throw Exception('ابتدا یک بسته انتخاب کن.');
        if (paymentMethod == 'cafebazaar') {
          await purchaseBaladiWithBazaar();
        } else {
          await submitBaladi();
        }
      }
    } catch (e) { message(e.toString().replaceFirst('Exception: ',''),error:true); }
    finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Directionality(textDirection:TextDirection.rtl,child:Scaffold(
      backgroundColor:c.background,appBar:AppBar(title:Text(codm ? 'فروشگاه CP کالاف' : 'فروشگاه سکه و الماس')),
      body:SafeArea(child:ListView(padding:const EdgeInsets.all(18),children:[
        Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),border:Border.all(color:const Color(0xFFB8F36B).withValues(alpha:.25)),gradient:const LinearGradient(colors:[Color(0xFF263B2B),Color(0xFF172235)])),child:Row(children:[
          Icon8Glyph(name:codm ? 'crossed-swords':'coins',size:34,color:const Color(0xFFB8F36B),fallback:Icons.monetization_on_outlined),
          const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(codm ? 'فروشگاه CP کالاف دیوتی موبایل':'فروشگاه بازی بلدی؟',style:TextStyle(color:c.ink,fontWeight:FontWeight.w900,fontSize:16)),
            Text(codm ? 'بسته CP و اطلاعات بازیکن را ثبت کن.':'بسته سکه یا الماس موردنیازت را انتخاب کن.',style:TextStyle(color:c.muted,fontSize:11)),
          ]))
        ])),
        const SizedBox(height:20),
        Text('انتخاب بسته',style:TextStyle(color:c.ink,fontSize:15,fontWeight:FontWeight.w900)),
        const SizedBox(height:10),
        GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:2,childAspectRatio:1.6,crossAxisSpacing:10,mainAxisSpacing:10,children:(codm ? codmBase.keys.toList() : coinPacks.keys.toList()).map((n){
          final isSelected=selected==n && (codm || productType=='coins');
          final price=codm ? total(n) : coinPacks[n]!;
          return InkWell(onTap:()=>setState(() { selected=n; productType='coins'; notice=null; }),borderRadius:BorderRadius.circular(16),child:Container(padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:isSelected ? const Color(0xFFB8F36B).withValues(alpha:.12):c.surface,borderRadius:BorderRadius.circular(16),border:Border.all(color:isSelected ? const Color(0xFFB8F36B):c.line)),child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[
            Icon8Glyph(name:codm?'coins':'stack-of-coins',size:23,color:const Color(0xFFB8F36B),fallback:Icons.monetization_on_outlined),
            const SizedBox(height:7),Text((n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(_) =>'٬')) + (codm ? ' CP':' سکه'),style:TextStyle(color:c.ink,fontWeight:FontWeight.w900,fontSize:13)),
            Text(money(price),style:const TextStyle(color:Color(0xFFB8F36B),fontWeight:FontWeight.w800,fontSize:11))
          ])));
        }).toList()),
        if (!codm) ...[
          const SizedBox(height:10),
          ListTile(tileColor:c.surface,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(15),side:BorderSide(color:productType=='diamonds'?const Color(0xFFB8F36B):c.line)),leading:const Icon8Glyph(name:'diamond',size:26,color:Color(0xFFB8F36B),fallback:Icons.diamond),title:const Text('۱۰ الماس بازی'),trailing:Text(money(99000),style:const TextStyle(color:Color(0xFFB8F36B),fontWeight:FontWeight.w900)),onTap:()=>setState(() { productType='diamonds'; selected=10; notice=null; })),
        ],
        const SizedBox(height:22),
        Text('اطلاعات سفارش',style:TextStyle(color:c.ink,fontSize:15,fontWeight:FontWeight.w900)),
        const SizedBox(height:10),
        input('نام و نام خانوادگی',name,c),
        input('شماره تماس',phone,c,keyboard:TextInputType.phone),
        if (codm) ...[
          input('ایمیل اکانت کالاف',gameEmail,c,keyboard:TextInputType.emailAddress),
          input('نام داخل بازی',gameName,c),
          input('لول اکانت',gameLevel,c,keyboard:TextInputType.number),
          input('رمز اکانت بازی',gamePassword,c,obscure:true),
          input('UID بازیکن (اختیاری)',uid,c),
          DropdownButtonFormField<String>(value:region,decoration:decoration('منطقه یا سرور',c),dropdownColor:c.surface,items:const [DropdownMenuItem(value:'Global',child:Text('Global')),DropdownMenuItem(value:'Garena',child:Text('Garena')),DropdownMenuItem(value:'نامشخص',child:Text('مطمئن نیستم'))],onChanged:(v)=>setState(()=>region=v??'Global')),
          SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('احراز هویت دومرحله‌ای فعال است'),value:twoFactor,onChanged:(v)=>setState(() { twoFactor=v; otpReady=false; })),
          if(twoFactor) CheckboxListTile(contentPadding:EdgeInsets.zero,value:otpReady,onChanged:(v)=>setState(()=>otpReady=v??false),title:const Text('هنگام انجام سفارش برای دریافت کد در دسترس هستم.')),
          CheckboxListTile(contentPadding:EdgeInsets.zero,value:credentialConsent,onChanged:(v)=>setState(()=>credentialConsent=v??false),title:const Text('اجازه ورود موقت برای انجام سفارش را می‌دهم و پس از تکمیل، رمز را تغییر می‌دهم.')),
          CheckboxListTile(contentPadding:EdgeInsets.zero,value:confirmInfo,onChanged:(v)=>setState(()=>confirmInfo=v??false),title:const Text('صحت اطلاعات بازیکن و مبلغ سفارش را تأیید می‌کنم.')),
        ],
        const SizedBox(height:10),
        Text('روش پرداخت',style:TextStyle(color:c.ink,fontWeight:FontWeight.w900)),
        const SizedBox(height:8),
        methodTile(
          c,
          'cafebazaar',
          codm ? 'پرداخت سفارش CP با بازار' : 'پرداخت درون‌برنامه‌ای بازار',
          codm ? 'پرداخت مستقیم در بازار و ثبت خودکار سفارش' : 'پرداخت مستقیم و شارژ خودکار موجودی',
          Icons.storefront_outlined,
        ),
        const SizedBox(height:8),
        methodTile(c,'zibal','پرداخت آنلاین با زیبال','درگاه امن و ثبت خودکار نتیجه',Icons.lock_outline),
        const SizedBox(height:8),
        methodTile(c,'card_transfer','کارت‌به‌کارت و ارسال رسید','بارگذاری رسید و بررسی مدیریت',Icons.receipt_long_outlined),
        if(paymentMethod=='card_transfer') ...[
          const SizedBox(height:12),
          if(codm) ...[
            OutlinedButton(onPressed:()async{final d=await showDatePicker(context:context,firstDate:DateTime(2020),lastDate:DateTime.now().add(const Duration(days:1)),initialDate:paymentDate??DateTime.now());if(d!=null)setState(()=>paymentDate=d);},child:Text(paymentDate==null?'تاریخ پرداخت':paymentDate!.toIso8601String().substring(0,10))),
            OutlinedButton(onPressed:()async{final t=await showTimePicker(context:context,initialTime:paymentTime??TimeOfDay.now());if(t!=null)setState(()=>paymentTime=t);},child:Text(paymentTime==null?'ساعت پرداخت':paymentTime!.format(context))),
          ],
          input('شماره پیگیری تراکنش',transactionRef,c),
          OutlinedButton.icon(onPressed:busy?null:()async{final f=await pickReceipt();if(f!=null)setState(()=>receipt=f);},icon:const Icon(Icons.attach_file),label:Text(receipt==null?'انتخاب فایل رسید':receipt!.name)),
        ],
        const SizedBox(height:14),
        Container(padding:const EdgeInsets.all(15),decoration:BoxDecoration(color:c.surface,borderRadius:BorderRadius.circular(15),border:Border.all(color:c.line)),child:Row(children:[
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('مبلغ قابل پرداخت',style:TextStyle(color:c.muted,fontSize:11)),Text(selected==null && productType!='diamonds'?'بسته‌ای انتخاب نشده':money(amount),style:const TextStyle(color:Color(0xFFB8F36B),fontSize:17,fontWeight:FontWeight.w900))])),
          const Icon8Glyph(name:'online-payment-',size:28,color:Color(0xFFB8F36B),fallback:Icons.payment)
        ])),
        if(notice!=null) Padding(padding:const EdgeInsets.only(top:12),child:Text(notice!,style:TextStyle(color:noticeError?c.danger:c.success,fontSize:11,height:1.7))),
        const SizedBox(height:14),
        FilledButton.icon(onPressed:busy?null:submit,icon:busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.lock_outline),label:Text(busy?'در حال ثبت سفارش…':paymentMethod=='cafebazaar'?'پرداخت با بازار':paymentMethod=='zibal'?'ثبت سفارش و پرداخت امن':'ثبت سفارش و ارسال رسید'),style:FilledButton.styleFrom(minimumSize:const Size.fromHeight(52),backgroundColor:const Color(0xFFB8F36B),foregroundColor:const Color(0xFF10170A))),
        const SizedBox(height:12),
        Text('قیمت نهایی و وضعیت پرداخت در سمت سرور اعتبارسنجی می‌شود.',textAlign:TextAlign.center,style:TextStyle(color:c.muted,fontSize:10)),
      ]))
    ));
  }

  Widget input(String label,TextEditingController controller,AppColors c,{TextInputType keyboard=TextInputType.text,bool obscure=false})=>Padding(padding:const EdgeInsets.only(bottom:10),child:TextField(controller:controller,keyboardType:keyboard,obscureText:obscure,style:TextStyle(color:c.ink,fontSize:13),decoration:decoration(label,c)));
  InputDecoration decoration(String label,AppColors c)=>InputDecoration(labelText:label,labelStyle:TextStyle(color:c.muted,fontSize:12),filled:true,fillColor:c.surface,border:OutlineInputBorder(borderRadius:BorderRadius.circular(13)),enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(13),borderSide:BorderSide(color:c.line)),focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(13),borderSide:const BorderSide(color:Color(0xFFB8F36B))));
  Widget methodTile(AppColors c,String value,String title,String subtitle,IconData icon){final active=paymentMethod==value;return ListTile(tileColor:active?const Color(0xFFB8F36B).withValues(alpha:.10):c.surface,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14),side:BorderSide(color:active?const Color(0xFFB8F36B):c.line)),leading:Icon(icon,color:active?const Color(0xFFB8F36B):c.muted),title:Text(title,style:const TextStyle(fontWeight:FontWeight.w800,fontSize:12)),subtitle:Text(subtitle,style:TextStyle(color:c.muted,fontSize:10)),trailing:Icon(active?Icons.radio_button_checked:Icons.radio_button_off),onTap:()=>setState(()=>paymentMethod=value));}
}
