import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/group.dart';
import '../../services/api.dart';
import '../../util/format.dart';
import '../../util/ui.dart';

class ContributionsTab extends StatelessWidget {
  const ContributionsTab({super.key, required this.group, required this.uid});
  final Group group;
  final String uid;

  Future<void> _review(
    BuildContext context,
    String contributionId,
    Map<String, dynamic> c,
    bool accept,
  ) async {
    final ok = await confirmDialog(
      context,
      title: accept ? 'Confirm payment?' : 'Reject payment?',
      message: accept
          ? 'Only confirm if you have received ${formatCents(asInt(c['amountCents']))} from ${c['memberName']}. '
                'This adds it to the group balance and cannot be undone.'
          : 'Reject this ${kindLabel('${c['kind']}').toLowerCase()} from ${c['memberName']}?',
      confirmLabel: accept ? 'Confirm' : 'Reject',
    );
    if (!ok || !context.mounted) return;
    await runWithProgress(
      context,
      () => Api.confirmContribution(group.id, contributionId, accept),
      success: accept ? 'Payment confirmed' : 'Payment rejected',
    );
  }

  /// Proof photos are stored (compressed) in groups/{id}/proofs/{contributionId}.
  void _showProof(BuildContext context, String contributionId) {
    final future = FirebaseFirestore.instance
        .collection('groups')
        .doc(group.id)
        .collection('proofs')
        .doc(contributionId)
        .get();
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                future: future,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('Could not load photo: ${snap.error}'),
                    );
                  }
                  if (!snap.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(),
                    );
                  }
                  final data = snap.data!.data()?['data'];
                  if (data is! String) {
                    return const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Photo not found.'),
                    );
                  }
                  return InteractiveViewer(
                    child: Image.memory(base64Decode(data)),
                  );
                },
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = FirebaseFirestore.instance
        .collection('groups')
        .doc(group.id)
        .collection('contributions')
        .orderBy('createdAt', descending: true)
        .limit(100);

    return Scaffold(
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snap) {
          if (snap.hasError)
            return Center(
              child: Text('Could not load contributions: ${snap.error}'),
            );
          if (!snap.hasData)
            return const Center(child: CircularProgressIndicator());
          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return const Center(
              child: EmptyMessage(
                icon: Icons.payments_outlined,
                text:
                    'No contributions yet.\nTap "Record payment" after you pay.',
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.only(bottom: 96),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final doc = docs[i];
              final c = doc.data();
              final status = '${c['status']}';
              final canReview =
                  status == 'pending' &&
                  group.canConfirm(uid) &&
                  c['memberId'] != uid;
              final hasProof = c['hasProof'] == true;
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${c['memberName']}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        Text(
                          formatCents(asInt(c['amountCents'])),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        StatusChip(status),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${kindLabel('${c['kind']}')} · ${c['period']} · ${formatDate(c['createdAt'])}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                    if (hasProof || canReview)
                      Wrap(
                        spacing: 8,
                        children: [
                          if (hasProof)
                            TextButton.icon(
                              icon: const Icon(Icons.image_outlined),
                              label: const Text('Proof'),
                              onPressed: () => _showProof(context, doc.id),
                            ),
                          if (canReview) ...[
                            FilledButton.tonal(
                              onPressed: () =>
                                  _review(context, doc.id, c, true),
                              child: const Text('Confirm'),
                            ),
                            OutlinedButton(
                              onPressed: () =>
                                  _review(context, doc.id, c, false),
                              child: const Text('Reject'),
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'record',
        icon: const Icon(Icons.add),
        label: const Text('Record payment'),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => _RecordContributionSheet(group: group, uid: uid),
        ),
      ),
    );
  }
}

class _RecordContributionSheet extends StatefulWidget {
  const _RecordContributionSheet({required this.group, required this.uid});
  final Group group;
  final String uid;

  @override
  State<_RecordContributionSheet> createState() =>
      _RecordContributionSheetState();
}

class _RecordContributionSheetState extends State<_RecordContributionSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  final _period = TextEditingController(text: currentPeriod());
  String _kind = 'contribution';
  String? _loanId;
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _myLoans = [];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(
      text: (widget.group.contributionCents / 100).toStringAsFixed(2),
    );
    _loadLoans();
  }

  @override
  void dispose() {
    _amount.dispose();
    _period.dispose();
    super.dispose();
  }

  Future<void> _loadLoans() async {
    final snap = await FirebaseFirestore.instance
        .collection('groups')
        .doc(widget.group.id)
        .collection('requests')
        .where('beneficiaryId', isEqualTo: widget.uid)
        .get();
    if (!mounted) return;
    setState(() {
      _myLoans = snap.docs.where((d) {
        final r = d.data();
        return r['type'] == 'loan' &&
            r['status'] == 'approved' &&
            r['loanStatus'] != 'repaid';
      }).toList();
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_kind == 'loan_repayment' && _loanId == null) {
      setState(() => _error = 'Choose the loan you are repaying.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.recordContribution(
        groupId: widget.group.id,
        amount: parseAmount(_amount.text)!,
        period: _period.text.trim(),
        kind: _kind,
        loanId: _kind == 'loan_repayment' ? _loanId : null,
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Payment recorded. The treasurer will confirm it.'),
        ),
      );
    } catch (e) {
      setState(() {
        _busy = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Record a payment',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              SegmentedButton<String>(
                segments: [
                  const ButtonSegment(
                    value: 'contribution',
                    label: Text('Contribution'),
                  ),
                  ButtonSegment(
                    value: 'loan_repayment',
                    label: const Text('Loan repayment'),
                    enabled: _myLoans.isNotEmpty,
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: (s) => setState(() => _kind = s.first),
              ),
              const SizedBox(height: 12),
              if (_kind == 'loan_repayment')
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DropdownButtonFormField<String>(
                    value: _loanId,
                    decoration: const InputDecoration(labelText: 'Loan'),
                    items: _myLoans.map((d) {
                      final r = d.data();
                      final left =
                          asInt(r['totalDueCents']) - asInt(r['repaidCents']);
                      return DropdownMenuItem(
                        value: d.id,
                        child: Text(
                          '${formatCents(asInt(r['amountCents']))} loan · ${formatCents(left)} left',
                        ),
                      );
                    }).toList(),
                    onChanged: (v) => setState(() => _loanId = v),
                  ),
                ),
              TextFormField(
                controller: _amount,
                decoration: const InputDecoration(
                  labelText: 'Amount paid',
                  prefixText: 'E ',
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                validator: (v) =>
                    parseAmount(v ?? '') == null ? 'Enter an amount' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _period,
                decoration: const InputDecoration(
                  labelText: 'For month (YYYY-MM)',
                ),
                validator: (v) =>
                    RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(v?.trim() ?? '')
                    ? null
                    : 'Use the format 2026-12',
              ),
              const SizedBox(height: 12),
              Text(
                'Keep your bank or MoMo slip – the treasurer will check it before confirming.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(_busy ? 'Saving…' : 'Submit for confirmation'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
