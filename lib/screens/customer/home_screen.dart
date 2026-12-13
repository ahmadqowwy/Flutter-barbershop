import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gobarber_mobile/core/constants/app_colors.dart';
import 'package:gobarber_mobile/models/catalog_models.dart';
import 'package:gobarber_mobile/models/auth_models.dart';
import 'package:gobarber_mobile/screens/owner/owner_auth_screen.dart';
import 'package:gobarber_mobile/screens/customer/booking_history_screen.dart';
import 'package:gobarber_mobile/screens/customer/barbershop_detail_screen.dart';
import 'package:gobarber_mobile/services/auth_service.dart';
import 'package:gobarber_mobile/services/api_service.dart';
import 'package:gobarber_mobile/services/booking_history_store.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.apiService = const ApiService(),
    this.authService = const AuthService(),
    this.bookingHistoryStore = const SecureBookingHistoryStore(),
    this.onOwnerAuthenticated,
  });

  final ApiService apiService;
  final AuthService authService;
  final BookingHistoryStore bookingHistoryStore;
  final ValueChanged<OwnerSession>? onOwnerAuthenticated;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _heroImageUrl =
      'https://images.unsplash.com/photo-1503951914875-452162b0f3f1'
      '?auto=format&fit=crop&w=1000&q=85';

  static const _categories = [
    _ServiceCategory(
      name: 'Haircut',
      description: 'Potongan rambut sesuai gaya dan karakter kamu.',
      emoji: '✂️',
    ),
    _ServiceCategory(
      name: 'Shaving',
      description: 'Perawatan jenggot dan kumis agar lebih rapi.',
      emoji: '🪒',
    ),
    _ServiceCategory(
      name: 'Hair Styling',
      description: 'Tata rambut untuk penampilan yang lebih maksimal.',
      emoji: '💈',
    ),
    _ServiceCategory(
      name: 'Hair Treatment',
      description: 'Perawatan rambut agar tetap sehat dan terawat.',
      emoji: '🧴',
    ),
  ];

  late Future<List<Barbershop>> _barbershopsFuture;
  final _searchFocusNode = FocusNode();
  final _bookingSectionKey = GlobalKey();
  String _searchQuery = '';
  int _selectedCategory = 0;
  int _selectedNavigation = 0;

  @override
  void initState() {
    super.initState();
    _barbershopsFuture = widget.apiService.fetchBarbershops();
  }

  @override
  void dispose() {
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _focusSearch() {
    _searchFocusNode.requestFocus();
  }

  void _scrollToBooking() {
    final sectionContext = _bookingSectionKey.currentContext;
    if (sectionContext == null) return;

    Scrollable.ensureVisible(
      sectionContext,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeInOut,
    );
  }

  Widget _buildBarbershopsSection() {
    return FutureBuilder<List<Barbershop>>(
      future: _barbershopsFuture,
      builder: (context, snapshot) {
        final barbershops = snapshot.data ?? const <Barbershop>[];
        final filteredBarbershops = barbershops
            .where(
              (barbershop) =>
                  barbershop.name.toLowerCase().contains(
                    _searchQuery.toLowerCase(),
                  ) ||
                  barbershop.locationLabel.toLowerCase().contains(
                    _searchQuery.toLowerCase(),
                  ),
            )
            .toList();

        return _PopularShopsSection(
          barbershops: filteredBarbershops,
          isLoading: snapshot.connectionState == ConnectionState.waiting,
          errorMessage: snapshot.hasError ? snapshot.error.toString() : null,
          resolvePhotoUrl: widget.apiService.resolveImageUrl,
          onSeeAllTap: _focusSearch,
          onRetry: () {
            setState(() {
              _barbershopsFuture = widget.apiService.fetchBarbershops();
            });
          },
          onDetailsTap: (barbershop) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => BarbershopDetailScreen(
                  barbershop: barbershop,
                  apiService: widget.apiService,
                  bookingHistoryStore: widget.bookingHistoryStore,
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          child: Column(
            children: [
              _HomeHeader(
                onNotificationTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Belum ada notifikasi baru.')),
                  );
                },
              ),
              _HeroSection(
                imageUrl: _heroImageUrl,
                onBrowseTap: _focusSearch,
                onHowToTap: _scrollToBooking,
              ),
              Transform.translate(
                offset: const Offset(0, -26),
                child: _SearchPanel(
                  focusNode: _searchFocusNode,
                  onChanged: (value) {
                    setState(() => _searchQuery = value.trim());
                  },
                ),
              ),
              _CategorySection(
                categories: _categories,
                selectedIndex: _selectedCategory,
                onCategoryTap: (index) {
                  setState(() => _selectedCategory = index);
                },
                onSeeAllTap: _focusSearch,
              ),
              _buildBarbershopsSection(),
              _BookingStepsSection(key: _bookingSectionKey),
              _CallToAction(onTap: _focusSearch),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        height: 72,
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.greenTint,
        selectedIndex: _selectedNavigation,
        onDestinationSelected: (index) {
          if (index == 2) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => BookingHistoryScreen(
                  apiService: widget.apiService,
                  bookingHistoryStore: widget.bookingHistoryStore,
                ),
              ),
            );
            return;
          }

          if (index == 3) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => OwnerAuthScreen(
                  authService: widget.authService,
                  onAuthenticated: widget.onOwnerAuthenticated,
                  popOnAuthentication: true,
                ),
              ),
            );
            return;
          }

          if (index == 1) {
            _scrollToBooking();
          }
          setState(() => _selectedNavigation = index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: 'Booking',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.onNotificationTap});

  final VoidCallback onNotificationTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: Color(0xFFEEEEEA))),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1160),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(
              children: [
                const Text('💈', style: TextStyle(fontSize: 24)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(text: 'Go'),
                            TextSpan(
                              text: 'Barber.',
                              style: TextStyle(color: AppColors.accent),
                            ),
                          ],
                        ),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.2,
                          height: 1.15,
                        ),
                      ),
                      Text(
                        'Platform Booking Barbershop',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.mutedText,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: onNotificationTap,
                  tooltip: 'Notifikasi',
                  style: IconButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    backgroundColor: AppColors.lightBackground,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.notifications_none_rounded),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroSection extends StatelessWidget {
  const _HeroSection({
    required this.imageUrl,
    required this.onBrowseTap,
    required this.onHowToTap,
  });

  final String imageUrl;
  final VoidCallback onBrowseTap;
  final VoidCallback onHowToTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.lightBackground,
      padding: const EdgeInsets.fromLTRB(20, 42, 20, 58),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1160),
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 800) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 105,
                      child: _HeroCopy(
                        onBrowseTap: onBrowseTap,
                        onHowToTap: onHowToTap,
                      ),
                    ),
                    const SizedBox(width: 50),
                    Expanded(
                      flex: 95,
                      child: _HeroPhoto(imageUrl: imageUrl, height: 420),
                    ),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _HeroCopy(onBrowseTap: onBrowseTap, onHowToTap: onHowToTap),
                  const SizedBox(height: 30),
                  _HeroPhoto(
                    imageUrl: imageUrl,
                    height: constraints.maxWidth < 380 ? 270 : 330,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _HeroCopy extends StatelessWidget {
  const _HeroCopy({required this.onBrowseTap, required this.onHowToTap});

  final VoidCallback onBrowseTap;
  final VoidCallback onHowToTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fontSize = constraints.maxWidth < 380
            ? 32.0
            : constraints.maxWidth < 560
            ? 38.0
            : constraints.maxWidth < 800
            ? 48.0
            : 58.0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: const Color(0xFFE9F2E9),
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Text(
                '✦ PLATFORM BOOKING BARBERSHOP',
                style: TextStyle(
                  color: AppColors.accent,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            const SizedBox(height: 22),
            Text.rich(
              TextSpan(
                children: [
                  const TextSpan(text: 'Tampil Lebih\n'),
                  TextSpan(
                    text: 'Percaya Diri\n',
                    style: TextStyle(color: AppColors.accent),
                  ),
                  const TextSpan(text: 'Dimulai dari Sini.'),
                ],
              ),
              style: TextStyle(
                color: AppColors.primary,
                fontSize: fontSize,
                height: 1.13,
                letterSpacing: -1.8,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Temukan barbershop terbaik di sekitarmu, pilih layanan '
              'favorit, tentukan barber pilihan, dan booking jadwalmu '
              'dengan lebih mudah melalui GoBarber.',
              style: TextStyle(
                color: AppColors.mutedText,
                fontSize: constraints.maxWidth < 560 ? 13 : 15,
                height: 1.9,
              ),
            ),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                FilledButton(
                  onPressed: onBrowseTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.surface,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 15,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Jelajahi Barbershop →'),
                ),
                OutlinedButton(
                  onPressed: onHowToTap,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    backgroundColor: AppColors.surface,
                    side: const BorderSide(color: Color(0xFFDCE1DA)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 15,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('Cara Booking'),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _HeroPhoto extends StatelessWidget {
  const _HeroPhoto({required this.imageUrl, required this.height});

  final String imageUrl;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(25),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                color: AppColors.primary,
                alignment: Alignment.center,
                child: const Text('💈', style: TextStyle(fontSize: 72)),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 18,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Good Hair, Good Mood.',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Temukan pengalaman grooming terbaik bersama GoBarber.',
                      style: TextStyle(
                        color: AppColors.mutedText,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchPanel extends StatelessWidget {
  const _SearchPanel({required this.focusNode, required this.onChanged});

  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1160),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 620;
              final titleBlock = Row(
                children: [
                  Container(
                    width: 45,
                    height: 45,
                    decoration: BoxDecoration(
                      color: AppColors.greenTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.search_rounded,
                      color: AppColors.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sedang mencari barbershop?',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Temukan tempat potong rambut favoritmu.',
                          style: TextStyle(
                            color: AppColors.mutedText,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );

              final searchField = TextField(
                focusNode: focusNode,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Cari nama atau lokasi barbershop',
                  hintStyle: const TextStyle(
                    color: AppColors.mutedText,
                    fontSize: 12,
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 15,
                  ),
                  filled: true,
                  fillColor: AppColors.lightBackground,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                ),
              );

              final searchButton = FilledButton(
                onPressed: focusNode.requestFocus,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.surface,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 15,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: const Text('Cari Sekarang →'),
              );

              return Container(
                padding: const EdgeInsets.all(17),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1A16281D),
                      blurRadius: 40,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                child: compact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          titleBlock,
                          const SizedBox(height: 14),
                          searchField,
                          const SizedBox(height: 10),
                          searchButton,
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(child: titleBlock),
                          const SizedBox(width: 16),
                          Expanded(child: searchField),
                          const SizedBox(width: 12),
                          searchButton,
                        ],
                      ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CategorySection extends StatelessWidget {
  const _CategorySection({
    required this.categories,
    required this.selectedIndex,
    required this.onCategoryTap,
    required this.onSeeAllTap,
  });

  final List<_ServiceCategory> categories;
  final int selectedIndex;
  final ValueChanged<int> onCategoryTap;
  final VoidCallback onSeeAllTap;

  @override
  Widget build(BuildContext context) {
    return _SectionContainer(
      child: Column(
        children: [
          _SectionHeading(
            eyebrow: 'PILIH GAYA FAVORITMU',
            title: 'Layanan untuk Setiap Gaya',
            description: 'Rawat penampilanmu dengan layanan grooming pilihan.',
            actionLabel: 'Lihat Barbershop →',
            onActionTap: onSeeAllTap,
          ),
          const SizedBox(height: 25),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 800
                  ? 4
                  : constraints.maxWidth >= 500
                  ? 2
                  : 1;
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: categories.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 14,
                  mainAxisSpacing: 14,
                  mainAxisExtent: columns == 1 ? 140 : 200,
                ),
                itemBuilder: (context, index) => _CategoryCard(
                  category: categories[index],
                  selected: selectedIndex == index,
                  onTap: () => onCategoryTap(index),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SectionContainer extends StatelessWidget {
  const _SectionContainer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1160),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 50, 20, 50),
          child: child,
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.eyebrow,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onActionTap,
    this.dark = false,
  });

  final String eyebrow;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onActionTap;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final titleColor = dark ? AppColors.surface : AppColors.primary;
    final descriptionColor = dark ? AppColors.mutedOnDark : AppColors.mutedText;
    final eyebrowColor = dark ? AppColors.lime : AppColors.accent;
    final actionColor = dark ? AppColors.lime : AppColors.accent;

    return LayoutBuilder(
      builder: (context, constraints) {
        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              eyebrow,
              style: TextStyle(
                color: eyebrowColor,
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.3,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                color: titleColor,
                fontSize: constraints.maxWidth < 480 ? 25 : 30,
                height: 1.2,
                letterSpacing: -1,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              style: TextStyle(
                color: descriptionColor,
                fontSize: 12,
                height: 1.8,
              ),
            ),
          ],
        );

        if (actionLabel == null) return heading;

        final action = TextButton(
          onPressed: onActionTap,
          style: TextButton.styleFrom(
            foregroundColor: actionColor,
            padding: const EdgeInsets.symmetric(vertical: 8),
            textStyle: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          child: Text(actionLabel!),
        );

        if (constraints.maxWidth < 520) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading,
              Align(alignment: Alignment.centerRight, child: action),
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: heading),
            const SizedBox(width: 16),
            action,
          ],
        );
      },
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final _ServiceCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final icon = Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: AppColors.greenTint,
            borderRadius: BorderRadius.circular(15),
          ),
          alignment: Alignment.center,
          child: Text(category.emoji, style: const TextStyle(fontSize: 25)),
        );
        final label = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              category.name,
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              category.description,
              maxLines: constraints.maxWidth < 500 ? 3 : null,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.mutedText,
                fontSize: 11,
                height: 1.6,
              ),
            ),
          ],
        );
        final content = constraints.maxWidth < 500
            ? Row(
                children: [
                  icon,
                  const SizedBox(width: 14),
                  Expanded(child: label),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [icon, const SizedBox(height: 14), label],
              );

        return Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                border: Border.all(
                  color: selected ? AppColors.accent : AppColors.outline,
                  width: selected ? 1.5 : 1,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: content,
            ),
          ),
        );
      },
    );
  }
}

class _PopularShopsSection extends StatelessWidget {
  const _PopularShopsSection({
    required this.barbershops,
    required this.onSeeAllTap,
    required this.onDetailsTap,
    required this.onRetry,
    required this.resolvePhotoUrl,
    this.isLoading = false,
    this.errorMessage,
  });

  final List<Barbershop> barbershops;
  final VoidCallback onSeeAllTap;
  final ValueChanged<Barbershop> onDetailsTap;
  final VoidCallback onRetry;
  final String? Function(String?) resolvePhotoUrl;
  final bool isLoading;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    return _SectionContainer(
      child: Column(
        children: [
          _SectionHeading(
            eyebrow: 'PILIH TEMPAT FAVORITMU',
            title: 'Barbershop Populer',
            description: 'Temukan tempat grooming pilihan di sekitarmu.',
            actionLabel: 'Lihat Barbershop →',
            onActionTap: onSeeAllTap,
          ),
          const SizedBox(height: 25),
          if (isLoading)
            const Padding(
              padding: EdgeInsets.all(28),
              child: CircularProgressIndicator(),
            )
          else if (errorMessage != null)
            _ShopLoadError(message: errorMessage!, onRetry: onRetry)
          else if (barbershops.isEmpty)
            const _EmptySearchResult()
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 900
                    ? 3
                    : constraints.maxWidth >= 600
                    ? 2
                    : 1;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: barbershops.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    mainAxisExtent: 230,
                  ),
                  itemBuilder: (context, index) => _BarbershopCard(
                    barbershop: barbershops[index],
                    photoUrl: resolvePhotoUrl(barbershops[index].photo),
                    onDetailsTap: () => onDetailsTap(barbershops[index]),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _BarbershopCard extends StatelessWidget {
  const _BarbershopCard({
    required this.barbershop,
    required this.photoUrl,
    required this.onDetailsTap,
  });

  final Barbershop barbershop;
  final String? photoUrl;
  final VoidCallback onDetailsTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.outline),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SizedBox(
              width: double.infinity,
              child: kIsWeb || photoUrl == null
                  ? Container(
                      color: AppColors.greenTint,
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.storefront_rounded,
                        color: AppColors.accent,
                        size: 38,
                      ),
                    )
                  : Image.network(
                      photoUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: AppColors.greenTint,
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.storefront_rounded,
                          color: AppColors.accent,
                          size: 38,
                        ),
                      ),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(15, 11, 15, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        barbershop.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 15,
                      color: AppColors.mutedText,
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        barbershop.locationLabel.isEmpty
                            ? 'Lokasi belum tersedia'
                            : barbershop.locationLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.mutedText,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: onDetailsTap,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.accent,
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: const Text('Detail →'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptySearchResult extends StatelessWidget {
  const _EmptySearchResult();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.outline),
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Column(
        children: [
          Icon(Icons.search_off_rounded, color: AppColors.mutedText, size: 28),
          SizedBox(height: 8),
          Text(
            'Barbershop tidak ditemukan. Coba kata kunci lain.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.mutedText, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _ShopLoadError extends StatelessWidget {
  const _ShopLoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.outline),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off_rounded, color: AppColors.mutedText),
          const SizedBox(height: 8),
          Text(
            'Katalog barbershop gagal dimuat: $message',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.mutedText, fontSize: 12),
          ),
          const SizedBox(height: 10),
          TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
        ],
      ),
    );
  }
}

class _BookingStepsSection extends StatelessWidget {
  const _BookingStepsSection({super.key});

  static const _steps = [
    _BookingStep(
      number: '01 / TEMUKAN',
      title: 'Pilih Barbershop',
      description:
          'Jelajahi berbagai barbershop dan temukan tempat yang paling sesuai '
          'dengan kebutuhanmu.',
    ),
    _BookingStep(
      number: '02 / TENTUKAN',
      title: 'Pilih Layanan & Jadwal',
      description:
          'Tentukan layanan, barber favorit, tanggal, dan waktu booking yang '
          'kamu inginkan.',
    ),
    _BookingStep(
      number: '03 / SELESAI',
      title: 'Konfirmasi Booking',
      description:
          'Lanjutkan proses pembayaran dan simpan informasi reservasi untuk '
          'kunjunganmu.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.primary,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 58),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1160),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SectionHeading(
                eyebrow: 'BOOKING TANPA RIBET',
                title: 'Potong Rambut Jadi Lebih Mudah.',
                description:
                    'Hanya dengan beberapa langkah, jadwal grooming-mu siap.',
                dark: true,
              ),
              const SizedBox(height: 26),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 800 ? 3 : 1;
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _steps.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 18,
                      mainAxisSpacing: 14,
                      mainAxisExtent: 176,
                    ),
                    itemBuilder: (context, index) =>
                        _BookingStepCard(step: _steps[index]),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookingStepCard extends StatelessWidget {
  const _BookingStepCard({required this.step});

  final _BookingStep step;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.darkCard,
        border: Border.all(color: AppColors.darkCardOutline),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            step.number,
            style: const TextStyle(
              color: AppColors.lime,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            step.title,
            style: const TextStyle(
              color: AppColors.surface,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Text(
              step.description,
              style: const TextStyle(
                color: AppColors.mutedOnDark,
                fontSize: 11,
                height: 1.7,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CallToAction extends StatelessWidget {
  const _CallToAction({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1160),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 55, 20, 20),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 620;
              final content = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Waktunya Upgrade Penampilanmu!',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: compact ? 25 : 30,
                      height: 1.2,
                      letterSpacing: -0.8,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Jangan tunggu rambut berantakan. Temukan barbershop '
                    'pilihanmu dan atur jadwal grooming sekarang.',
                    style: TextStyle(
                      color: AppColors.mutedText,
                      fontSize: 12,
                      height: 1.8,
                    ),
                  ),
                ],
              );
              final button = FilledButton(
                onPressed: onTap,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: AppColors.surface,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 15,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: const Text('Temukan Barbershop →'),
              );

              return Container(
                width: double.infinity,
                padding: EdgeInsets.all(compact ? 25 : 40),
                decoration: BoxDecoration(
                  color: AppColors.ctaBackground,
                  borderRadius: BorderRadius.circular(23),
                ),
                child: compact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [content, const SizedBox(height: 18), button],
                      )
                    : Row(
                        children: [
                          Expanded(child: content),
                          const SizedBox(width: 24),
                          button,
                        ],
                      ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ServiceCategory {
  const _ServiceCategory({
    required this.name,
    required this.description,
    required this.emoji,
  });

  final String name;
  final String description;
  final String emoji;
}

class _BookingStep {
  const _BookingStep({
    required this.number,
    required this.title,
    required this.description,
  });

  final String number;
  final String title;
  final String description;
}
