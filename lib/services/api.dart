import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../config.dart';

class ApiException implements Exception {
  ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Calls the JavaScript backend (backend/ folder, hosted on Vercel).
/// Every request carries the user's Firebase sign-in token, which the
/// backend checks before doing anything.
class Api {
  Api._();

  static Future<Map<String, dynamic>> _call(String name, Map<String, dynamic> data) async {
    if (backendUrl.contains('YOUR-VERCEL-PROJECT')) {
      throw ApiException('The backend address is not set yet. Put your Vercel URL in lib/config.dart.');
    }
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw ApiException('Please sign in first.');
    final token = await user.getIdToken();

    final http.Response response;
    try {
      response = await http
          .post(
            Uri.parse('$backendUrl/api/$name'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode(data),
          )
          .timeout(const Duration(seconds: 30));
    } catch (_) {
      throw ApiException('Could not reach the server. Check your internet connection and try again.');
    }

    Map<String, dynamic> body;
    try {
      body = Map<String, dynamic>.from(jsonDecode(response.body) as Map);
    } catch (_) {
      throw ApiException('Unexpected reply from the server (${response.statusCode}).');
    }

    if (response.statusCode != 200) {
      final error = body['error'];
      final message = error is Map ? error['message'] : null;
      throw ApiException('${message ?? 'Something went wrong (${response.statusCode}).'}');
    }
    final result = body['result'];
    return result is Map ? Map<String, dynamic>.from(result) : <String, dynamic>{};
  }

  static Future<Map<String, dynamic>> createGroup({
    required String name,
    required double contributionAmount,
    required int approvalsRequired,
  }) =>
      _call('createGroup', {
        'name': name,
        'contributionAmount': contributionAmount,
        'approvalsRequired': approvalsRequired,
      });

  static Future<Map<String, dynamic>> joinGroup(String inviteCode) =>
      _call('joinGroup', {'inviteCode': inviteCode});

  static Future<void> setRole(String groupId, String memberId, String role) =>
      _call('setRole', {'groupId': groupId, 'memberId': memberId, 'role': role});

  static Future<void> recordContribution({
    required String groupId,
    required double amount,
    required String period,
    required String kind,
    String? loanId,
    String? proofBase64,
    String? proofType,
  }) =>
      _call('recordContribution', {
        'groupId': groupId,
        'amount': amount,
        'period': period,
        'kind': kind,
        if (loanId != null) 'loanId': loanId,
        if (proofBase64 != null) 'proofBase64': proofBase64,
        if (proofType != null) 'proofType': proofType,
      });

  static Future<void> confirmContribution(String groupId, String contributionId, bool accept) =>
      _call('confirmContribution', {
        'groupId': groupId,
        'contributionId': contributionId,
        'accept': accept,
      });

  static Future<void> createRequest({
    required String groupId,
    required String type,
    required double amount,
    required String beneficiaryId,
    required String reason,
    double? interestRate,
  }) =>
      _call('createRequest', {
        'groupId': groupId,
        'type': type,
        'amount': amount,
        'beneficiaryId': beneficiaryId,
        'reason': reason,
        if (interestRate != null) 'interestRate': interestRate,
      });

  static Future<Map<String, dynamic>> approveRequest(String groupId, String requestId, bool approve) =>
      _call('approveRequest', {'groupId': groupId, 'requestId': requestId, 'approve': approve});

  static Future<Map<String, dynamic>> computeShareOut(String groupId) =>
      _call('computeShareOut', {'groupId': groupId});
}
