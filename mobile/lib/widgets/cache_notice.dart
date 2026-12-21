import 'package:flutter/material.dart';

import '../core/l10n/l10n.dart';
import '../core/utils/formatters.dart';
import 'common.dart';

class CacheNotice extends StatelessWidget {
  const CacheNotice({
    super.key,
    required this.savedAt,
    required this.refreshing,
    required this.onRetry,
  });
  final DateTime savedAt;
  final bool refreshing;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: L10nConsumer(
      builder: (context, l) => InlineMessage(
        message: l.savedDashboard(
          formatDateTime(savedAt, l10n: l),
          refreshing: refreshing,
        ),
        icon: refreshing ? Icons.sync_rounded : Icons.wifi_off_rounded,
        tone: refreshing ? InlineTone.info : InlineTone.warning,
        actionLabel: refreshing ? null : l.retry,
        onAction: refreshing ? null : onRetry,
      ),
    ),
  );
}
