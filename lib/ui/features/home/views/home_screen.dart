import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/app_theme.dart';
import '../view_models/dashboard_view_model.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.viewModel,
    required this.onOpenMap,
    required this.onOpenNews,
    required this.onReportHazard,
  });

  final DashboardViewModel viewModel;
  final VoidCallback onOpenMap;
  final VoidCallback onOpenNews;
  final VoidCallback onReportHazard;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final location = viewModel.currentLocation;
        final timeFmt = DateFormat('dd MMM yyyy, HH:mm:ss');

        return RefreshIndicator(
          onRefresh: () async {
            await Future.wait([
              viewModel.refreshLocationAndSync(),
              viewModel.downloadHazards(),
              viewModel.loadNews(),
            ]);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _GreetingBanner(
                realName: viewModel.user.realName,
                email: viewModel.user.email,
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.tealPrimary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.my_location_rounded,
                              color: AppTheme.tealPrimary,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Current Location & GPS Telemetry',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Automatically transmits position to remote server',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: viewModel.autoSyncEnabled,
                            onChanged: viewModel.setAutoSync,
                          ),
                        ],
                      ),
                      const Divider(height: 24),
                      if (viewModel.isLocating && location == null)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                              SizedBox(width: 12),
                              Text('Acquiring GPS fix...'),
                            ],
                          ),
                        )
                      else if (viewModel.locationError != null && location == null)
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.amberAccent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            viewModel.locationError!,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        )
                      else if (location != null) ...[
                        _InfoRow(
                          icon: Icons.place_outlined,
                          label: 'Location',
                          value: location.locationName,
                        ),
                        const SizedBox(height: 8),
                        _InfoRow(
                          icon: Icons.explore_outlined,
                          label: 'GPS Coordinates',
                          value: location.formattedCoordinates,
                          isMonospace: true,
                        ),
                        const SizedBox(height: 8),
                        _InfoRow(
                          icon: Icons.cloud_done_outlined,
                          label: 'Server Sync',
                          value: viewModel.lastSyncedAt != null
                              ? 'Synced ${timeFmt.format(viewModel.lastSyncedAt!)} (${viewModel.syncCount}x)'
                              : (viewModel.isSyncingPosition
                                  ? 'Sending coordinates...'
                                  : 'Pending sync'),
                        ),
                      ],
                      if (viewModel.syncError != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Server sync error: ${viewModel.syncError}',
                          style: const TextStyle(
                            color: AppTheme.hazardRed,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: viewModel.isLocating
                                  ? null
                                  : viewModel.refreshLocationAndSync,
                              icon: const Icon(Icons.gps_fixed_rounded, size: 18),
                              label: const Text('Detect & Send GPS'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: onReportHazard,
                              icon: const Icon(Icons.add_alert_rounded, size: 18),
                              label: const Text('Report Hazard'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _SummaryStatCard(
                      icon: Icons.warning_amber_rounded,
                      color: AppTheme.amberAccent,
                      title: 'Known Hazards',
                      value: '${viewModel.hazards.length}',
                      subtitle: 'Markers from server',
                      onTap: onOpenMap,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _SummaryStatCard(
                      icon: Icons.newspaper_rounded,
                      color: AppTheme.skyInfo,
                      title: 'Latest News',
                      value: '${viewModel.news.length}',
                      subtitle: 'Active advisories',
                      onTap: onOpenNews,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Latest Advisories',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  TextButton(
                    onPressed: onOpenNews,
                    child: const Text('View All'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (viewModel.news.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No news advisories downloaded yet.'),
                  ),
                )
              else
                ...viewModel.news.take(2).map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: ListTile(
                            onTap: onOpenNews,
                            leading: CircleAvatar(
                              backgroundColor:
                                  AppTheme.skyInfo.withValues(alpha: 0.14),
                              child: const Icon(
                                Icons.campaign_rounded,
                                color: AppTheme.skyInfo,
                              ),
                            ),
                            title: Text(
                              item.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(
                              item.summary,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ),
            ],
          ),
        );
      },
    );
  }
}

class _GreetingBanner extends StatelessWidget {
  const _GreetingBanner({
    required this.realName,
    required this.email,
  });

  final String realName;
  final String email;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.navySlate, Color(0xFF134E4A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              email.isNotEmpty ? '$email • Active Commuter' : 'Active Commuter',
              style: const TextStyle(
                color: Color(0xFF99F6E4),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Welcome, $realName!',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Stay alert with live crowdsourced hazards and real-time route advisories.',
            style: TextStyle(
              color: Color(0xFFCBD5E1),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.isMonospace = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool isMonospace;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: const Color(0xFF64748B)),
        const SizedBox(width: 8),
        SizedBox(
          width: 112,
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
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              fontFamily: isMonospace ? 'monospace' : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _SummaryStatCard extends StatelessWidget {
  const _SummaryStatCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String value;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 24),
              const SizedBox(height: 8),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
