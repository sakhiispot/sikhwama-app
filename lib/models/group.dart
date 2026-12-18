import 'package:cloud_firestore/cloud_firestore.dart';

const committeeRoles = ['chair', 'treasurer', 'secretary'];
const confirmerRoles = ['chair', 'treasurer'];
const allRoles = ['chair', 'treasurer', 'secretary', 'member'];

String roleLabel(String role) {
  switch (role) {
    case 'chair':
      return 'Chairperson';
    case 'treasurer':
      return 'Treasurer';
    case 'secretary':
      return 'Secretary';
    default:
      return 'Member';
  }
}

int asInt(dynamic value) => value is num ? value.toInt() : 0;

Map<String, String> _stringMap(dynamic value) {
  if (value is! Map) return {};
  return value.map<String, String>((k, v) => MapEntry(k.toString(), v.toString()));
}

Map<String, int> _intMap(dynamic value) {
  if (value is! Map) return {};
  return value.map<String, int>((k, v) => MapEntry(k.toString(), asInt(v)));
}

/// A stokvel group, read from groups/{id}. Money values are in cents.
class Group {
  Group({
    required this.id,
    required this.name,
    required this.inviteCode,
    required this.contributionCents,
    required this.approvalsRequired,
    required this.balanceCents,
    required this.memberIds,
    required this.roles,
    required this.memberNames,
    required this.contributedCents,
  });

  final String id;
  final String name;
  final String inviteCode;
  final int contributionCents;
  final int approvalsRequired;
  final int balanceCents;
  final List<String> memberIds;
  final Map<String, String> roles;
  final Map<String, String> memberNames;
  final Map<String, int> contributedCents;

  factory Group.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? <String, dynamic>{};
    return Group(
      id: doc.id,
      name: (d['name'] as String?) ?? 'Stokvel',
      inviteCode: (d['inviteCode'] as String?) ?? '',
      contributionCents: asInt(d['contributionCents']),
      approvalsRequired: asInt(d['approvalsRequired']),
      balanceCents: asInt(d['balanceCents']),
      memberIds: List<String>.from((d['memberIds'] as List?) ?? const []),
      roles: _stringMap(d['roles']),
      memberNames: _stringMap(d['memberNames']),
      contributedCents: _intMap(d['contributedCents']),
    );
  }

  String roleOf(String uid) => roles[uid] ?? 'member';
  String nameOf(String uid) => memberNames[uid] ?? 'Member';
  bool isCommittee(String uid) => committeeRoles.contains(roles[uid]);
  bool canConfirm(String uid) => confirmerRoles.contains(roles[uid]);
  bool isChair(String uid) => roles[uid] == 'chair';
}
