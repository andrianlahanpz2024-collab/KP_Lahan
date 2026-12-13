import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/sync_error_banner.dart';
import '../../l10n/app_localizations.dart';
import '../../models/bike_diary_models.dart';
import '../../providers/garage_provider.dart';
import 'new_maintenance_entry_screen.dart';

enum _ServiceSortMode { newestFirst, oldestFirst, costDesc }

/// Екран журналу обслуговування з ListView, фільтрацією, сортуванням та Edit/Delete
class ServiceLogScreen extends StatefulWidget {
  final String? bikeId;

  const ServiceLogScreen({
    super.key,
    this.bikeId,
  });

  @override
  State<ServiceLogScreen> createState() => _ServiceLogScreenState();
}

class _ServiceLogScreenState extends State<ServiceLogScreen> {
  String _selectedFilter = 'All';
  _ServiceSortMode _sortMode = _ServiceSortMode.newestFirst;

  static const List<String> _filters = [
    'All',
    'Replacements',
    'Maintenance',
    'Lube',
  ];

  void _onGoBack() {
    if (Navigator.canPop(context)) {
      Navigator.of(context).pop();
    }
  }

  Future<bool> _confirmDeleteDialog(ServiceEntry entry) async {
    final l10n = context.l10nRead;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF151A16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF28322B)),
        ),
        title: Text(
          l10n.tr('Delete Service Entry?', 'Видалити запис ТО?'),
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        content: Text(
          l10n.tr(
            'Are you sure you want to delete "${entry.title}" from the service log?',
            'Ви впевнені, що хочете видалити "${entry.title}" із журналу обслуговування?',
          ),
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              l10n.cancel,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              l10n.delete,
              style: const TextStyle(
                color: Color(0xFFFF5A5A),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _confirmDeleteEntry(ServiceEntry entry) async {
    final confirmed = await _confirmDeleteDialog(entry);
    if (confirmed && mounted) {
      final provider = context.read<GarageProvider>();
      final ok = await provider.deleteServiceLog(entry.id);
      if (!mounted) return;
      if (!ok) {
        showMutationErrorSnackBar(context, provider.mutationError);
      }
    }
  }

  void _cycleSortMode() {
    setState(() {
      _sortMode = _ServiceSortMode
          .values[(_sortMode.index + 1) % _ServiceSortMode.values.length];
    });
    final provider = context.read<GarageProvider>();
    if (_sortMode == _ServiceSortMode.newestFirst) {
      provider.setServiceSortNewestFirst(true);
    } else if (_sortMode == _ServiceSortMode.oldestFirst) {
      provider.setServiceSortNewestFirst(false);
    }
  }

  String _sortLabel(AppLocalizations l10n) {
    switch (_sortMode) {
      case _ServiceSortMode.newestFirst:
        return l10n.tr('Newest', 'Найновіші');
      case _ServiceSortMode.oldestFirst:
        return l10n.tr('Oldest', 'Найстаріші');
      case _ServiceSortMode.costDesc:
        return l10n.tr('Highest Cost', 'Найдорожчі');
    }
  }

  List<ServiceEntry> _applyFilterAndSort(List<ServiceEntry> source) {
    final list = _selectedFilter == 'All'
        ? List<ServiceEntry>.from(source)
        : source.where((e) => e.filterCategory == _selectedFilter).toList();

    switch (_sortMode) {
      case _ServiceSortMode.newestFirst:
        list.sort((a, b) => b.date.compareTo(a.date));
      case _ServiceSortMode.oldestFirst:
        list.sort((a, b) => a.date.compareTo(b.date));
      case _ServiceSortMode.costDesc:
        list.sort((a, b) => b.cost.compareTo(a.cost));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _onGoBack();
      },
      child: CallbackShortcuts(
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.escape): _onGoBack,
          const SingleActivator(LogicalKeyboardKey.goBack): _onGoBack,
        },
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: SafeArea(
            child: Consumer<GarageProvider>(
              builder: (context, provider, _) {
                final l10n = context.l10n;
                if (provider.isLoading) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                }
                final bike = provider.getBikeById(widget.bikeId);
                final bikeId = bike?.id ?? '';
                final bikeName = bike?.fullName ?? 'Trek Marlin 7';
                final visibleEntries = _sortMode == _ServiceSortMode.costDesc
                    ? _applyFilterAndSort(
                        provider.getServiceEntriesForBike(bikeId),
                      )
                    : provider.sortedServiceLogsForBike(
                        bikeId,
                        categoryFilter: _selectedFilter,
                      );
                final totalSpent = provider.getTotalServiceCostForBike(bikeId);

                return Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18.0,
                    vertical: 12.0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (provider.errorMessage != null)
                        SyncErrorBanner(
                          message: provider.errorMessage!,
                          onRetry: () => context
                              .read<GarageProvider>()
                              .loadGarageData(),
                        ),
                      _buildHeader(bikeId: bikeId),
                      const SizedBox(height: 18),
                      _buildSummaryCard(
                        bikeName: bikeName,
                        totalSpent: totalSpent,
                      ),
                      const SizedBox(height: 16),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _filters.map((filter) {
                            final isSelected = filter == _selectedFilter;
                            return Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _selectedFilter = filter;
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFF142D1B)
                                        : const Color(0xFF151916),
                                    borderRadius: BorderRadius.circular(22),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppColors.primary
                                          : const Color(0xFF242D26),
                                      width: isSelected ? 1.3 : 1.0,
                                    ),
                                  ),
                                  child: Text(
                                    l10n.serviceCategoryLabel(filter),
                                    style: TextStyle(
                                      color: isSelected
                                          ? AppColors.primary
                                          : const Color(0xFFA7B1A9),
                                      fontSize: 13,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              l10n.tr(
                                'Recent service (${visibleEntries.length})',
                                'Останнє ТО (${visibleEntries.length})',
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: _cycleSortMode,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF151C17),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: const Color(0xFF242F27),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.sort_rounded,
                                    size: 14,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    _sortLabel(l10n),
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: visibleEntries.isEmpty
                            ? Center(
                                child: Text(
                                  l10n.tr(
                                    'No service entries in "$_selectedFilter"',
                                    'Немає записів у категорії "${l10n.serviceCategoryLabel(_selectedFilter)}"',
                                  ),
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 14,
                                  ),
                                ),
                              )
                            : RefreshIndicator(
                                color: AppColors.primary,
                                backgroundColor: const Color(0xFF141815),
                                onRefresh: () => context
                                    .read<GarageProvider>()
                                    .loadGarageData(
                                      delay: const Duration(milliseconds: 250),
                                    ),
                                child: ListView.separated(
                                  itemCount: visibleEntries.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 12),
                                  itemBuilder: (context, index) {
                                    final entry = visibleEntries[index];
                                    return Dismissible(
                                      key: ValueKey(entry.id),
                                      direction: DismissDirection.endToStart,
                                      confirmDismiss: (_) =>
                                          _confirmDeleteDialog(entry),
                                      onDismissed: (_) => context
                                          .read<GarageProvider>()
                                          .deleteServiceLog(entry.id),
                                      background: Container(
                                        alignment: Alignment.centerRight,
                                        padding: const EdgeInsets.only(right: 20),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF3E1C19),
                                          borderRadius:
                                              BorderRadius.circular(18),
                                        ),
                                        child: const Icon(
                                          Icons.delete_outline_rounded,
                                          color: Color(0xFFFF5252),
                                          size: 24,
                                        ),
                                      ),
                                      child: _ServiceEntryCard(
                                        entry: entry,
                                        onEdit: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  NewMaintenanceEntryScreen(
                                                bikeId: bikeId,
                                                existingEntry: entry,
                                              ),
                                            ),
                                          );
                                        },
                                        onDelete: () =>
                                            _confirmDeleteEntry(entry),
                                      ),
                                    );
                                  },
                                ),
                              ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader({required String bikeId}) {
    return Row(
      children: [
        Material(
          color: AppColors.surfaceInput,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: _onGoBack,
            customBorder: const CircleBorder(),
            child: const SizedBox(
              width: 42,
              height: 42,
              child: Icon(
                Icons.arrow_back_rounded,
                color: AppColors.textPrimary,
                size: 20,
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(
            context.l10n.tr('Service Log', 'Журнал обслуговування'),
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.3,
            ),
          ),
        ),
        Material(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => NewMaintenanceEntryScreen(bikeId: bikeId),
                ),
              );
            },
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.add_rounded, color: Colors.black, size: 17),
                  const SizedBox(width: 4),
                  Text(
                    context.l10n.add,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryCard({
    required String bikeName,
    required double totalSpent,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF132517),
            Color(0xFF19301F),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF285533), width: 1.0),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '\$${totalSpent.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 30,
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  context.l10n.tr(
                    'spent on this bike',
                    'витрачено на цей велосипед',
                  ),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  context.l10n.tr(
                    '$bikeName · all-time service total',
                    '$bikeName · загалом за весь час',
                  ),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
              color: Color(0xFF1C3A23),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.receipt_long_outlined,
              color: AppColors.primary,
              size: 22,
            ),
          ),
        ],
      ),
    );
  }
}

class _ServiceEntryCard extends StatelessWidget {
  final ServiceEntry entry;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _ServiceEntryCard({
    required this.entry,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final costColor = entry.cost > 0
        ? AppColors.primary
        : const Color(0xFFBDC7BF);

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFF141815),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF232B25), width: 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFF162D1C),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(entry.icon, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      entry.componentShortName.toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10.5,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '\$${entry.cost.toStringAsFixed(2)}',
                style: TextStyle(
                  color: costColor,
                  fontSize: 15.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          if (entry.notes.trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              entry.notes,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                height: 1.35,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      entry.dateLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (entry.resetCounter)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF193822),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          context.l10n.tr('Reset to 100%', 'Скинуто до 100%'),
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _CircleIconAction(
                icon: Icons.manage_accounts_outlined,
                iconColor: AppColors.textSecondary,
                bgColor: const Color(0xFF1E241F),
                onTap: onEdit,
              ),
              const SizedBox(width: 8),
              _CircleIconAction(
                icon: Icons.delete_outline_rounded,
                iconColor: const Color(0xFFFF5252),
                bgColor: const Color(0xFF3E1C19),
                onTap: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CircleIconAction extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color bgColor;
  final VoidCallback onTap;

  const _CircleIconAction({
    required this.icon,
    required this.iconColor,
    required this.bgColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bgColor,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(icon, color: iconColor, size: 17),
        ),
      ),
    );
  }
}
