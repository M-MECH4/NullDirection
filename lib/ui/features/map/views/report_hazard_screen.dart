import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../config/app_config.dart';
import '../../../../domain/models/location_snapshot.dart';
import '../../../core/app_theme.dart';
import '../../home/view_models/dashboard_view_model.dart';

class ReportHazardScreen extends StatefulWidget {
  const ReportHazardScreen({
    super.key,
    required this.viewModel,
    this.initialPoint,
  });

  final DashboardViewModel viewModel;
  final LatLng? initialPoint;

  @override
  State<ReportHazardScreen> createState() => _ReportHazardScreenState();
}

class _ReportHazardScreenState extends State<ReportHazardScreen> {
  final _formKey = GlobalKey<FormState>();
  final _locationController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _mapController = MapController();

  String _selectedType = AppConfig.hazardTypes.first;
  late LatLng _selectedPoint;
  bool _isSubmitting = false;
  bool _isResolvingAddress = false;
  bool _isDetectingLocation = false;
  bool _isLookingUpLocation = false;
  String? _statusMessage;
  String? _error;

  @override
  void initState() {
    super.initState();
    final current = widget.viewModel.currentLocation;
    if (widget.initialPoint != null) {
      _selectedPoint = widget.initialPoint!;
      _resolveAddressForPoint(_selectedPoint);
    } else if (current != null) {
      _selectedPoint = LatLng(current.latitude, current.longitude);
      _locationController.text = current.locationName;
    } else {
      _selectedPoint = const LatLng(3.0715, 101.5002);
    }
  }

  @override
  void dispose() {
    _locationController.dispose();
    _descriptionController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _movePinAndCamera(LatLng point, {double zoom = 15.5}) {
    setState(() => _selectedPoint = point);
    try {
      _mapController.move(point, zoom);
    } catch (_) {
      // MapController may not be attached in headless widget tests.
    }
  }

  Future<void> _resolveAddressForPoint(LatLng point) async {
    setState(() {
      _isResolvingAddress = true;
      _error = null;
    });
    final address =
        await widget.viewModel.resolveAddress(point.latitude, point.longitude);
    if (!mounted) return;
    setState(() {
      _locationController.text = address;
      _isResolvingAddress = false;
    });
  }

  Future<void> _detectCurrentLocation() async {
    setState(() {
      _isDetectingLocation = true;
      _error = null;
      _statusMessage = 'Detecting current GPS location...';
    });

    await widget.viewModel.refreshLocationAndSync();
    if (!mounted) return;

    final loc = widget.viewModel.currentLocation;
    if (loc != null) {
      final point = LatLng(loc.latitude, loc.longitude);
      _movePinAndCamera(point, zoom: 16);
      setState(() {
        _locationController.text = loc.locationName;
        _isDetectingLocation = false;
        _statusMessage = 'Detected current GPS: ${loc.formattedCoordinates}';
      });
    } else {
      setState(() {
        _isDetectingLocation = false;
        _statusMessage = null;
        _error = widget.viewModel.locationError ??
            'Could not detect current location.';
      });
    }
  }

  Future<void> _quickFillFromInsertedText() async {
    final query = _locationController.text.trim();
    if (query.isEmpty) {
      setState(() {
        _error = 'Type a location name first to quick-fill GPS coordinates.';
      });
      return;
    }

    setState(() {
      _isLookingUpLocation = true;
      _error = null;
      _statusMessage = 'Finding GPS for "$query"...';
    });

    final match = await widget.viewModel.lookupLocationByName(query);
    if (!mounted) return;

    if (match != null) {
      final point = LatLng(match.latitude, match.longitude);
      _movePinAndCamera(point);
      setState(() {
        _locationController.text = match.locationName;
        _isLookingUpLocation = false;
        _statusMessage =
            'Quick-filled GPS (${match.formattedCoordinates}) for inserted location.';
      });
    } else {
      setState(() {
        _isLookingUpLocation = false;
        _statusMessage = null;
        _error = 'No coordinates found for "$query". Tap the map to pin it.';
      });
    }
  }

  void _applyQuickFillPreset(LocationSnapshot preset) {
    final point = LatLng(preset.latitude, preset.longitude);
    _movePinAndCamera(point);
    setState(() {
      _locationController.text = preset.locationName;
      _error = null;
      _statusMessage = 'Quick-filled "${preset.locationName}".';
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      await widget.viewModel.submitCrowdsourcedHazard(
        hazardType: _selectedType,
        locationName: _locationController.text.trim(),
        description: _descriptionController.text.trim(),
        latitude: _selectedPoint.latitude,
        longitude: _selectedPoint.longitude,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final quickFillOptions = widget.viewModel.insertedLocations;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Report Crowdsourced Hazard'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Expanded(
                          child: Text(
                            'Tap map or detect current location',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          '${_selectedPoint.latitude.toStringAsFixed(5)}, ${_selectedPoint.longitude.toStringAsFixed(5)}',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 12,
                            color: AppTheme.tealPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 200,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: FlutterMap(
                          mapController: _mapController,
                          options: MapOptions(
                            initialCenter: _selectedPoint,
                            initialZoom: 15,
                            onTap: (_, point) {
                              _movePinAndCamera(point, zoom: 15.5);
                              _resolveAddressForPoint(point);
                            },
                          ),
                          children: [
                            TileLayer(
                              urlTemplate:
                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName: 'com.example.null_direction',
                            ),
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: _selectedPoint,
                                  width: 44,
                                  height: 44,
                                  child: const Icon(
                                    Icons.location_on_rounded,
                                    color: AppTheme.hazardRed,
                                    size: 40,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed:
                            _isDetectingLocation ? null : _detectCurrentLocation,
                        icon: _isDetectingLocation
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.my_location_rounded, size: 18),
                        label: Text(
                          _isDetectingLocation
                              ? 'Detecting Current Location...'
                              : 'Detect Current Location',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (quickFillOptions.isNotEmpty) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Quick-Fill Inserted Locations',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: quickFillOptions
                            .take(6)
                            .map(
                              (preset) => ActionChip(
                                avatar: const Icon(
                                  Icons.place_rounded,
                                  size: 16,
                                  color: AppTheme.tealPrimary,
                                ),
                                label: ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 220),
                                  child: Text(
                                    preset.locationName,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                onPressed: () => _applyQuickFillPreset(preset),
                              ),
                            )
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _selectedType,
                      decoration: const InputDecoration(
                        labelText: 'Type of Hazard',
                        prefixIcon: Icon(Icons.warning_amber_rounded),
                      ),
                      items: AppConfig.hazardTypes
                          .map(
                            (type) => DropdownMenuItem(
                              value: type,
                              child: Text(type),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _selectedType = value);
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _locationController,
                            textInputAction: TextInputAction.search,
                            onFieldSubmitted: (_) =>
                                _quickFillFromInsertedText(),
                            decoration: InputDecoration(
                              labelText: 'Hazard Location',
                              hintText: 'Enter address or place name...',
                              prefixIcon: const Icon(Icons.place_outlined),
                              suffixIcon: _isResolvingAddress
                                  ? const Padding(
                                      padding: EdgeInsets.all(12),
                                      child: SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Please enter the hazard location';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 52,
                          child: OutlinedButton.icon(
                            onPressed: _isLookingUpLocation
                                ? null
                                : _quickFillFromInsertedText,
                            icon: _isLookingUpLocation
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.travel_explore_rounded,
                                    size: 18),
                            label: const Text('Fill GPS'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _descriptionController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Hazard Description',
                        prefixIcon: Icon(Icons.description_outlined),
                        hintText:
                            'Describe road condition, blocked lanes, or safety warning...',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please provide a brief description';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Reporter: ${widget.viewModel.user.realName}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (_statusMessage != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _statusMessage!,
                        style: const TextStyle(
                          color: AppTheme.tealPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _error!,
                        style: const TextStyle(color: AppTheme.hazardRed),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _isSubmitting ? null : _submit,
                      icon: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.send_rounded),
                      label: Text(
                        _isSubmitting
                            ? 'Uploading Hazard...'
                            : 'Submit Hazard to Server',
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
