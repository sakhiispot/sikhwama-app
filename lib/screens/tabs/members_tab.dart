import 'package:flutter/material.dart';

import '../../models/group.dart';
import '../../services/api.dart';
import '../../util/format.dart';
import '../../util/ui.dart';
import '../group_screen.dart';

class MembersTab extends StatelessWidget {
  const MembersTab({super.key, required this.group, required this.uid});
  final Group group;
  final String uid;

  Future<void> _changeRole(BuildContext context, String memberId, String role) async {
    final name = group.nameOf(memberId);
    final handover = role == 'chair';
    final ok = await confirmDialog(
      context,
      title: 'Change role',
      message: handover
          ? 'Make $name the chairperson? You will become an ordinary member.'
          : 'Make $name the ${roleLabel(role).toLowerCase()}?',
    );
    if (!ok || !context.mounted) return;
    await runWithProgress(context, () => Api.setRole(group.id, memberId, role), success: 'Role updated');
  }

  @override
  Widget build(BuildContext context) {
    const order = {'chair': 0, 'treasurer': 1, 'secretary': 2, 'member': 3};
    final members = [...group.memberIds]
      ..sort((a, b) {
        final byRole = (order[group.roleOf(a)] ?? 9).compareTo(order[group.roleOf(b)] ?? 9);
        return byRole != 0 ? byRole : group.nameOf(a).compareTo(group.nameOf(b));
      });
    final iAmChair = group.isChair(uid);

    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        ListTile(
          leading: const Icon(Icons.vpn_key_outlined),
          title: Text('Invite code: ${group.inviteCode}'),
          subtitle: Text('${members.length} members'),
          trailing: TextButton(onPressed: () => showInviteCode(context, group), child: const Text('Share')),
        ),
        const Divider(),
        ...members.map((id) {
          final role = group.roleOf(id);
          return ListTile(
            leading: CircleAvatar(child: Text(group.nameOf(id).isEmpty ? '?' : group.nameOf(id)[0].toUpperCase())),
            title: Text(id == uid ? '${group.nameOf(id)} (you)' : group.nameOf(id)),
            subtitle: Text('${roleLabel(role)} · contributed ${formatCents(group.contributedCents[id] ?? 0)}'),
            trailing: iAmChair && id != uid
                ? PopupMenuButton<String>(
                    tooltip: 'Change role',
                    onSelected: (r) => _changeRole(context, id, r),
                    itemBuilder: (_) => allRoles
                        .where((r) => r != role)
                        .map((r) => PopupMenuItem(value: r, child: Text('Make ${roleLabel(r).toLowerCase()}')))
                        .toList(),
                  )
                : null,
          );
        }),
        const Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'The chairperson, treasurer and secretary form the committee. '
            'The treasurer or chairperson confirms payments, and money only leaves '
            'the group when enough other committee members approve.',
          ),
        ),
      ],
    );
  }
}
