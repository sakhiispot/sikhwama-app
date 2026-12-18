import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/group.dart';
import '../util/ui.dart';
import 'tabs/contributions_tab.dart';
import 'tabs/members_tab.dart';
import 'tabs/overview_tab.dart';
import 'tabs/requests_tab.dart';

void showInviteCode(BuildContext context, Group group) {
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Invite members'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Members join ${group.name} with this code:'),
          const SizedBox(height: 12),
          SelectableText(
            group.inviteCode,
            style: Theme.of(ctx).textTheme.headlineMedium?.copyWith(letterSpacing: 4),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: group.inviteCode));
            Navigator.pop(ctx);
            showMessage(context, 'Invite code copied');
          },
          child: const Text('Copy'),
        ),
        FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done')),
      ],
    ),
  );
}

class GroupScreen extends StatelessWidget {
  const GroupScreen({super.key, required this.groupId});
  final String groupId;

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('groups').doc(groupId).snapshots(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(appBar: AppBar(), body: Center(child: Text('Could not load group: ${snap.error}')));
        }
        if (!snap.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        if (!snap.data!.exists) {
          return Scaffold(appBar: AppBar(), body: const Center(child: Text('Group not found.')));
        }
        final group = Group.fromDoc(snap.data!);
        return DefaultTabController(
          length: 4,
          child: Scaffold(
            appBar: AppBar(
              title: Text(group.name),
              actions: [
                IconButton(
                  tooltip: 'Invite code',
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () => showInviteCode(context, group),
                ),
              ],
              bottom: const TabBar(
                isScrollable: true,
                tabs: [
                  Tab(text: 'Overview'),
                  Tab(text: 'Contributions'),
                  Tab(text: 'Requests'),
                  Tab(text: 'Members'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                OverviewTab(group: group, uid: uid),
                ContributionsTab(group: group, uid: uid),
                RequestsTab(group: group, uid: uid),
                MembersTab(group: group, uid: uid),
              ],
            ),
          ),
        );
      },
    );
  }
}
