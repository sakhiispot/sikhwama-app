import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/group.dart';
import '../../services/api.dart';
import '../../util/format.dart';
import '../../util/ui.dart';

class OverviewTab extends StatelessWidget {
  const OverviewTab({super.key, required this.group, required this.uid});
  final Group group;
  final String uid;

  Future<void> _shareOut(BuildContext context) async {
    final result = await runWithProgress(context, () => Api.computeShareOut(group.id));
    if (result == null || !context.mounted) return;
    final shares = ((result['shares'] as List?) ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Year-end share-out preview'),
        content: SizedBox(
          width: 400,
          child: shares.isEmpty
              ? const Text('No confirmed contributions yet.')
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Balance to share: ${formatCents(asInt(result['balanceCents']))}'),
                    const Text('Each member gets a share in proportion to what they contributed '
                        '(interest earned on loans is shared too).'),
                    const Divider(),
                    Flexible(
                      child: ListView(
                        shrinkWrap: true,
                        children: shares
                            .map((s) => ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: Text('${s['name']}'),
                                  subtitle: Text('Contributed ${formatCents(asInt(s['contributedCents']))}'),
                                  trailing: Text(
                                    formatCents(asInt(s['shareCents'])),
                                    style: const TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ))
                            .toList(),
                      ),
                    ),
                  ],
                ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ledger = FirebaseFirestore.instance
        .collection('groups')
        .doc(group.id)
        .collection('ledger')
        .orderBy('createdAt', descending: true)
        .limit(30);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Group balance', style: theme.textTheme.labelLarge),
                Text(
                  formatCents(group.balanceCents),
                  style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text('Your role: ${roleLabel(group.roleOf(uid))}'),
                Text('Your total contributions: ${formatCents(group.contributedCents[uid] ?? 0)}'),
                Text('Monthly contribution: ${formatCents(group.contributionCents)}'),
                Text('Payouts need ${group.approvalsRequired} committee approval(s)'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.pie_chart_outline),
          label: const Text('Preview year-end share-out'),
          onPressed: () => _shareOut(context),
        ),
        const SizedBox(height: 24),
        Text('Activity log', style: theme.textTheme.titleMedium),
        Text(
          'Every money movement is recorded here and cannot be edited or deleted.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: ledger.snapshots(),
          builder: (context, snap) {
            if (snap.hasError) return Text('Could not load activity: ${snap.error}');
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final docs = snap.data!.docs;
            if (docs.isEmpty) {
              return const EmptyMessage(icon: Icons.receipt_long_outlined, text: 'No money has moved yet.');
            }
            return Column(
              children: docs.map((doc) {
                final e = doc.data();
                final incoming = e['direction'] == 'in';
                final amount = asInt(e['amountCents']);
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: incoming ? Colors.green.shade100 : Colors.red.shade100,
                    child: Icon(
                      incoming ? Icons.arrow_downward : Icons.arrow_upward,
                      color: incoming ? Colors.green.shade800 : Colors.red.shade800,
                    ),
                  ),
                  title: Text('${e['description'] ?? ''}'),
                  subtitle: Text(
                    '${formatDate(e['createdAt'])} · balance ${formatCents(asInt(e['balanceAfterCents']))}',
                  ),
                  trailing: Text(
                    '${incoming ? '+' : '−'}${formatCents(amount)}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: incoming ? Colors.green.shade800 : Colors.red.shade800,
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}
