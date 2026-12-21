import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/l10n/l10n.dart';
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
    final AppStrings l10n = ref.watch(stringsProvider);
    final AsyncValue<Facility> facility = ref.watch(facilityProvider(token));

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: l10n.back,
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: Text(l10n.confirmLocationTitle),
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
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: <Color>[ds.heroEnd, ds.heroStart]),
                          borderRadius: BorderRadius.circular(ds.radiusLg),
                        ),
                        child: Row(
                          children: <Widget>[
                            Container(width: 48, height: 48, decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.qr_code_2_rounded, color: Colors.white)),
                            const SizedBox(width: 12),
                            Expanded(child: Text(l10n.confirmLocationTitle, style: theme.textTheme.titleMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700))),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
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
                              l10n.verifiedRoomLabel,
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
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(fontSize: 22),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  data.floor == null || data.floor!.isEmpty
                                      ? l10n.locationType(data.type)
                                      : l10n.facilitySubtitleWithFloor(
                                          l10n.locationType(data.type),
                                          data.floor!,
                                        ),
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
                        label: l10n.buildingLabel,
                        value: data.buildingName,
                      ),
                      const SizedBox(height: 12),
                      _InfoRow(
                        icon: Icons.school_outlined,
                        label: l10n.universityTitle,
                        value: data.universityName,
                      ),
                      const SizedBox(height: 12),
                      _InfoRow(
                        icon: Icons.tag_rounded,
                        label: l10n.facilityCodeLabel,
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
                  label: Text(l10n.reportProblemHere),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                l10n.facilityActionHint,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: ds.textSecondary,
                ),
              ),
              if (data.categories.isNotEmpty) ...<Widget>[
                const SizedBox(height: 24),
                SectionCard(
                  title: l10n.commonProblemsHere,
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
                                l10n.categoryNameFor(category.name),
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

class _FacilityError extends ConsumerWidget {
  const _FacilityError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DsTokens ds = context.ds;
    final ThemeData theme = Theme.of(context);
    final AppStrings l10n = ref.watch(stringsProvider);

    if (error is ApiException) {
      final ApiException apiError = error as ApiException;
      if (apiError.isNetwork) {
        return ApiErrorView(error: error, onRetry: onRetry);
      }

      final String title;
      final String message;
      if (apiError.isQrRevoked) {
        title = l10n.codeReplacedTitle;
        message = l10n.codeReplacedMsg;
      } else if (apiError.isQrNotFound) {
        title = l10n.codeNotRecognisedTitle;
        message = l10n.facilityCodeInvalidMsg;
      } else if (apiError.isFacilityInactive) {
        title = l10n.roomNotAvailableTitle;
        message = l10n.roomNotAcceptingReportsMsg;
      } else if (apiError.isRateLimited) {
        title = l10n.tooManyAttemptsTitle;
        message = l10n.facilityRateLimitMsg;
      } else {
        title = l10n.couldNotLoadLocation;
        message = l10n.apiMessage(apiError);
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
                  label: Text(l10n.scanAgain),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: onRetry, child: Text(l10n.tryAgain)),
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
