import 'package:flutter/material.dart';

import '../../widgets/common.dart';

class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Alerts')),
      body: const EmptyState(
        icon: Icons.notifications_none_rounded,
        title: 'No alerts yet',
        message:
            'Updates about your reports will appear here. In-app notifications are coming in a later release.',
      ),
    );
  }
}
