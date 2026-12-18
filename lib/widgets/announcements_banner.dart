import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Shows the maintenance notice and announcements that admins publish from
/// the JavaScript admin dashboard. Updates live, no app restart needed.
class AnnouncementsBanner extends StatelessWidget {
  const AnnouncementsBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: db.collection('config').doc('app').snapshots(),
          builder: (context, snap) {
            final cfg = snap.data?.data();
            if (cfg == null || cfg['maintenance'] != true) return const SizedBox.shrink();
            final msg = (cfg['maintenanceMessage'] as String?)?.trim();
            return _Banner(
              color: Colors.orange.shade100,
              icon: Icons.build_circle_outlined,
              title: 'Maintenance',
              text: (msg == null || msg.isEmpty) ? 'Some features may be unavailable for a short while.' : msg,
            );
          },
        ),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: db.collection('announcements').where('active', isEqualTo: true).snapshots(),
          builder: (context, snap) {
            final docs = snap.data?.docs ?? [];
            return Column(
              children: docs
                  .map((d) => _Banner(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        icon: Icons.campaign_outlined,
                        title: '${d.data()['title'] ?? 'Announcement'}',
                        text: '${d.data()['message'] ?? ''}',
                      ))
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.color, required this.icon, required this.title, required this.text});
  final Color color;
  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(text),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
