import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timeago/timeago.dart' as timeago;
import '../../app/theme.dart';
import '../../models/alert_sent.dart';
import '../../services/supabase_service.dart';

final alertsHistoryProvider = FutureProvider<List<AlertSent>>((ref) async {
  return SupabaseService.getAlertsHistory();
});

class AlertsScreen extends ConsumerStatefulWidget {
  const AlertsScreen({super.key});
  @override
  ConsumerState<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends ConsumerState<AlertsScreen> {
  late final _channel = SupabaseService.subscribeToAlerts(() {
    ref.invalidate(alertsHistoryProvider);
  });

  @override
  void dispose() {
    _channel.unsubscribe();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final alerts = ref.watch(alertsHistoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Alert History'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(alertsHistoryProvider),
          ),
        ],
      ),
      body: alerts.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppTheme.primary)),
        error: (e, _) => Center(child: Text(e.toString())),
        data: (list) {
          if (list.isEmpty) return _EmptyAlerts();
          return ListView.separated(
            padding: const EdgeInsets.only(bottom: 40),
            itemCount: list.length,
            separatorBuilder: (_, __) => Divider(
              height: 1,
              indent: 72,
              color: Theme.of(context).dividerColor.withOpacity(0.06),
            ),
            itemBuilder: (_, i) => _AlertTile(alert: list[i]),
          );
        },
      ),
    );
  }
}

class _AlertTile extends StatelessWidget {
  final AlertSent alert;
  const _AlertTile({required this.alert});

  @override
  Widget build(BuildContext context) {
    final isWa = alert.channel == 'whatsapp' || alert.channel == 'both';
    final isFailed = alert.status == 'failed';

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: isFailed
              ? AppTheme.danger.withOpacity(0.1)
              : AppTheme.primary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          isWa ? Icons.chat_rounded : Icons.notifications_rounded,
          size: 20,
          color: isFailed ? AppTheme.danger : AppTheme.primary,
        ),
      ),
      title: Row(
        children: [
          Text(
            alert.symbol,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.06),
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              alert.exchange,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.grey),
            ),
          ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 4),
          Text(
            alert.message,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                timeago.format(alert.sentAt),
                style: const TextStyle(fontSize: 11, color: Colors.grey),
              ),
              const SizedBox(width: 8),
              if (isFailed)
                const Text('Failed', style: TextStyle(fontSize: 11, color: AppTheme.danger, fontWeight: FontWeight.w600))
              else
                Row(
                  children: [
                    Icon(
                      isWa ? Icons.check_circle_rounded : Icons.notifications_active_rounded,
                      size: 12,
                      color: AppTheme.success,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      isWa ? 'WhatsApp sent' : 'Push sent',
                      style: const TextStyle(fontSize: 11, color: AppTheme.success, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
      isThreeLine: true,
    );
  }
}

class _EmptyAlerts extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80, height: 80,
              decoration: BoxDecoration(
                color: AppTheme.primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(Icons.notifications_none_rounded, size: 36, color: AppTheme.primary),
            ),
            const SizedBox(height: 20),
            const Text('No alerts yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(
              'When your alert rules trigger,\nyou\'ll see them here.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}