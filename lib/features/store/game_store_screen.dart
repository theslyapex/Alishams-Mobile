import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../theme/app_colors.dart';
import '../../services/bazaar_billing_service.dart';
import '../../widgets/icon8_glyph.dart';
import '../web/in_app_web_screen.dart';

// Build verification after removing CODM CP from the app.
class GameStoreScreen extends StatefulWidget {
  const GameStoreScreen({super.key});
  @override
  State<GameStoreScreen> createState() => _GameStoreScreenState();
}

class _GameStoreScreenState extends State<GameStoreScreen> {
  static const coinPacks = <int, int>{1000: 20000, 2500: 45000, 6000: 162000, 12000: 225000, 25000: 455000, 100000: 1500000};
  final name = TextEditingController();
  final phone = TextEditingController();
  final transactionRef = TextEditingController();
  int? selected;
  String productType = 'coins';
  String paymentMethod = 'zibal';
  bool busy = false;
  PlatformFile? receipt;
  String? notice;
  bool noticeError = false;

  int get amount {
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
  }
  @override
  void dispose() {
    name.dispose(); phone.dispose(); transactionRef.dispose();
    super.dispose();
  }

  Future<PlatformFile?> pickReceipt() async {
    final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['jpg','jpeg','png','webp','pdf']);
    if (file == null) return null;
    final fileSize = file.lengthSync() ?? await file.length() ?? 0;
    if (fileSize > 4 * 1024 * 1024) {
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
      if (productType != 'diamonds' && selected == null) {
        throw Exception('ابتدا یک بسته انتخاب کن.');
      }
      if (paymentMethod == 'cafebazaar') {
        await purchaseBaladiWithBazaar();
      } else {
        await submitBaladi();
      }
    } catch (e) {
      message(e.toString().replaceFirst('Exception: ',''),error:true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Directionality(textDirection:TextDirection.rtl,child:Scaffold(
      backgroundColor:c.background,appBar:AppBar(title:const Text('فروشگاه سکه و الماس')),
      body:SafeArea(child:ListView(padding:const EdgeInsets.all(18),children:[
        Container(padding:const EdgeInsets.all(18),decoration:BoxDecoration(borderRadius:BorderRadius.circular(20),border:Border.all(color:const Color(0xFFB8F36B).withValues(alpha:.25)),gradient:const LinearGradient(colors:[Color(0xFF263B2B),Color(0xFF172235)])),child:Row(children:[
          Icon8Glyph(name:'coins',size:34,color:const Color(0xFFB8F36B),fallback:Icons.monetization_on_outlined),
          const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text('فروشگاه بازی بلدی؟',style:TextStyle(color:c.ink,fontWeight:FontWeight.w900,fontSize:16)),
            Text('بسته سکه یا الماس موردنیازت را انتخاب کن.',style:TextStyle(color:c.muted,fontSize:11)),
          ]))
        ])),
        const SizedBox(height:20),
        Text('انتخاب بسته',style:TextStyle(color:c.ink,fontSize:15,fontWeight:FontWeight.w900)),
        const SizedBox(height:10),
        GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:2,childAspectRatio:1.6,crossAxisSpacing:10,mainAxisSpacing:10,children:coinPacks.keys.toList().map((n){
          final isSelected=selected==n && productType=='coins';
          final price=coinPacks[n]!;
          return InkWell(onTap:()=>setState(() { selected=n; productType='coins'; notice=null; }),borderRadius:BorderRadius.circular(16),child:Container(padding:const EdgeInsets.all(13),decoration:BoxDecoration(color:isSelected ? const Color(0xFFB8F36B).withValues(alpha:.12):c.surface,borderRadius:BorderRadius.circular(16),border:Border.all(color:isSelected ? const Color(0xFFB8F36B):c.line)),child:Column(mainAxisAlignment:MainAxisAlignment.center,crossAxisAlignment:CrossAxisAlignment.start,children:[
            Icon8Glyph(name:'stack-of-coins',size:23,color:const Color(0xFFB8F36B),fallback:Icons.monetization_on_outlined),
            const SizedBox(height:7),Text((n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'),(_) =>'٬')) + ' سکه',style:TextStyle(color:c.ink,fontWeight:FontWeight.w900,fontSize:13)),
            Text(money(price),style:const TextStyle(color:Color(0xFFB8F36B),fontWeight:FontWeight.w800,fontSize:11))
          ])));
        }).toList()),
          const SizedBox(height:10),
          ListTile(tileColor:c.surface,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(15),side:BorderSide(color:productType=='diamonds'?const Color(0xFFB8F36B):c.line)),leading:const Icon8Glyph(name:'diamond',size:26,color:Color(0xFFB8F36B),fallback:Icons.diamond),title:const Text('۱۰ الماس بازی'),trailing:Text(money(99000),style:const TextStyle(color:Color(0xFFB8F36B),fontWeight:FontWeight.w900)),onTap:()=>setState(() { productType='diamonds'; selected=10; notice=null; })),
        const SizedBox(height:22),
        Text('اطلاعات سفارش',style:TextStyle(color:c.ink,fontSize:15,fontWeight:FontWeight.w900)),
        const SizedBox(height:10),
        input('نام و نام خانوادگی',name,c),
        input('شماره تماس',phone,c,keyboard:TextInputType.phone),
        const SizedBox(height:10),
        Text('روش پرداخت',style:TextStyle(color:c.ink,fontWeight:FontWeight.w900)),
        const SizedBox(height:8),
        methodTile(
          c,
          'cafebazaar',
          'پرداخت درون‌برنامه‌ای بازار',
          'پرداخت مستقیم و شارژ خودکار موجودی',
          Icons.storefront_outlined,
        ),
        const SizedBox(height:8),
        methodTile(c,'zibal','پرداخت آنلاین با زیبال','درگاه امن و ثبت خودکار نتیجه',Icons.lock_outline),
        const SizedBox(height:8),
        methodTile(c,'card_transfer','کارت‌به‌کارت و ارسال رسید','بارگذاری رسید و بررسی مدیریت',Icons.receipt_long_outlined),
        if(paymentMethod=='card_transfer') ...[
          const SizedBox(height:12),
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
