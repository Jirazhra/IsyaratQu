import 'package:flutter/material.dart';

import '../admin_dashboard_api.dart';
import '../../core/theme/app_radius.dart';

class AdminDashboardPageHeader extends StatelessWidget {
  const AdminDashboardPageHeader({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFFFE58A),
            borderRadius: BorderRadius.circular(AppRadius.capsule),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.menu_book_rounded, size: 14, color: Color(0xFF79530A)),
              SizedBox(width: 6),
              Text(
                'Ruang Admin',
                style: TextStyle(
                  color: Color(0xFF79530A),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Dashboard Admin',
          style: Theme.of(context).textTheme.headlineLarge?.copyWith(
            color: const Color(0xFF142F60),
            fontSize: 40,
            fontWeight: FontWeight.w800,
            height: 1.12,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          'Kelola materi dan pantau kegiatan belajar.',
          style: Theme.of(context).textTheme.bodyLarge
              ?.copyWith(color: const Color(0xFF3D5C84), fontSize: 15),
        ),
      ],
    );
  }
}

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({
    super.key,
    required this.api,
    required this.onManageMaterials,
    required this.onManageQuizzes,
    required this.onViewReports,
  });

  final AdminDashboardApi api;
  final VoidCallback onManageMaterials;
  final VoidCallback onManageQuizzes;
  final VoidCallback onViewReports;

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  late Future<AdminDashboardData> _dashboardFuture;

  @override
  void initState() {
    super.initState();
    _dashboardFuture = widget.api.getDashboard();
  }

  void _retry() {
    setState(() {
      _dashboardFuture = widget.api.getDashboard();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AdminDashboardData>(
      future: _dashboardFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _DashboardLoading();
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return _DashboardError(
            message:
                snapshot.error?.toString() ?? 'Data dashboard belum tersedia.',
            onRetry: _retry,
          );
        }

        return _DashboardContent(
          data: snapshot.data!,
          onRefresh: _retry,
          onManageMaterials: widget.onManageMaterials,
          onManageQuizzes: widget.onManageQuizzes,
          onViewReports: widget.onViewReports,
        );
      },
    );
  }
}

class _DashboardLoading extends StatelessWidget {
  const _DashboardLoading();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 100),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Color(0xFF087AFE)),
            SizedBox(height: 14),
            Text(
              'Memuat ringkasan dashboard...',
              style: TextStyle(color: Color(0xFF526B8B)),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashboardError extends StatelessWidget {
  const _DashboardError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFD7E8F8)),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.cloud_off_rounded,
            size: 42,
            color: Color(0xFF7892B0),
          ),
          const SizedBox(height: 12),
          const Text(
            'Dashboard belum dapat dimuat',
            style: TextStyle(
              color: Color(0xFF17345F),
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF5B708A), height: 1.45),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Coba Lagi'),
          ),
        ],
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.data,
    required this.onRefresh,
    required this.onManageMaterials,
    required this.onManageQuizzes,
    required this.onViewReports,
  });

  final AdminDashboardData data;
  final VoidCallback onRefresh;
  final VoidCallback onManageMaterials;
  final VoidCallback onManageQuizzes;
  final VoidCallback onViewReports;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Ringkasan Belajar',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: const Color(0xFF17345F),
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Muat ulang dashboard',
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh_rounded),
              color: const Color(0xFF1769C9),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final columns = width >= 1000
                ? 4
                : width >= 590
                ? 2
                : 1;
            final spacing = 14.0;
            final cardWidth = (width - (spacing * (columns - 1))) / columns;

            final cards = [
              _StatCard(
                value: data.totalMaterials,
                label: 'Total Materi',
                icon: Icons.menu_book_rounded,
                colors: const [Color(0xFF7DEAF4), Color(0xFF35CBE2)],
                iconColor: const Color(0xFF17649B),
              ),
              _StatCard(
                value: data.totalQuizzes,
                label: 'Total Kuis',
                icon: Icons.assignment_turned_in_rounded,
                colors: const [Color(0xFFFFE75C), Color(0xFFFFCA00)],
                iconColor: const Color(0xFF8C6900),
              ),
              _StatCard(
                value: data.totalLearners,
                label: 'Pengguna Terdaftar',
                icon: Icons.people_alt_rounded,
                colors: const [Color(0xFF7BE9C5), Color(0xFF39DDAE)],
                iconColor: const Color(0xFF187B66),
              ),
              _StatCard(
                value: data.totalPracticeSessions,
                label: 'Sesi Latihan',
                icon: Icons.play_circle_outline_rounded,
                colors: const [Color(0xFFE7B0FF), Color(0xFFD39AFF)],
                iconColor: const Color(0xFF8C4D9C),
              ),
            ];

            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                for (final card in cards)
                  SizedBox(width: cardWidth, child: card),
              ],
            );
          },
        ),
        const SizedBox(height: 30),
        LayoutBuilder(
          builder: (context, constraints) {
            final recentCard = _RecentMaterialsCard(
              materials: data.recentMaterials,
              totalMaterials: data.totalMaterials,
              onManageMaterials: onManageMaterials,
            );
            final sideCards = _QuickAccessCard(
              onManageMaterials: onManageMaterials,
              onManageQuizzes: onManageQuizzes,
              onViewReports: onViewReports,
            );

            if (constraints.maxWidth < 850) {
              return Column(
                children: [recentCard, const SizedBox(height: 18), sideCards],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: recentCard),
                const SizedBox(width: 22),
                Expanded(flex: 2, child: sideCards),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.value,
    required this.label,
    required this.icon,
    required this.colors,
    required this.iconColor,
  });

  final int value;
  final String label;
  final IconData icon;
  final List<Color> colors;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 104),
      padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: colors.last.withValues(alpha: 0.45)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final valueText = Text(
            value.toString(),
            style: const TextStyle(
              color: Color(0xFF142F60),
              fontSize: 31,
              fontWeight: FontWeight.w800,
              height: 1.05,
            ),
          );
          final iconTile = Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.58),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: iconColor, size: 23),
          );
          final labelText = Text(
            label,
            style: const TextStyle(
              color: Color(0xFF17345F),
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          );

          if (constraints.maxWidth < 220) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Expanded(child: valueText),
                    iconTile,
                  ],
                ),
                const SizedBox(height: 6),
                labelText,
              ],
            );
          }

          return Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [valueText, const SizedBox(height: 9), labelText],
                ),
              ),
              const SizedBox(width: 8),
              iconTile,
            ],
          );
        },
      ),
    );
  }
}

class _RecentMaterialsCard extends StatelessWidget {
  const _RecentMaterialsCard({
    required this.materials,
    required this.totalMaterials,
    required this.onManageMaterials,
  });

  final List<AdminRecentMaterial> materials;
  final int totalMaterials;
  final VoidCallback onManageMaterials;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFD9E9FA)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x142B5E91),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 17, 20, 15),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 520;
                final title = Text(
                  'Materi Terbaru',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: const Color(0xFF17345F),
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                );
                final action = FilledButton.icon(
                  onPressed: onManageMaterials,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 17),
                  label: const Text('Kelola Materi'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF0875EF),
                    foregroundColor: Colors.white,
                    elevation: 3,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                );

                if (compact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [title, const SizedBox(height: 10), action],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: title),
                    action,
                  ],
                );
              },
            ),
          ),
          if (materials.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 42, horizontal: 20),
              child: Column(
                children: [
                  Icon(
                    Icons.menu_book_outlined,
                    size: 34,
                    color: Color(0xFF9AAFC5),
                  ),
                  SizedBox(height: 9),
                  Text(
                    'Belum ada materi yang dibuat.',
                    style: TextStyle(
                      color: Color(0xFF5D718A),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 570) {
                  return Column(
                    children: [
                      for (final material in materials)
                        _CompactMaterialRow(material: material),
                    ],
                  );
                }

                return Column(
                  children: [
                    const _MaterialTableHeader(),
                    for (final material in materials)
                      _MaterialTableRow(material: material),
                  ],
                );
              },
            ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 15),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Color(0xFFE5EDF5))),
            ),
            child: Text(
              'Menampilkan ${materials.length} dari $totalMaterials materi',
              style: const TextStyle(color: Color(0xFF496789), fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _MaterialTableHeader extends StatelessWidget {
  const _MaterialTableHeader();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      color: Color(0xFF36577E),
      fontSize: 13,
      fontWeight: FontWeight.w700,
    );

    return Container(
      color: const Color(0xFFDDEEFF),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: const Row(
        children: [
          Expanded(flex: 5, child: Text('Judul Materi', style: style)),
          Expanded(flex: 2, child: Text('Tahap Belajar', style: style)),
          Expanded(flex: 3, child: Text('Ketersediaan', style: style)),
          Expanded(flex: 2, child: Text('Aksi', style: style)),
        ],
      ),
    );
  }
}

class _MaterialTableRow extends StatelessWidget {
  const _MaterialTableRow({required this.material});

  final AdminRecentMaterial material;

  @override
  Widget build(BuildContext context) {
    final available = material.publicationStatus == 'published';

    return Container(
      constraints: const BoxConstraints(minHeight: 78),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE9EEF3))),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  material.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF17345F),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'MT-${material.id.toString().padLeft(3, '0')}',
                  style: const TextStyle(
                    color: Color(0xFF496789),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              material.categoryName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF36577E),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerLeft,
              child: _AvailabilityBadge(available: available),
            ),
          ),
          Expanded(
            flex: 2,
            child: TextButton(
              onPressed: () => _showMaterialDetails(context, material),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF075CE5),
                padding: EdgeInsets.zero,
                alignment: Alignment.centerLeft,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      'Lihat Detail',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  SizedBox(width: 3),
                  Icon(Icons.chevron_right_rounded, size: 17),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactMaterialRow extends StatelessWidget {
  const _CompactMaterialRow({required this.material});

  final AdminRecentMaterial material;

  @override
  Widget build(BuildContext context) {
    final available = material.publicationStatus == 'published';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE9EEF3))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            material.title,
            style: const TextStyle(
              color: Color(0xFF17345F),
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'MT-${material.id.toString().padLeft(3, '0')}  •  ${material.categoryName}',
            style: const TextStyle(color: Color(0xFF496789), fontSize: 12),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final badge = _AvailabilityBadge(available: available);
              final action = TextButton(
                onPressed: () => _showMaterialDetails(context, material),
                child: const Text('Lihat Detail'),
              );

              if (constraints.maxWidth < 340) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    badge,
                    Align(alignment: Alignment.centerRight, child: action),
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: badge),
                  action,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _AvailabilityBadge extends StatelessWidget {
  const _AvailabilityBadge({required this.available});

  final bool available;

  @override
  Widget build(BuildContext context) {
    final foreground = available
        ? const Color(0xFF176B59)
        : const Color(0xFF5D7391);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: available ? const Color(0xFFDEF7EE) : const Color(0xFFE9EEF3),
        borderRadius: BorderRadius.circular(AppRadius.capsule),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            available
                ? Icons.check_rounded
                : Icons.pause_circle_outline_rounded,
            size: 13,
            color: foreground,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              available ? 'Tersedia' : 'Tidak Tersedia',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: foreground,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void _showMaterialDetails(BuildContext context, AdminRecentMaterial material) {
  final availability = material.publicationStatus == 'published'
      ? 'Tersedia'
      : 'Tidak Tersedia';

  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Detail Materi'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            material.title,
            style: const TextStyle(
              color: Color(0xFF17345F),
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: 12),
          _DetailLine(
            label: 'ID Materi',
            value: 'MT-${material.id.toString().padLeft(3, '0')}',
          ),
          _DetailLine(label: 'Kategori', value: material.categoryName),
          _DetailLine(label: 'Ketersediaan', value: availability),
          _DetailLine(
            label: 'Versi Konten',
            value: material.contentVersion.toString(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Tutup'),
        ),
      ],
    ),
  );
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFF657A92), fontSize: 13),
            ),
          ),
          const Text(':  '),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: Color(0xFF243F63),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAccessCard extends StatelessWidget {
  const _QuickAccessCard({
    required this.onManageMaterials,
    required this.onManageQuizzes,
    required this.onViewReports,
  });

  final VoidCallback onManageMaterials;
  final VoidCallback onManageQuizzes;
  final VoidCallback onViewReports;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 17),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD9E9FA)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x142B5E91),
            blurRadius: 15,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Akses Cepat',
            style: TextStyle(
              color: Color(0xFF17345F),
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 13),
          _QuickAccessButton(
            label: 'Tambah Materi',
            icon: Icons.add_rounded,
            background: const Color(0xFFDCEEFF),
            onTap: onManageMaterials,
          ),
          const SizedBox(height: 8),
          _QuickAccessButton(
            label: 'Kelola Soal Kuis',
            icon: Icons.assignment_turned_in_outlined,
            onTap: onManageQuizzes,
          ),
          const SizedBox(height: 8),
          _QuickAccessButton(
            label: 'Lihat Laporan Progres',
            icon: Icons.bar_chart_rounded,
            onTap: onViewReports,
          ),
        ],
      ),
    );
  }
}

class _QuickAccessButton extends StatelessWidget {
  const _QuickAccessButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.background = Colors.white,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFDCE8F4)),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F2FF),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: const Color(0xFF1769C9), size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF17345F),
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF1769C9),
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
