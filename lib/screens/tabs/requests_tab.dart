import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/group.dart';
import '../../services/api.dart';
import '../../util/format.dart';
import '../../util/ui.dart';

/// Payouts, loans and withdrawals. Money only leaves the group after
/// enough OTHER committee members approve.
class RequestsTab extends StatelessWidget {
  const RequestsTab({super.key, required this.group, required this.uid});
  final Group group;
  final String uid;

  Future<void> _vote(BuildContext context, String requestId, Map<String, dynamic> r, bool approve) async {
    final what = '${requestTypeLabel('${r['type']}').toLowerCase()} of '
        '${formatCents(asInt(r['amountCents']))} to ${r['beneficiaryName']}';
    final ok = await confirmDialog(
      context,
      title: approve ? 'Approve?' : 'Reject?',
      message: approve ? 'Approve the $what?' : 'Reject the $what? One rejection cancels the request.',
      confirmLabel: approve ? 'Approve' : 'Reject',
    );
    if (!ok || !context.mounted) return;
    await runWithProgress(
      context,
      () => Api.approveRequest(group.id, requestId, approve),
      success: approve ? 'Your approval was recorded' : 'Request rejected',
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = FirebaseFirestore.instance
        .collection('groups')
        .doc(group.id)
        .collection('requests')
        .orderBy('createdAt', descending: true)
        .limit(100);

    return Scaffold(
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: query.snapshots(),
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Could not load requests: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return const Center(
              child: EmptyMessage(
                icon: Icons.how_to_vote_outlined,
                text: 'No payout, loan or withdrawal requests yet.',
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final doc = docs[i];
              final r = doc.data();
              final status = '${r['status']}';
              final approvals = List<String>.from((r['approvals'] as List?) ?? const []);
              final required = asInt(r['approvalsRequired']);
              final canVote = status == 'pending' &&
                  group.isCommittee(uid) &&
                  r['createdBy'] != uid &&
                  r['beneficiaryId'] != uid &&
                  !approvals.contains(uid);
              final isLoan = r['type'] == 'loan';
              final loanStatus = r['loanStatus'] as String?;

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${requestTypeLabel('${r['type']}')} to ${r['beneficiaryName']}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          Text(
                            formatCents(asInt(r['amountCents'])),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text('${r['reason']}'),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          StatusChip(loanStatus == 'repaid' ? 'repaid' : status),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              status == 'pending'
                                  ? '${approvals.length} of $required approvals · by ${r['createdByName']}'
                                  : 'Requested by ${r['createdByName']} · ${formatDate(r['createdAt'])}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                      if (isLoan) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Interest ${r['interestRate']}% · total due ${formatCents(asInt(r['totalDueCents']))}'
                          '${status == 'approved' ? ' · repaid ${formatCents(asInt(r['repaidCents']))}' : ''}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                      if (canVote) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            FilledButton.tonal(
                              onPressed: () => _vote(context, doc.id, r, true),
                              child: const Text('Approve'),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: () => _vote(context, doc.id, r, false),
                              child: const Text('Reject'),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: group.isCommittee(uid)
          ? FloatingActionButton.extended(
              heroTag: 'request',
              icon: const Icon(Icons.add),
              label: const Text('New request'),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => _CreateRequestSheet(group: group),
              ),
            )
          : null,
    );
  }
}

class _CreateRequestSheet extends StatefulWidget {
  const _CreateRequestSheet({required this.group});
  final Group group;

  @override
  State<_CreateRequestSheet> createState() => _CreateRequestSheetState();
}

class _CreateRequestSheetState extends State<_CreateRequestSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  final _interest = TextEditingController(text: '10');
  String _type = 'payout';
  String? _beneficiaryId;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    _interest.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.createRequest(
        groupId: widget.group.id,
        type: _type,
        amount: parseAmount(_amount.text)!,
        beneficiaryId: _beneficiaryId!,
        reason: _reason.text.trim(),
        interestRate: _type == 'loan' ? double.tryParse(_interest.text.trim()) ?? 0 : null,
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(const SnackBar(content: Text('Request sent to the committee for approval.')));
    } catch (e) {
      setState(() {
        _busy = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final members = [...widget.group.memberIds]
      ..sort((a, b) => widget.group.nameOf(a).compareTo(widget.group.nameOf(b)));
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
              Text('New request', style: Theme.of(context).textTheme.titleLarge),
              Text(
                'Available: ${formatCents(widget.group.balanceCents)} · '
                'needs ${widget.group.approvalsRequired} other committee approval(s)',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'payout', label: Text('Payout')),
                  ButtonSegment(value: 'loan', label: Text('Loan')),
                  ButtonSegment(value: 'withdrawal', label: Text('Withdrawal')),
                ],
                selected: {_type},
                onSelectionChanged: (s) => setState(() => _type = s.first),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _beneficiaryId,
                decoration: const InputDecoration(labelText: 'Pay to'),
                items: members
                    .map((id) => DropdownMenuItem(value: id, child: Text(widget.group.nameOf(id))))
                    .toList(),
                onChanged: (v) => setState(() => _beneficiaryId = v),
                validator: (v) => v == null ? 'Choose a member' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _amount,
                decoration: const InputDecoration(labelText: 'Amount', prefixText: 'E '),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) => parseAmount(v ?? '') == null ? 'Enter an amount' : null,
              ),
              if (_type == 'loan') ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _interest,
                  decoration: const InputDecoration(labelText: 'Interest rate', suffixText: '%'),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) {
                    final n = double.tryParse(v?.trim() ?? '');
                    return (n == null || n < 0 || n > 50) ? 'Between 0 and 50' : null;
                  },
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _reason,
                decoration: const InputDecoration(labelText: 'Reason', hintText: 'e.g. December payout'),
                maxLength: 200,
                validator: (v) => (v == null || v.trim().length < 3) ? 'Give a short reason' : null,
              ),
              if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(_busy ? 'Sending…' : 'Send for approval'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
