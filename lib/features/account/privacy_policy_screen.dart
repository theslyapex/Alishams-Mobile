import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../widgets/icon8_glyph.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: c.background,
        appBar: AppBar(title: const Text('حریم خصوصی')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 32),
          children: [
            _intro(c),
            const SizedBox(height: 16),
            _section(c, '۱. اطلاعاتی که دریافت می‌شود', [
              'اطلاعات حساب مانند نام، ایمیل، شناسه کاربری و اطلاعاتی که در پروفایل ثبت می‌کنید.',
              'اطلاعات سفارش‌ها، پروژه‌ها، درخواست‌های خدمات، پرداخت‌ها، فاکتورها، رسیدها و مکاتبات پشتیبانی.',
              'پیام‌ها و پاسخ‌های ثبت‌شده در مکالمات Alishams AI، عنوان و زمان مکالمه و شناسه‌های مرتبط با آن.',
              'اطلاعات فنی ضروری برای امنیت و عملکرد برنامه، مانند نسخه برنامه، گزارش خطا و توکن اعلان در صورت فعال بودن اعلان‌ها.',
              'فایل‌ها یا تصاویری که آگاهانه برای پروفایل، پروژه یا درخواست پشتیبانی بارگذاری می‌کنید.'
            ]),
            _section(c, '۲. هدف از استفاده از اطلاعات', [
              'ایجاد حساب، احراز هویت و مدیریت تنظیمات امنیتی.',
              'ثبت، ارائه و پیگیری سفارش‌ها، پروژه‌ها، خدمات، پرداخت‌ها و درخواست‌های پشتیبانی.',
              'ارائه پاسخ از طریق دستیار هوشمند Alishams AI و بازیابی تاریخچه مکالمات حساب.',
              'مدیریت عضویت Plus+، باشگاه مشتریان، پاداش‌ها، تخفیف‌ها و قابلیت‌های وابسته به حساب.',
              'ارسال اعلان‌های ضروری، جلوگیری از سوءاستفاده و رفع اشکالات فنی.'
            ]),
            _section(c, '۳. ذخیره‌سازی و سرویس‌های زیرساختی', [
              'برای احراز هویت، پایگاه داده و ذخیره‌سازی بخشی از اطلاعات از زیرساخت Supabase استفاده می‌شود.',
              'برای ارسال اعلان‌های پوش از Firebase Cloud Messaging استفاده می‌شود.',
              'درخواست‌های مکالمه هوش مصنوعی برای پردازش به سرویس Alishams AI ارسال می‌شوند. متن مکالمات حساب واردشده در پایگاه داده ذخیره می‌شود تا تاریخچه قابل بازیابی باشد.',
              'برخی ابزارها و صفحات تعاملی وب‌سایت درون اپلیکیشن نمایش داده می‌شوند و ممکن است از کوکی‌ها یا فضای ذخیره‌سازی همان وب‌سایت استفاده کنند.'
            ]),
            _section(c, '۴. مکالمات Alishams AI', [
              'در صورت ورود به حساب، پیام‌های کاربر و پاسخ‌های دستیار به شناسه همان حساب و مکالمه متصل و ذخیره می‌شوند.',
              'تاریخچه برای بازیابی مکالمه در دستگاه‌ها و نشست‌های بعدی استفاده می‌شود.',
              'در حال حاضر کاربر امکان حذف مکالمه از داخل اپلیکیشن را ندارد.',
              'مکالمات ممکن است توسط مدیران مجاز استودیو برای پشتیبانی، بررسی گزارش‌ها و مدیریت سرویس مشاهده شوند.',
              'از ارسال رمز عبور، اطلاعات بانکی محرمانه، کدهای یک‌بارمصرف یا اطلاعات حساس غیرضروری در چت خودداری کنید.'
            ]),
            _section(c, '۵. پرداخت‌ها و سرویس‌های بیرونی', [
              'پرداخت آنلاین ممکن است از طریق درگاه پرداخت و ارائه‌دهندگان مالی طرف قرارداد انجام شود.',
              'وضعیت تراکنش، مبلغ، شناسه پیگیری و اطلاعات لازم برای تطبیق پرداخت ممکن است در سوابق حساب ثبت شود.',
              'اطلاعاتی که مستقیماً در صفحه درگاه پرداخت وارد می‌کنید تابع سیاست‌ها و ضوابط همان ارائه‌دهنده نیز هست.',
              'پیوندها و صفحات بیرونی ممکن است تحت سیاست حریم خصوصی مستقل خودشان باشند.'
            ]),
            _section(c, '۶. دسترسی و اشتراک‌گذاری', [
              'دسترسی به اطلاعات در محدوده نیاز عملیاتی، پشتیبانی، امنیت و اجرای سفارش‌ها انجام می‌شود.',
              'اطلاعات مرتبط با یک پروژه یا سفارش ممکن است در اختیار افراد مجاز مسئول همان کار قرار گیرد.',
              'اطلاعات ممکن است در موارد الزام قانونی یا رسیدگی به رخداد امنیتی، در حدود مقررات قابل اعمال ارائه شود.',
              'اطلاعات حساب برای فروش به اشخاص ثالث در نظر گرفته نشده است.'
            ]),
            _section(c, '۷. امنیت و کنترل حساب', [
              'از رمز عبور قوی و منحصربه‌فرد استفاده کنید و آن را در اختیار دیگران قرار ندهید.',
              'در بخش حریم خصوصی و امنیت می‌توانید امکاناتی مانند تغییر رمز، تأیید دومرحله‌ای و مدیریت نشست‌ها را بررسی کنید؛ قابلیت‌های قابل استفاده به وضعیت حساب وابسته‌اند.',
              'اطلاعات ورود یا کدهای تأیید را برای پشتیبانی یا اشخاص دیگر ارسال نکنید.'
            ]),
            _section(c, '۸. اصلاح اطلاعات و درخواست پشتیبانی', [
              'اطلاعات پروفایل را از بخش حساب کاربری به‌روزرسانی کنید.',
              'برای بررسی یا اصلاح اطلاعات، از مرکز پشتیبانی درخواست ثبت کنید.',
              'رسیدگی به درخواست‌های مرتبط با سوابق مالی، سفارش‌ها و مکاتبات ممکن است تابع الزامات قانونی، امنیتی و ضرورت نگهداری مستندات باشد.'
            ]),
            _section(c, '۹. به‌روزرسانی سیاست', [
              'با اضافه شدن قابلیت‌ها یا تغییر شیوه پردازش اطلاعات، این متن ممکن است اصلاح شود.',
              'نسخه جاری از همین صفحه در اپلیکیشن قابل مشاهده است. ادامه استفاده از خدمات پس از انتشار نسخه جدید تابع مقررات قابل اعمال خواهد بود.'
            ]),
            const SizedBox(height: 8),
            Text(
              'برای پرسش یا درخواست درباره حریم خصوصی، از مسیر حساب من ← ارتباط با پشتیبانی پیام ارسال کن.',
              style: TextStyle(color: c.muted, fontSize: 12, height: 1.9),
            ),
            const SizedBox(height: 10),
            Text(
              'این متن توضیح عمومی درباره عملکرد اپلیکیشن است و جایگزین توافق‌ها یا الزامات قانونی اختصاصی هر خدمت نیست.',
              style: TextStyle(color: c.muted, fontSize: 10, height: 1.8),
            ),
            const SizedBox(height: 8),
            Text(
              'آخرین بازنگری: ۱۳ آذر ۱۴۰۵',
              style: TextStyle(color: c.muted, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  Widget _intro(AppColors c) => Container(
        padding: const EdgeInsets.all(19),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF243C70), Color(0xFF14283A), Color(0xFF102C32)],
          ),
          border: Border.all(color: const Color(0xFFB8F36B).withValues(alpha: .24)),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon8Glyph(name: 'privacy', size: 31, color: Color(0xFFB8F36B), fallback: Icons.shield_moon_outlined),
            SizedBox(height: 10),
            Text('حریم خصوصی و شفافیت اطلاعات', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
            SizedBox(height: 7),
            Text(
              'این سیاست توضیح می‌دهد اطلاعات حساب، سفارش‌ها و مکالمات هوش مصنوعی چگونه برای ارائه خدمات استودیو دیجیتال علی‌شمس استفاده و نگهداری می‌شوند.',
              style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.9),
            ),
          ],
        ),
      );

  Widget _section(AppColors c, String title, List<String> points) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
            const SizedBox(height: 11),
            ...points.map((point) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Container(width: 5, height: 5, decoration: BoxDecoration(color: c.secondary, shape: BoxShape.circle)),
                      ),
                      const SizedBox(width: 9),
                      Expanded(child: Text(point, style: TextStyle(color: c.muted, fontSize: 11.5, height: 1.85))),
                    ],
                  ),
                )),
          ],
        ),
      );
}
