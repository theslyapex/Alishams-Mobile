import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../providers/auth_provider.dart';
import '../../providers/account_overview_provider.dart';
import '../../assets/app_assets.dart';
import '../../theme/app_colors.dart';
import '../plus/plus_screen.dart';
import '../club/club_screen.dart';
import '../projects/projects_screen.dart';
import '../notifications/notifications_screen.dart';
import 'security_settings_screen.dart';
import 'account_modules_screen.dart';
import '../../widgets/icon8_glyph.dart';
import 'terms_conditions_screen.dart';
import '../support/support_center_screen.dart';
import '../orders/orders_screen.dart';

class AccountScreen extends ConsumerStatefulWidget {
  const AccountScreen({super.key});

  @override
  ConsumerState<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends ConsumerState<AccountScreen> {
  bool _uploadingAvatar = false;

  @override
  void initState() {
    super.initState();
    // Android may recreate the activity while the system photo picker is open.
    // Recover the selected file when the app process is restored.
    WidgetsBinding.instance.addPostFrameCallback((_) => _recoverLostAvatar());
  }

  Future<void> _recoverLostAvatar() async {
    try {
      final response = await ImagePicker().retrieveLostData();
      if (response.isEmpty || !mounted) return;
      final files = response.files;
      if (files != null && files.isNotEmpty) {
        await _processPickedAvatar(files.first);
      } else if (response.exception != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('بازیابی عکس انتخاب‌شده ممکن نشد. دوباره عکس را انتخاب کن.')),
        );
      }
    } catch (_) {
      // Recovery is best-effort; normal gallery selection remains available.
    }
  }

  Future<void> _changeAvatar() async {
    final user = ref.read(authProvider).user;
    if (user == null || _uploadingAvatar) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 92,
        maxWidth: 1800,
        maxHeight: 1800,
      );
      if (picked == null || !mounted) return;
      await _processPickedAvatar(picked);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('باز کردن یا انتخاب عکس انجام نشد: $error')),
        );
      }
    }
  }

  Future<void> _processPickedAvatar(XFile picked) async {
    if (!mounted || _uploadingAvatar) return;
    final user = ref.read(authProvider).user;
    if (user == null) return;
    setState(() => _uploadingAvatar = true);
    try {
      final cropped = await ImageCropper().cropImage(
        sourcePath: picked.path,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        compressFormat: ImageCompressFormat.jpg,
        compressQuality: 88,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'برش عکس پروفایل',
            toolbarColor: const Color(0xFF101827),
            activeControlsWidgetColor: const Color(0xFF22D3EE),
            lockAspectRatio: true,
          ),
          IOSUiSettings(title: 'برش عکس پروفایل', aspectRatioLockEnabled: true),
        ],
      );
      if (cropped == null || !mounted) return;
      final bytes = await File(cropped.path).readAsBytes();
      final path = '${user.id}/profile.jpg';
      final storage = Supabase.instance.client.storage.from('user-avatars');
      await storage.uploadBinary(
        path,
        bytes,
        fileOptions: const FileOptions(
          contentType: 'image/jpeg',
          cacheControl: '3600',
          upsert: true,
        ),
      );
      final url = '${storage.getPublicUrl(path)}?v=${DateTime.now().millisecondsSinceEpoch}';
      final saved = await ref.read(authProvider.notifier).updateProfileAvatar(url);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(saved ? 'عکس پروفایل با موفقیت تغییر کرد.' : (ref.read(authProvider).error ?? 'ذخیره عکس انجام نشد.'))),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تغییر عکس انجام نشد: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final auth = ref.watch(authProvider);
    final user = auth.user;
    final overview = user == null ? null : ref.watch(accountOverviewProvider(user.id));
    final name = user?.name ?? 'کاربر مهمان';
    final email = user?.email ?? 'برای مشاهده اطلاعات وارد حساب شوید';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: c.background,
        body: SafeArea(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Text('حساب کاربری', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text('مدیریت حساب و تنظیمات اپلیکیشن', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: c.muted)),
                    const SizedBox(height: 22),
                    _profileCard(context, c, name, email, user != null, avatarUrl: user?.avatarUrl, uploadingAvatar: _uploadingAvatar, onAvatarTap: user == null ? null : _changeAvatar, onEdit: user == null ? null : () => _editProfileName(context, ref, name)),
                    const SizedBox(height: 24),
                    _sectionTitle(context, 'باشگاه و عضویت'),
                    const SizedBox(height: 10),
                    _menuTile(context, c, Icons.workspace_premium_rounded, 'عضویت پلاس+', overview?.when(data: (v) => v.plusSummary, loading: () => 'در حال دریافت وضعیت عضویت…', error: (_, __) => 'دریافت وضعیت عضویت ممکن نشد') ?? 'برای مشاهده وضعیت عضویت وارد حساب شوید', onTap: () { if (user == null) { _message(context, 'ابتدا وارد حساب شوید.'); } else { Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlusScreen())); } }, accent: c.tertiary),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.emoji_events_rounded, 'باشگاه مشتریان', overview?.when(data: (v) => 'امتیاز ثبت‌شده: ${v.points}', loading: () => 'در حال دریافت امتیازها…', error: (_, __) => 'دریافت امتیازها ممکن نشد') ?? 'برای مشاهده امتیازها وارد حساب شوید', onTap: () { if (user == null) { _message(context, 'ابتدا وارد حساب شوید.'); } else { Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ClubScreen())); } }, accent: c.secondary),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.stairs_rounded, 'ارتقای سطح حساب', 'مشاهده سطح ۱، اتصال GitHub و درخواست بررسی سطح ۳', onTap: () { if (user == null) { _message(context, 'ابتدا وارد حساب شوید.'); } else { Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AccountLevelScreen())); } }, accent: c.secondary),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.receipt_long_rounded, 'سفارش‌های من', 'مشاهده وضعیت، پیشنهاد مالی و روند سفارش‌ها', onTap: () { if (user == null) { _message(context, 'ابتدا وارد حساب شوید.'); } else { Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrdersScreen())); } }),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.folder_copy_outlined, 'پروژه‌ها و پرداخت‌ها', 'پیگیری پروژه‌ها، مشاهده مانده و پرداخت آنلاین با زیبال', onTap: () { if (user == null) { _message(context, 'ابتدا وارد حساب شوید.'); } else { Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProjectsScreen())); } }, accent: c.tertiary),
                    const SizedBox(height: 24),
                    _sectionTitle(context, 'امکانات و سوابق حساب'),
                    const SizedBox(height: 10),
                    _menuTile(context, c, Icons.account_balance_wallet_outlined, 'امور مالی و تراکنش‌ها', 'پرداخت‌ها، فاکتورها و خریدهای دیجیتال', onTap: () => _openAccountModule(context, user, 'finance')),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.folder_open_outlined, 'اسناد و مدارک', 'فایل‌ها و رسیدهای مرتبط با پروژه‌ها', onTap: () => _openAccountModule(context, user, 'documents')),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.web_asset_outlined, 'قالب‌های وب‌سایت', 'پروژه‌های ذخیره‌شده در سایت‌ساز', onTap: () => _openAccountModule(context, user, 'siteBuilder')),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.key_outlined, 'کدها و کلیدهای پیگیری', 'کدهای اختصاصی سفارش‌ها و پروژه‌ها', onTap: () => _openAccountModule(context, user, 'credentials')),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.group_add_outlined, 'دعوت دوستان', 'کد دعوت، آمار دعوت‌ها و پاداش‌ها', onTap: () => _openAccountModule(context, user, 'referrals')),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.language_rounded, 'نگهداری وب‌سایت', 'وضعیت اشتراک و سوابق خدمات نگهداری', onTap: () => _openAccountModule(context, user, 'websiteCare')),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.local_activity_outlined, 'تخفیفات گردونه', 'کدهای جایزه و مهلت استفاده', onTap: () => _openAccountModule(context, user, 'wheel')),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.timeline_rounded, 'فعالیت حساب', 'رویدادهای سفارش‌ها، پروژه‌ها و پرداخت‌ها', onTap: () => _openAccountModule(context, user, 'activity')),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.sports_esports_outlined, 'آمار بازی بلدی؟', 'موجودی سکه، مرحله‌ها و نشست‌های بازی', onTap: () => _openAccountModule(context, user, 'baladi')),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.smart_toy_outlined, 'تاریخچه Alishams AI', 'مکالمات ذخیره‌شده و ادامه گفت‌وگو', onTap: () => _openAccountModule(context, user, 'aiHistory'), accent: c.secondary),
                    const SizedBox(height: 24),
                    _sectionTitle(context, 'تنظیمات و پشتیبانی'),
                    const SizedBox(height: 10),
                    _menuTile(context, c, Icons.notifications_none_rounded, 'اعلان‌ها', 'پیگیری پیام‌های سفارش، پروژه، پرداخت، پلاس و باشگاه', onTap: () { if (user == null) { _message(context, 'ابتدا وارد حساب شوید.'); } else { Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen())); } }),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.shield_outlined, 'حریم خصوصی و امنیت', 'مدیریت امنیت حساب و مطالعه سیاست حریم خصوصی', onTap: () { if (user == null) { _message(context, 'ابتدا وارد حساب شوید.'); } else { Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SecuritySettingsScreen())); } }),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.gavel_rounded, 'شرایط و قوانین', 'قوانین استفاده از اپلیکیشن و دریافت خدمات', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TermsConditionsScreen()))),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.support_agent_rounded, 'ارتباط با پشتیبانی', 'ثبت درخواست، مشاهده پاسخ‌ها و ارسال فایل', onTap: () { if (user == null) { _message(context, 'برای استفاده از پشتیبانی ابتدا وارد حساب شوید.'); } else { Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SupportCenterScreen())); } }),
                    const SizedBox(height: 9),
                    _menuTile(context, c, Icons.info_outline_rounded, 'درباره علی‌شمس', 'معرفی استودیو و اطلاعات اپلیکیشن', onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AboutAlishamsScreen()))),
                    const SizedBox(height: 22),
                    if (user != null)
                      OutlinedButton.icon(
                        onPressed: () => _confirmSignOut(context, ref),
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('خروج از حساب'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: c.danger,
                          side: BorderSide(color: c.danger.withValues(alpha: .45)),
                          minimumSize: const Size.fromHeight(52),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                      )
                    else
                      FilledButton(
                        onPressed: () => context.go('/sign-in'),
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), backgroundColor: c.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                        child: const Text('ورود به حساب کاربری'),
                      ),
                    const SizedBox(height: 24),
                    Center(child: Text('ALISHAMS  •  DIGITAL STUDIO', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c.muted, letterSpacing: 1.1))),
                    const SizedBox(height: 5),
                    Center(child: Text('اپلیکیشن اندروید علی‌شمس', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c.muted))),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _profileCard(BuildContext context, AppColors c, String name, String email, bool signedIn, {String? avatarUrl, bool uploadingAvatar = false, VoidCallback? onAvatarTap, VoidCallback? onEdit}) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [c.primary.withValues(alpha: .34), c.surface, c.surface]),
        border: Border.all(color: c.line),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: onAvatarTap,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 62, height: 62,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: c.primary.withValues(alpha: .24), border: Border.all(color: c.tertiary.withValues(alpha: .65), width: 1.5)),
                  child: ClipOval(
                    child: avatarUrl != null && avatarUrl.isNotEmpty
                        ? Image.network(avatarUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.person_rounded, color: c.tertiary, size: 32))
                        : Icon(Icons.person_rounded, color: c.tertiary, size: 32),
                  ),
                ),
                if (onAvatarTap != null)
                  Positioned(
                    bottom: -2, right: -2,
                    child: Container(
                      width: 23, height: 23,
                      decoration: BoxDecoration(color: c.secondary, shape: BoxShape.circle, border: Border.all(color: c.surface, width: 2)),
                      child: uploadingAvatar
                          ? const Padding(padding: EdgeInsets.all(5), child: CircularProgressIndicator(strokeWidth: 1.8, color: Colors.black))
                          : const Icon(Icons.camera_alt_rounded, size: 12, color: Colors.black),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 5),
              Text(email, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: (signedIn ? c.success : c.warning).withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
                child: Text(signedIn ? 'حساب فعال' : 'وضعیت مهمان', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: signedIn ? c.success : c.warning)),
              ),
            ]),
          ),
          if (onEdit != null) IconButton(onPressed: onEdit, tooltip: 'ویرایش نام', icon: Icon(Icons.edit_outlined, color: c.secondary)),
        ],
      ),
    );
  }

  Future<void> _editProfileName(BuildContext context, WidgetRef ref, String currentName) async {
    final controller = TextEditingController(text: currentName);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('ویرایش نام نمایشی'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 60,
          textDirection: TextDirection.rtl,
          decoration: const InputDecoration(labelText: 'نام و نام خانوادگی'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text), child: const Text('ذخیره')),
        ],
      ),
    );
    controller.dispose();
    if (name == null || !context.mounted) return;
    final ok = await ref.read(authProvider.notifier).updateProfileName(name);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? 'اطلاعات حساب به‌روزرسانی شد.' : (ref.read(authProvider).error ?? 'ذخیره تغییرات انجام نشد.'))),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) => Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800));

  String? _icons8Name(String title) {
    if (title.contains('پلاس')) return 'crown';
    if (title.contains('باشگاه')) return 'trophy';
    if (title.contains('سفارش')) return 'shopping-bag';
    if (title.contains('پروژه')) return 'folder';
    if (title.contains('امور مالی')) return 'wallet';
    if (title.contains('اسناد')) return 'documents';
    if (title.contains('قالب')) return 'web';
    if (title.contains('کدها')) return 'key';
    if (title.contains('دعوت')) return 'add-user';
    if (title.contains('نگهداری')) return 'maintenance';
    if (title.contains('تخفیف')) return 'prize';
    if (title.contains('فعالیت')) return 'activity';
    if (title.contains('بازی')) return 'joystick';
    if (title.contains('AI')) return 'artificial-intelligence';
    if (title.contains('اعلان')) return 'appointment-reminders';
    if (title.contains('حریم')) return 'privacy';
    if (title.contains('قوانین')) return 'law';
    if (title.contains('پشتیبانی')) return 'customer-support';
    if (title.contains('درباره')) return 'info';
    if (title.contains('ارتقای')) return 'levels';
    return null;
  }

  Widget _menuTile(BuildContext context, AppColors c, IconData icon, String title, String subtitle, {required VoidCallback onTap, Color? accent}) {
    final color = accent ?? c.secondary;
    final iconName = _icons8Name(title);
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(17), border: Border.all(color: c.line)),
          child: Row(children: [
            Container(width: 42, height: 42, decoration: BoxDecoration(color: color.withValues(alpha: .13), borderRadius: BorderRadius.circular(13)), child: iconName == null ? Icon(icon, color: color, size: 22) : Icon8Glyph(name: iconName, color: color, size: 24, fallback: icon)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted, height: 1.4)),
            ])),
            const SizedBox(width: 6),
            Icon(Icons.chevron_left_rounded, color: c.muted),
          ]),
        ),
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('خروج از حساب'),
        content: const Text('آیا می‌خواهید از حساب آزمایشی خارج شوید؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('خروج')),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      ref.read(authProvider.notifier).signOut();
      context.go('/sign-in');
    }
  }

  void _openAccountModule(BuildContext context, dynamic user, String section) {
    if (user == null) {
      _message(context, 'ابتدا وارد حساب شوید.');
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => AccountModulesScreen(section: section),
    ));
  }

  void _message(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}


class AboutAlishamsScreen extends StatelessWidget {
  const AboutAlishamsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(title: const Text('درباره علی‌شمس')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                gradient: LinearGradient(
                  begin: Alignment.topRight, end: Alignment.bottomLeft,
                  colors: [c.primary.withValues(alpha: .30), c.surface, c.surface],
                ),
                border: Border.all(color: c.line),
              ),
              child: Column(children: [
                Container(
                  width: 82, height: 82,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: c.background, borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: c.line),
                  ),
                  child: Image.asset(AppAssets.logo, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.auto_awesome, color: Colors.white)),
                ),
                const SizedBox(height: 17),
                const Text('علی‌شمس', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900)),
                const SizedBox(height: 5),
                Text('استودیو دیجیتال', style: TextStyle(color: c.secondary, fontWeight: FontWeight.w700)),
                const SizedBox(height: 13),
                Text(
                  'راهکارهای دیجیتال، طراحی وب‌سایت و تجربه‌های خلاقانه برای رشد کسب‌وکارها.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.muted, height: 1.9, fontSize: 12),
                ),
              ]),
            ),
            const SizedBox(height: 18),
            Text(
              'استودیو دیجیتال علی‌شمس',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 9),
            Text(
              'در استودیو دیجیتال علی‌شمس، ایده‌ها به تجربه‌ها و راهکارهای کاربردی دیجیتال تبدیل می‌شوند. تمرکز مجموعه بر طراحی و توسعه وب‌سایت، تولید محتوای بصری و تبلیغاتی، موشن‌گرافیک، ویدئو و ریلز، طراحی هویت بصری و ساخت ابزارها و محصولات دیجیتال است.',
              style: TextStyle(color: c.muted, fontSize: 13, height: 2),
            ),
            const SizedBox(height: 10),
            Text(
              'هر پروژه با شناخت نیاز، هدف و مخاطب آن آغاز می‌شود؛ سپس مسیر اجرا، جزئیات فنی و پیشنهاد متناسب با محدوده کار مشخص خواهد شد. هدف، ارائه خروجی حرفه‌ای، منسجم و متناسب با هویت هر برند است.',
              style: TextStyle(color: c.muted, fontSize: 13, height: 2),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => launchUrl(Uri.parse('https://alishams.ir/'), mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: const Text('مشاهده وب‌سایت alishams.ir'),
            ),
            const SizedBox(height: 18),
            _aboutInfo(c, Icons.apps_rounded, 'اپلیکیشن', 'ALISHAMS Android'),
            const SizedBox(height: 9),
            _aboutInfo(c, Icons.design_services_outlined, 'حوزه فعالیت', 'طراحی وب‌سایت و خدمات دیجیتال'),
            const SizedBox(height: 9),
            _aboutInfo(c, Icons.verified_user_outlined, 'حریم خصوصی', 'اطلاعات حساب و سفارش‌ها فقط از مسیرهای احراز هویت‌شده دریافت می‌شوند.'),
            const SizedBox(height: 24),
            Center(child: Text('ALISHAMS  •  DIGITAL STUDIO', style: TextStyle(color: c.muted, fontSize: 10, letterSpacing: 1.1))),
          ],
        ),
      ),
    );
  }

  Widget _aboutInfo(AppColors c, IconData icon, String title, String detail) =>
    Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.line)),
      child: Row(children: [
        Icon(icon, color: c.secondary, size: 22),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
          const SizedBox(height: 4),
          Text(detail, style: TextStyle(color: c.muted, fontSize: 11, height: 1.6)),
        ])),
      ]),
    );
}


class AccountLevelScreen extends StatelessWidget {
  const AccountLevelScreen({super.key});

  Future<void> _openWebsite() async {
    final uri = Uri.parse('https://alishams.ir/account.html');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(title: const Text('ارتقای سطح حساب')),
        body: FutureBuilder<dynamic>(
          future: Supabase.instance.client.rpc('get_my_account_level_status'),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.cloud_off_rounded, size: 42),
                  const SizedBox(height: 12),
                  const Text('دریافت وضعیت سطح حساب ممکن نشد.', textAlign: TextAlign.center),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(onPressed: () => _openWebsite(), icon: const Icon(Icons.open_in_new_rounded), label: const Text('مدیریت سطح در وب‌سایت')),
                ]),
              ));
            }
            final raw = snapshot.data;
            final data = raw is List && raw.isNotEmpty ? raw.first : raw;
            final d = data is Map ? data : <String, dynamic>{};
            final level = int.tryParse((d['level'] ?? 0).toString()) ?? 0;
            final emailVerified = d['email_verified'] == true;
            final githubVerified = d['github_verified'] == true;
            final status = (d['level3_status'] ?? 'not_submitted').toString();
            final level3Done = status == 'approved';
            return ListView(padding: const EdgeInsets.all(20), children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: LinearGradient(colors: [c.primary.withValues(alpha: .28), c.surface]),
                  border: Border.all(color: c.line),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('سطح فعلی حساب', style: TextStyle(color: c.muted, fontSize: 12)),
                  const SizedBox(height: 7),
                  Text(level == 3 ? 'سطح ۳ · ویژه' : level == 2 ? 'سطح ۲ · متصل' : level == 1 ? 'سطح ۱ · پایه' : 'تأیید ایمیل لازم است',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 8),
                  Text('وضعیت حساب از سرویس اصلی وب‌سایت خوانده می‌شود؛ تغییر سطح فقط پس از تکمیل مراحل و تأیید سرور انجام می‌شود.',
                    style: TextStyle(color: c.muted, fontSize: 12, height: 1.8)),
                ]),
              ),
              const SizedBox(height: 14),
              _levelStep(c, '۱', 'سطح پایه', 'تأیید ایمیل حساب کاربری', emailVerified, level >= 1),
              const SizedBox(height: 9),
              _levelStep(c, '۲', 'سطح متصل', 'اتصال و تأیید حساب GitHub', githubVerified, level >= 2),
              const SizedBox(height: 9),
              _levelStep(c, '۳', 'سطح ویژه', 'ثبت پذیرش شرایط، امضا و تأیید مدیریت', level3Done, level >= 3),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.line)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('مرحله بعدی', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 7),
                  Text(
                    !emailVerified ? 'ابتدا ایمیل حساب را تأیید کن.'
                    : !githubVerified ? 'برای رسیدن به سطح ۲، حساب GitHub را متصل و تأیید کن.'
                    : status == 'pending' ? 'درخواست سطح ۳ ثبت شده و باید منتظر بررسی مدیریت بمانی.'
                    : level3Done ? 'سطح ۳ حساب تأیید شده است.'
                    : 'برای سطح ۳، شرایط و قوانین را مطالعه کن و درخواست را همراه امضا برای بررسی مدیریت بفرست.',
                    style: TextStyle(color: c.muted, fontSize: 12, height: 1.8),
                  ),
                  if (status == 'rejected' && (d['level3_admin_note'] ?? '').toString().isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('توضیح مدیریت: ${d['level3_admin_note']}', style: TextStyle(color: c.warning, fontSize: 12)),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(width: double.infinity, child: FilledButton.icon(
                    onPressed: _openWebsite,
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: const Text('ادامه فرایند ارتقا در حساب وب‌سایت'),
                  )),
                ]),
              ),
              const SizedBox(height: 12),
              Text('برای امنیت حساب، اتصال GitHub و ثبت امضای پذیرش شرایط از مسیر رسمی حساب وب‌سایت انجام می‌شود. اگر به سن قانونی نرسیده‌ای، پیش از هرگونه پذیرش یا امضای شرایط با ولی یا سرپرست قانونی هماهنگ کن.',
                style: TextStyle(color: c.muted, fontSize: 11, height: 1.8)),
            ]);
          },
        ),
      ),
    );
  }

  Widget _levelStep(AppColors c, String number, String title, String description, bool done, bool active) {
    final color = done ? c.success : active ? c.secondary : c.muted;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: done ? c.success.withValues(alpha: .45) : c.line)),
      child: Row(children: [
        Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: color.withValues(alpha: .14), shape: BoxShape.circle),
          child: done ? Icon(Icons.check_rounded, color: color) : Text(number, style: TextStyle(color: color, fontWeight: FontWeight.w900))),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(description, style: TextStyle(color: c.muted, fontSize: 11, height: 1.6)),
        ])),
        Icon(done ? Icons.verified_rounded : Icons.radio_button_unchecked_rounded, color: color, size: 19),
      ]),
    );
  }
}
