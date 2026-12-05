import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/theme.dart';
import '../../models/facility.dart';
import '../../providers/catalog_providers.dart';
import '../../widgets/common.dart';

class FacilityScreen extends ConsumerWidget {
  const FacilityScreen({super.key, required this.token});

  final String token;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DsTokens ds = context.ds;
    final ThemeData theme = Theme.of(context);
    final AsyncValue<Facility> facility = ref.watch(facilityProvider(token));

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: const Text('Confirm location'),
      ),
      body: facility.when(
        loading: () => const _FacilitySkeleton(),
        error: (Object error, StackTrace stack) => _FacilityError(
          error: error,
          onRetry: () => ref.invalidate(facilityProvider(token)),
        ),
        data: (Facility data) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            children: <Widget>[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: ds.accentSoft,
                          borderRadius: BorderRadius.circular(ds.radiusFull),
                          border: Border.all(color: ds.accentBorder),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.qr_code_2_rounded,
                              size: 14,
                              color: ds.accentText,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Verified room label',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: ds.accentText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: ds.accentSoft,
                              borderRadius: BorderRadius.circular(ds.radiusLg),
                              border: Border.all(color: ds.accentBorder),
                            ),
                            child: Icon(
                              Icons.meeting_room_outlined,
                              color: ds.accentText,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  data.buildingAndRoom,
                                  style: theme.textTheme.headlineSmall?.copyWith(
                                    fontSize: 22,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  data.floor == null || data.floor!.isEmpty
                                      ? data.type
                                      : '${data.type} · Floor ${data.floor}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: ds.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Divider(height: 1, color: ds.borderDefault),
                      const SizedBox(height: 16),
                      _InfoRow(
                        icon: Icons.business_outlined,
                        label: 'Building',
                        value: data.buildingName,
                      ),
                      const SizedBox(height: 12),
                      _InfoRow(
                        icon: Icons.school_outlined,
                        label: 'University',
                        value: data.universityName,
                      ),
                      const SizedBox(height: 12),
                      _InfoRow(
                        icon: Icons.tag_rounded,
                        label: 'Facility code',
                        value: data.code,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => context.push(
                    '/report/new?token=${Uri.encodeComponent(token)}',
                  ),
                  icon: const Icon(Icons.add_alert_outlined),
                  label: const Text('Report a problem here'),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Choose a category, describe what is wrong, and attach up to 5 photos.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: ds.textSecondary,
                ),
              ),
              if (data.categories.isNotEmpty) ...<Widget>[
                const SizedBox(height: 24),
                SectionCard(
                  title: 'Common problems here',
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final Category category in data.categories)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: ds.surfaceSunken,
                            borderRadius: BorderRadius.circular(ds.radiusMd),
                            border: Border.all(color: ds.borderDefault),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.check_circle_outline_rounded,
                                size: 15,
                                color: ds.accentText,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                category.name,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: ds.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    final ThemeData theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 18, color: ds.textTertiary),
        const SizedBox(width: 10),
        SizedBox(
          width: 104,
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(color: ds.textSecondary),
          ),
        ),
        Expanded(
          child: Text(
            value.isEmpty ? '-' : value,
            style: theme.textTheme.bodySmall?.copyWith(
              color: ds.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _FacilityError extends StatelessWidget {
  const _FacilityError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final DsTokens ds = context.ds;
    final ThemeData theme = Theme.of(context);

    if (error is ApiException) {
      final ApiException apiError = error as ApiException;
      if (apiError.isNetwork) {
        return ApiErrorView(error: error, onRetry: onRetry);
      }

      final String title;
      final String message;
      if (apiError.isQrRevoked) {
        title = 'This code has been replaced';
        message =
            'The label on the door has changed. Scan the new label, or ask the maintenance office for help.';
      } else if (apiError.isQrNotFound) {
        title = 'Code not recognised';
        message =
            'This code is not valid. Scan the QR label on the door again.';
      } else if (apiError.isFacilityInactive) {
        title = 'Room not available';
        message = 'This room is not accepting reports right now.';
      } else if (apiError.isRateLimited) {
        title = 'Too many attempts';
        message = 'Wait a minute before trying this code again.';
      } else {
        title = 'Could not load this location';
        message = apiError.message;
      }

      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: ds.warningSoft,
                    borderRadius: BorderRadius.circular(ds.radiusXl),
                  ),
                  child: Icon(
                    Icons.qr_code_2_rounded,
                    size: 32,
                    color: ds.warning,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: ds.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => context.go('/scan'),
                  icon: const Icon(Icons.qr_code_scanner_rounded),
                  label: const Text('Scan again'),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: onRetry, child: const Text('Try again')),
              ],
            ),
          ),
        ),
      );
    }

    return ApiErrorView(error: error, onRetry: onRetry);
  }
}

class _FacilitySkeleton extends StatelessWidget {
  const _FacilitySkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        const Card(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SkeletonBox(width: 120, height: 22, radius: 999),
                SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    SkeletonBox(width: 56, height: 56, radius: 14),
                    SizedBox(width: 14),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SkeletonBox(width: 170, height: 20),
                        SizedBox(height: 8),
                        SkeletonBox(width: 110, height: 12),
                      ],
                    ),
                  ],
                ),
                SizedBox(height: 22),
                SkeletonBox(width: double.infinity, height: 1),
                SizedBox(height: 18),
                SkeletonBox(width: double.infinity, height: 14),
                SizedBox(height: 12),
                SkeletonBox(width: double.infinity, height: 14),
                SizedBox(height: 12),
                SkeletonBox(width: double.infinity, height: 14),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const SkeletonBox(width: double.infinity, height: 52, radius: 10),
      ],
    );
  }
}
