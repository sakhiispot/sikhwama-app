import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/group.dart';
import '../services/api.dart';
import '../services/notifications.dart';
import '../util/format.dart';
import '../util/ui.dart';
import '../widgets/announcements_banner.dart';
import 'group_screen.dart';

class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key});

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  @override
  void initState() {
    super.initState();
    NotificationService.init();
  }

  void _open(String groupId) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => GroupScreen(groupId: groupId)));
  }

  Future<void> _create() async {
    final created = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => const _CreateGroupDialog(),
    );
    if (created == null || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Stokvel created'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Share this invite code with your members:'),
            const SizedBox(height: 12),
            SelectableText(
              '${created['inviteCode']}',
              style: Theme.of(ctx).textTheme.headlineMedium?.copyWith(letterSpacing: 4),
            ),
          ],
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))],
      ),
    );
    if (mounted) _open('${created['groupId']}');
  }

  Future<void> _join() async {
    final groupId = await showDialog<String>(context: context, builder: (_) => const _JoinGroupDialog());
    if (groupId != null && mounted) _open(groupId);
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser!;
    final query = FirebaseFirestore.instance.collection('groups').where('memberIds', arrayContains: user.uid);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My stokvels'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              NotificationService.reset();
              await FirebaseAuth.instance.signOut();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          const AnnouncementsBanner(),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: query.snapshots(),
                      builder: (context, snap) {
                        if (snap.hasError) return Center(child: Text('Could not load groups: ${snap.error}'));
                        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                        final groups = snap.data!.docs.map(Group.fromDoc).toList()
                          ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
                        if (groups.isEmpty) {
                          return const Center(
                            child: EmptyMessage(
                              icon: Icons.groups_outlined,
                              text: 'You are not in a stokvel yet.\nCreate one, or join with an invite code.',
                            ),
                          );
                        }
                        return ListView.separated(
                          padding: const EdgeInsets.only(bottom: 140),
                          itemCount: groups.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, i) {
                            final g = groups[i];
                            return ListTile(
                              leading: CircleAvatar(child: Text(g.name.isEmpty ? '?' : g.name[0].toUpperCase())),
                              title: Text(g.name),
                              subtitle: Text('${roleLabel(g.roleOf(user.uid))} · ${g.memberIds.length} members'),
                              trailing: Text(formatCents(g.balanceCents), style: Theme.of(context).textTheme.titleMedium),
                              onTap: () => _open(g.id),
                            );
                          },
                        );
                      },
            ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.extended(
            heroTag: 'join',
            onPressed: _join,
            icon: const Icon(Icons.group_add_outlined),
            label: const Text('Join'),
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            heroTag: 'create',
            onPressed: _create,
            icon: const Icon(Icons.add),
            label: const Text('New stokvel'),
          ),
        ],
      ),
    );
  }
}

class _CreateGroupDialog extends StatefulWidget {
  const _CreateGroupDialog();

  @override
  State<_CreateGroupDialog> createState() => _CreateGroupDialogState();
}

class _CreateGroupDialogState extends State<_CreateGroupDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _amount = TextEditingController(text: '500');
  int _approvals = 2;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await Api.createGroup(
        name: _name.text.trim(),
        contributionAmount: parseAmount(_amount.text)!,
        approvalsRequired: _approvals,
      );
      if (mounted) Navigator.pop(context, result);
    } catch (e) {
      setState(() {
        _busy = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New stokvel'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Group name'),
              textCapitalization: TextCapitalization.words,
              validator: (v) => (v == null || v.trim().length < 3) ? 'At least 3 characters' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _amount,
              decoration: const InputDecoration(labelText: 'Monthly contribution', prefixText: 'E '),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              validator: (v) => parseAmount(v ?? '') == null ? 'Enter an amount' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              value: _approvals,
              decoration: const InputDecoration(labelText: 'Approvals needed for payouts'),
              items: [1, 2, 3]
                  .map((n) => DropdownMenuItem(value: n, child: Text('$n committee member${n > 1 ? 's' : ''}')))
                  .toList(),
              onChanged: (v) => setState(() => _approvals = v ?? 2),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'Creating…' : 'Create')),
      ],
    );
  }
}

class _JoinGroupDialog extends StatefulWidget {
  const _JoinGroupDialog();

  @override
  State<_JoinGroupDialog> createState() => _JoinGroupDialogState();
}

class _JoinGroupDialogState extends State<_JoinGroupDialog> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _code.text.trim().toUpperCase();
    if (code.length != 6) {
      setState(() => _error = 'The invite code has 6 characters.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await Api.joinGroup(code);
      if (mounted) Navigator.pop(context, '${result['groupId']}');
    } catch (e) {
      setState(() {
        _busy = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Join a stokvel'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _code,
            decoration: const InputDecoration(labelText: 'Invite code', hintText: 'e.g. K7PQ2M'),
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ],
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _busy ? null : _submit, child: Text(_busy ? 'Joining…' : 'Join')),
      ],
    );
  }
}
