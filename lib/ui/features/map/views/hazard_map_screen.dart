import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';

import '../../../../config/app_config.dart';
import '../../../../domain/models/hazard_marker.dart';
import '../../../core/app_theme.dart';
import '../../../core/hazard_style.dart';
import '../../home/view_models/dashboard_view_model.dart';
import 'report_hazard_screen.dart';

class HazardMapScreen extends StatefulWidget {
  const HazardMapScreen({super.key, required this.viewModel});

  final DashboardViewModel viewModel;

  @override
  State<HazardMapScreen> createState() => _HazardMapScreenState();
}

class _HazardMapScreenState extends State<HazardMapScreen> {
  final MapController _mapController = MapController();
  String _selectedFilter = 'All';

  LatLng get _initialCenter {
    final loc = widget.viewModel.currentLocation;
    if (loc != null) {
      return LatLng(loc.latitude, loc.longitude);
    }
    if (widget.viewModel.hazards.isNotEmpty) {
      final first = widget.viewModel.hazards.first;
      return LatLng(first.latitude, first.longitude);
    }
    return const LatLng(3.0715, 101.5002);
  }

  void _centerOnUser() {
    final loc = widget.viewModel.currentLocation;
    if (loc != null) {
      _mapController.move(LatLng(loc.latitude, loc.longitude), 15);
    } else {
      widget.viewModel.refreshLocationAndSync();
    }
  }

  Future<void> _openReportScreen([LatLng? point]) async {
    final reported = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ReportHazardScreen(
          viewModel: widget.viewModel,
          initialPoint: point,
        ),
      ),
    );
    if (reported == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hazard reported and synced from server.'),
        ),
      );
    }
  }

  void _showHazardDetails(HazardMarker hazard) {
    final visual = hazardVisualFor(hazard.hazardType);
    final dateFmt = DateFormat('dd MMM yyyy');
    final timeFmt = DateFormat('hh:mm:ss a');

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: visual.color.withValues(alpha: 0.14),
                    child: Icon(visual.icon, color: visual.color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hazard.hazardType,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          hazard.locationName,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: (hazard.isAdminReport
                              ? AppTheme.hazardRed
                              : AppTheme.amberAccent)
                          .withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      hazard.isAdminReport ? 'Admin' : 'Crowdsourced',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: hazard.isAdminReport
                            ? AppTheme.hazardRed
                            : const Color(0xFFB45309),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Text(
                  hazard.description,
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
              ),
              const SizedBox(height: 14),
              _DetailLine(
                icon: Icons.person_outline_rounded,
                label: 'Reported By',
                value: hazard.reportedBy,
              ),
              const SizedBox(height: 8),
              _DetailLine(
                icon: Icons.calendar_today_outlined,
                label: 'Date Reported',
                value: dateFmt.format(hazard.reportedAt),
              ),
              const SizedBox(height: 8),
              _DetailLine(
                icon: Icons.access_time_rounded,
                label: 'Time Reported',
                value: timeFmt.format(hazard.reportedAt),
              ),
              const SizedBox(height: 8),
              _DetailLine(
                icon: Icons.gps_fixed_rounded,
                label: 'GPS Coordinates',
                value:
                    '${hazard.latitude.toStringAsFixed(6)}, ${hazard.longitude.toStringAsFixed(6)}',
              ),
              if (hazard.reportedByUid == widget.viewModel.user.id ||
                  widget.viewModel.user.role == 'admin') ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.hazardRed,
                      side: BorderSide(
                        color: AppTheme.hazardRed.withValues(alpha: 0.45),
                      ),
                    ),
                    onPressed: () async {
                      final confirmed = await showDialog<bool>(
                        context: sheetContext,
                        builder: (dialogContext) => AlertDialog(
                          title: const Text('Delete Hazard Marker?'),
                          content: Text(
                            'Remove "${hazard.hazardType}" at ${hazard.locationName}?',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(false),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.hazardRed,
                              ),
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(true),
                              child: const Text('Delete'),
                            ),
                          ],
                        ),
                      );
                      if (confirmed != true) return;
                      await widget.viewModel.deleteHazard(hazard.id);
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Hazard marker deleted.'),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Delete Marker'),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.viewModel,
      builder: (context, _) {
        final vm = widget.viewModel;
        final filteredHazards = _selectedFilter == 'All'
            ? vm.hazards
            : vm.hazards
                .where((h) => h.hazardType == _selectedFilter)
                .toList();

        final markers = <Marker>[
          ...filteredHazards.map((hazard) {
            final visual = hazardVisualFor(hazard.hazardType);
            return Marker(
              point: LatLng(hazard.latitude, hazard.longitude),
              width: 44,
              height: 44,
              child: GestureDetector(
                onTap: () => _showHazardDetails(hazard),
                child: Tooltip(
                  message:
                      '${hazard.hazardType} • ${hazard.reportedBy}',
                  child: Container(
                    decoration: BoxDecoration(
                      color: visual.color,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.5),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(visual.icon, color: Colors.white, size: 22),
                  ),
                ),
              ),
            );
          }),
          if (vm.currentLocation != null)
            Marker(
              point: LatLng(
                vm.currentLocation!.latitude,
                vm.currentLocation!.longitude,
              ),
              width: 34,
              height: 34,
              child: Container(
                decoration: BoxDecoration(
                  color: AppTheme.tealPrimary,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 6,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.navigation_rounded,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
        ];

        return Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: _initialCenter,
                initialZoom: 13.5,
                onLongPress: (_, point) => _openReportScreen(point),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.null_direction',
                ),
                MarkerLayer(markers: markers),
              ],
            ),
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Material(
                    elevation: 2,
                    borderRadius: BorderRadius.circular(14),
                    color: Colors.white.withValues(alpha: 0.96),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.cloud_download_outlined,
                            color: AppTheme.tealPrimary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${filteredHazards.length} hazard markers • Long-press map to pin',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed:
                                vm.isLoadingHazards ? null : vm.downloadHazards,
                            icon: vm.isLoadingHazards
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Download'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        _FilterChipItem(
                          label: 'All',
                          selected: _selectedFilter == 'All',
                          onSelected: () =>
                              setState(() => _selectedFilter = 'All'),
                        ),
                        ...AppConfig.hazardTypes.map(
                          (type) => _FilterChipItem(
                            label: type,
                            selected: _selectedFilter == type,
                            onSelected: () =>
                                setState(() => _selectedFilter = type),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (vm.hazardsError != null)
              Positioned(
                bottom: 90,
                left: 16,
                right: 16,
                child: Material(
                  color: AppTheme.hazardRed,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'Could not download markers: ${vm.hazardsError}',
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                ),
              ),
            Positioned(
              right: 16,
              bottom: 16,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FloatingActionButton.small(
                    heroTag: 'center_gps_fab',
                    onPressed: _centerOnUser,
                    backgroundColor: Colors.white,
                    foregroundColor: AppTheme.navySlate,
                    tooltip: 'Center on My GPS',
                    child: const Icon(Icons.my_location_rounded),
                  ),
                  const SizedBox(height: 10),
                  FloatingActionButton.extended(
                    heroTag: 'report_hazard_fab',
                    onPressed: () => _openReportScreen(),
                    backgroundColor: AppTheme.amberAccent,
                    foregroundColor: AppTheme.navySlate,
                    icon: const Icon(Icons.add_location_alt_rounded),
                    label: const Text(
                      'Report Hazard',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: selected,
        onSelected: (_) => onSelected(),
        backgroundColor: Colors.white.withValues(alpha: 0.94),
        selectedColor: AppTheme.tealPrimary.withValues(alpha: 0.22),
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  const _DetailLine({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 17, color: const Color(0xFF64748B)),
        const SizedBox(width: 8),
        SizedBox(
          width: 118,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
