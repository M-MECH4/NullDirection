import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../config/app_config.dart';
import '../../../../domain/models/hazard_marker.dart';
import '../../../../domain/models/location_snapshot.dart';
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
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'All';
  bool _hasAutoCenteredOnUser = false;
  bool _isSearchingLocation = false;
  List<LocationSnapshot> _searchResults = const [];
  LocationSnapshot? _searchedLocation;

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_onViewModelChanged);
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_onViewModelChanged);
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _searchLocation() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      setState(() {
        _searchResults = const [];
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _isSearchingLocation = true);

    final matches = await widget.viewModel.searchLocations(query);
    if (!mounted) return;

    setState(() {
      _isSearchingLocation = false;
      _searchResults = matches;
    });

    if (matches.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No locations found for "$query".')),
      );
    } else if (matches.length == 1) {
      _selectSearchResult(matches.first);
    }
  }

  void _selectSearchResult(LocationSnapshot location) {
    setState(() {
      _searchedLocation = location;
      _searchResults = const [];
      _searchController.text = location.locationName;
    });
    try {
      _mapController.move(
        LatLng(location.latitude, location.longitude),
        15.5,
      );
    } catch (_) {
      // Ignore if map controller is not attached.
    }
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _searchResults = const [];
      _searchedLocation = null;
    });
  }

  void _onViewModelChanged() {
    final loc = widget.viewModel.currentLocation;
    if (!_hasAutoCenteredOnUser && loc != null) {
      _hasAutoCenteredOnUser = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        try {
          _mapController.move(LatLng(loc.latitude, loc.longitude), 14);
        } catch (_) {
          // Ignore if map is not yet ready.
        }
      });
    }
  }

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

  void _fitMarkersOnMap(List<HazardMarker> markers) {
    if (markers.isEmpty) return;
    try {
      if (markers.length == 1) {
        final m = markers.first;
        _mapController.move(LatLng(m.latitude, m.longitude), 15);
        return;
      }
      final points =
          markers.map((m) => LatLng(m.latitude, m.longitude)).toList();
      final bounds = LatLngBounds.fromPoints(points);
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.fromLTRB(48, 130, 48, 96),
          maxZoom: 15,
        ),
      );
    } catch (_) {
      // Ignore if map controller is not attached.
    }
  }

  Future<void> _downloadMarkers() async {
    final vm = widget.viewModel;
    await vm.downloadHazards();
    if (!mounted) return;

    if (vm.hazardsError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.hazardRed,
          content: Text('Download failed: ${vm.hazardsError}'),
        ),
      );
      return;
    }

    final filtered = _selectedFilter == 'All'
        ? vm.hazards
        : vm.hazards.where((h) => h.hazardType == _selectedFilter).toList();
    _fitMarkersOnMap(filtered.isNotEmpty ? filtered : vm.hazards);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Downloaded ${vm.hazards.length} hazard marker${vm.hazards.length == 1 ? '' : 's'} from server.',
        ),
      ),
    );
  }

  Future<void> _exportMarkersJson(List<HazardMarker> hazards) async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Use the Web Console table to export markers on web.'),
        ),
      );
      return;
    }

    try {
      final dir = await getExternalStorageDirectory() ??
          await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/nulldirection_hazards.json');
      final payload = hazards
          .map(
            (h) => {
              'id': h.id,
              'hazardType': h.hazardType,
              'locationName': h.locationName,
              'description': h.description,
              'latitude': h.latitude,
              'longitude': h.longitude,
              'reportedBy': h.reportedBy,
              'sourceRole': h.sourceRole,
              'reportedAt': h.reportedAt.toIso8601String(),
            },
          )
          .toList();
      await file.writeAsString(
        const JsonEncoder.withIndent('  ').convert({'hazards': payload}),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved markers file to ${file.path}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppTheme.hazardRed,
          content: Text('Could not save file: $e'),
        ),
      );
    }
  }

  void _showDownloadedMarkersSheet(List<HazardMarker> hazards) {
    final fmt = DateFormat('dd MMM yyyy, hh:mm a');
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          minChildSize: 0.35,
          maxChildSize: 0.85,
          builder: (_, scrollController) {
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 16, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Downloaded Markers (${hazards.length})',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: hazards.isEmpty
                            ? null
                            : () {
                                Navigator.of(sheetContext).pop();
                                _exportMarkersJson(hazards);
                              },
                        icon: const Icon(Icons.save_alt_rounded, size: 18),
                        label: const Text('Save JSON'),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: hazards.isEmpty
                      ? const Center(
                          child: Text('No hazard markers downloaded yet.'),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          itemCount: hazards.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, index) {
                            final h = hazards[index];
                            final visual = hazardVisualFor(h.hazardType);
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor:
                                    visual.color.withValues(alpha: 0.14),
                                child: Icon(visual.icon, color: visual.color),
                              ),
                              title: Text(
                                h.hazardType,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${h.locationName}\n${h.reportedBy} • ${fmt.format(h.reportedAt)}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              isThreeLine: true,
                              trailing: const Icon(Icons.near_me_outlined),
                              onTap: () {
                                Navigator.of(sheetContext).pop();
                                _mapController.move(
                                  LatLng(h.latitude, h.longitude),
                                  15.5,
                                );
                                _showHazardDetails(h);
                              },
                            );
                          },
                        ),
                ),
              ],
            );
          },
        );
      },
    );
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
          if (_searchedLocation != null)
            Marker(
              point: LatLng(
                _searchedLocation!.latitude,
                _searchedLocation!.longitude,
              ),
              width: 44,
              height: 44,
              child: Tooltip(
                message: _searchedLocation!.locationName,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.navySlate,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 6,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.search_rounded,
                    color: AppTheme.amberAccent,
                    size: 22,
                  ),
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
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.search_rounded,
                            color: AppTheme.navySlate,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              textInputAction: TextInputAction.search,
                              onSubmitted: (_) => _searchLocation(),
                              decoration: const InputDecoration(
                                hintText: 'Search location (e.g., UiTM Jasin, Shah Alam)...',
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                isDense: true,
                                contentPadding: EdgeInsets.symmetric(vertical: 8),
                              ),
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          if (_searchController.text.isNotEmpty ||
                              _searchedLocation != null)
                            IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: _clearSearch,
                            ),
                          TextButton(
                            onPressed:
                                _isSearchingLocation ? null : _searchLocation,
                            child: _isSearchingLocation
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Search'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_searchResults.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Material(
                      elevation: 3,
                      borderRadius: BorderRadius.circular(12),
                      color: Colors.white,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 200),
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          itemCount: _searchResults.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (_, index) {
                            final item = _searchResults[index];
                            return ListTile(
                              dense: true,
                              leading: const Icon(
                                Icons.place_outlined,
                                color: AppTheme.tealPrimary,
                                size: 20,
                              ),
                              title: Text(
                                item.locationName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                              subtitle: Text(
                                item.formattedCoordinates,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                ),
                              ),
                              onTap: () => _selectSearchResult(item),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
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
                            child: InkWell(
                              onTap: () =>
                                  _showDownloadedMarkersSheet(filteredHazards),
                              child: Text(
                                '${filteredHazards.length} hazard markers • Tap to view list',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed:
                                vm.isLoadingHazards ? null : _downloadMarkers,
                            icon: vm.isLoadingHazards
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.download_rounded, size: 18),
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
            if (_searchedLocation != null)
              Positioned(
                bottom: 16,
                left: 16,
                right: 165,
                child: Material(
                  elevation: 3,
                  borderRadius: BorderRadius.circular(14),
                  color: Colors.white.withValues(alpha: 0.97),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _searchedLocation!.locationName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          children: [
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () => _openReportScreen(
                                LatLng(
                                  _searchedLocation!.latitude,
                                  _searchedLocation!.longitude,
                                ),
                              ),
                              icon: const Icon(
                                Icons.add_location_alt_outlined,
                                size: 15,
                              ),
                              label: const Text(
                                'Report Here',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: _clearSearch,
                              child: const Text(
                                'Clear',
                                style: TextStyle(fontSize: 11.5),
                              ),
                            ),
                          ],
                        ),
                      ],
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
