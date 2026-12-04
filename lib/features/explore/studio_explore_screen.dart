import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../widgets/icon8_glyph.dart';
import '../ai/alishams_ai_screen.dart';
import '../web/in_app_web_screen.dart';
import '../store/game_store_screen.dart';

class StudioExploreScreen extends StatefulWidget {
  const StudioExploreScreen({super.key});

  @override
  State<StudioExploreScreen> createState() => _StudioExploreScreenState();
}

class _StudioExploreScreenState extends State<StudioExploreScreen> {
  final _search = TextEditingController();
  String _query = '';

  static const _designTools = <_StudioLink>[
    _StudioLink('فونت‌های فارسی', 'جست‌وجو و بررسی مجموعه فونت‌های فارسی', 'persian-fonts.html', 'font', Icons.text_fields_rounded, Color(0xFFB8F36B), 'منابع طراحی'),
    _StudioLink('دموهای وب‌سایت', '۲۵ نمونه و پیش‌نمایش طراحی وب‌سایت', 'website-demos.html', 'web', Icons.web_rounded, Color(0xFF66D9F2), 'نمونه‌کار'),
    _StudioLink('استودیو رنگ', 'ساخت پالت رنگ و دریافت کدهای رنگی', 'color-studio.html', 'color-palette', Icons.palette_outlined, Color(0xFFB79AFF), 'ابزار طراحی'),
    _StudioLink('ابزارهای آنلاین', 'مجموعه ابزارهای کاربردی و تخصصی', 'tools.html', 'toolbox', Icons.build_circle_outlined, Color(0xFFFFC078), '۴۳ ابزار'),
  ];

  static const _games = <_StudioLink>[
    _StudioLink('بازی بلدی؟', 'معرفی بازی واژه‌سازی فارسی', 'case-studies/baladi.html', 'game-controller', Icons.sports_esports_rounded, Color(0xFFB8F36B), 'بازی اندرویدی'),
    _StudioLink('سکه و الماس بلدی؟', 'بسته‌های شارژ و خرید اعتبار بازی', 'game-coins.html', 'coins', Icons.monetization_on_outlined, Color(0xFFFFC65C), 'فروشگاه بازی'),
    _StudioLink('CP کالاف دیوتی', 'بسته‌های CP و ثبت سفارش', 'codm-cp.html', 'crossed-swords', Icons.sports_esports_outlined, Color(0xFFFF8F9B), 'فروشگاه بازی'),
  ];

  static const _studio = <_StudioLink>[
    _StudioLink('حمایت مالی', 'حمایت از توسعه و فعالیت‌های استودیو', 'support.html', 'donate-heart', Icons.volunteer_activism_outlined, Color(0xFF7ED9C0), 'همراه استودیو'),
    _StudioLink('سؤالات متداول', 'پاسخ پرسش‌های پرتکرار کاربران', 'index.html#faq', 'faq', Icons.quiz_outlined, Color(0xFF8DBBFF), 'راهنمای کاربران'),
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(_StudioLink item) {
    if (item.path == 'game-coins.html' || item.path == 'codm-cp.html') {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => GameStoreScreen(
            kind: item.path == 'codm-cp.html'
                ? GameStoreKind.codm
                : GameStoreKind.baladi,
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => InAppWebScreen(
          title: item.title,
          url: 'https://alishams.ir/' + item.path,
        ),
      ),
    );
  }

  bool _matches(_StudioLink item) {
    if (_query.trim().isEmpty) return true;
    final q = _query.trim().toLowerCase();
    return item.title.toLowerCase().contains(q) ||
        item.description.toLowerCase().contains(q) ||
        item.tag.toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final design = _designTools.where(_matches).toList();
    final games = _games.where(_matches).toList();
    final studio = _studio.where(_matches).toList();
    final hasResults = design.isNotEmpty || games.isNotEmpty || studio.isNotEmpty;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: c.background,
        body: SafeArea(
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('مرکز امکانات', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                              const SizedBox(height: 5),
                              Text('ابزارها، منابع و تجربه‌های دیجیتال علی‌شمس', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted)),
                            ],
                          ),
                        ),
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(15),
                            border: Border.all(color: c.line),
                          ),
                          child: const Center(child: Icon8Glyph(name: 'sparkles', size: 25, fallback: Icons.auto_awesome_rounded)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _hero(c),
                    const SizedBox(height: 13),
                    _aiEntry(context, c),
                    const SizedBox(height: 18),
                    TextField(
                      controller: _search,
                      onChanged: (value) => setState(() => _query = value),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'جست‌وجو در امکانات...',
                        prefixIcon: Icon(Icons.search_rounded, color: c.muted),
                        suffixIcon: _query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'پاک کردن جست‌وجو',
                                onPressed: () {
                                  _search.clear();
                                  setState(() => _query = '');
                                },
                                icon: Icon(Icons.close_rounded, color: c.muted),
                              ),
                      ),
                    ),
                    const SizedBox(height: 25),
                    if (design.isNotEmpty) ...[
                      _sectionTitle(context, 'ابزارها و منابع طراحی', 'DESIGN RESOURCES', c),
                      const SizedBox(height: 12),
                      _grid(design, c),
                      const SizedBox(height: 26),
                    ],
                    if (games.isNotEmpty) ...[
                      _sectionTitle(context, 'بازی و سرگرمی', 'GAMES & STORE', c),
                      const SizedBox(height: 12),
                      _grid(games, c),
                      const SizedBox(height: 26),
                    ],
                    if (studio.isNotEmpty) ...[
                      _sectionTitle(context, 'ارتباط با استودیو', 'STUDIO', c),
                      const SizedBox(height: 12),
                      _grid(studio, c),
                    ],
                    if (!hasResults)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 44),
                        child: Center(
                          child: Column(
                            children: [
                              Icon(Icons.search_off_rounded, size: 42, color: c.muted),
                              const SizedBox(height: 12),
                              Text('موردی پیدا نشد', style: Theme.of(context).textTheme.titleMedium),
                              const SizedBox(height: 5),
                              Text('عبارت دیگری را جست‌وجو کن.', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted)),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Center(
                      child: Text(
                        'ALISHAMS  •  DIGITAL STUDIO',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c.muted, letterSpacing: 1.1),
                      ),
                    ),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _aiEntry(BuildContext context, AppColors c) => Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AlishamsAiScreen())),
          borderRadius: BorderRadius.circular(20),
          child: Ink(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFB8F36B).withValues(alpha: .28)),
              gradient: LinearGradient(
                begin: Alignment.centerRight,
                end: Alignment.centerLeft,
                colors: [const Color(0xFFB8F36B).withValues(alpha: .10), c.surface, c.surface],
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFFB8F36B).withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Center(child: Icon8Glyph(name: 'bot', size: 29, color: Color(0xFFB8F36B), fallback: Icons.smart_toy_rounded)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('گفت‌وگو با Alishams AI', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900)),
                      const SizedBox(height: 3),
                      Text('دستیار هوشمند استودیو، با تاریخچه ذخیره‌شده حساب', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: c.muted, fontSize: 10)),
                    ],
                  ),
                ),
                Icon(Icons.arrow_back_ios_new_rounded, size: 15, color: c.secondary),
              ],
            ),
          ),
        ),
      );

  Widget _hero(AppColors c) => Container(
        padding: const EdgeInsets.all(19),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF34235F), Color(0xFF172A42), Color(0xFF102C32)],
          ),
          border: Border.all(color: const Color(0xFFB8F36B).withValues(alpha: .24)),
          boxShadow: [BoxShadow(color: const Color(0xFF7254C9).withValues(alpha: .16), blurRadius: 28, offset: const Offset(0, 12))],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('EXPLORE ALISHAMS', style: TextStyle(color: Color(0xFFB8F36B), fontSize: 9, fontWeight: FontWeight.w900, letterSpacing: 1.3)),
                  const SizedBox(height: 8),
                  const Text('دنیای ابزارها و ایده‌ها', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
                  const SizedBox(height: 6),
                  Text('امکانات استودیو را یک‌جا کشف کن و بدون خروج از اپلیکیشن از آن‌ها استفاده کن.', style: TextStyle(color: Colors.white.withValues(alpha: .78), fontSize: 11, height: 1.8)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            const Icon8Glyph(name: 'innovation', size: 58, color: Color(0xFFB8F36B), fallback: Icons.auto_awesome_rounded),
          ],
        ),
      );

  Widget _sectionTitle(BuildContext context, String title, String eyebrow, AppColors c) => Row(
        children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900))),
          Text(eyebrow, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c.muted, fontSize: 8, letterSpacing: .7)),
        ],
      );

  Widget _grid(List<_StudioLink> items, AppColors c) => LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth > 520 ? 3 : 2;
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 11,
              mainAxisSpacing: 11,
              mainAxisExtent: 158,
            ),
            itemBuilder: (context, index) {
              final item = items[index];
              return _ExploreCard(item: item, colors: c, onTap: () => _open(item));
            },
          );
        },
      );
}

class _StudioLink {
  const _StudioLink(this.title, this.description, this.path, this.icon8, this.fallback, this.accent, this.tag);
  final String title;
  final String description;
  final String path;
  final String icon8;
  final IconData fallback;
  final Color accent;
  final String tag;
}

class _ExploreCard extends StatelessWidget {
  const _ExploreCard({required this.item, required this.colors, required this.onTap});
  final _StudioLink item;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.line),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 45,
                      height: 45,
                      decoration: BoxDecoration(
                        color: item.accent.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: item.accent.withValues(alpha: .23)),
                      ),
                      child: Center(child: Icon8Glyph(name: item.icon8, size: 25, color: item.accent, fallback: item.fallback)),
                    ),
                    const Spacer(),
                    Icon(Icons.arrow_outward_rounded, size: 16, color: colors.muted),
                  ],
                ),
                const Spacer(),
                Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.muted, fontSize: 10, height: 1.55)),
                const SizedBox(height: 6),
                Text(item.tag, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: item.accent, fontSize: 9, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
