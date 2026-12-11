import '../../core/api_client.dart';
import 'admin_shared.dart';

// ---------------------------------------------------------------------------
// Admin API: uses the shared ApiClient, so the base URL, the saved login
// token and the error handling (ApiException) are the same as the login.
//
//   GET  /admin/pending-clients       clients waiting for approval
//   GET  /admin/clients               every registered client
//   POST /admin/clients/{id}/approve  (no body)
//   POST /admin/clients/{id}/reject   { "reason": "..." }  max 500 chars
// ---------------------------------------------------------------------------

class ClientRecord {
  ClientRecord({
    required this.id,
    required this.name,
    required this.email,
    required this.contact,
    required this.address,
    required this.logoUrl,
    required this.status,
    required this.rejectReason,
    required this.joinedAt,
    required this.surveys,
    required this.responses,
  });

  final int id;
  final String name;
  final String email; // email of the account that registered
  final String contact; // contact_number
  final String address;
  final String? logoUrl;
  final ClientStatus status;
  final String? rejectReason;
  final DateTime? joinedAt;
  final int surveys;
  final int responses;

  factory ClientRecord.fromJson(Map<String, dynamic> j) {
    final users = (j['users'] as List?) ?? const [];
    final email = users.isNotEmpty
        ? (users.first as Map)['email']?.toString() ?? ''
        : '';

    return ClientRecord(
      id: (j['id'] as num).toInt(),
      name: j['name']?.toString() ?? '',
      email: email,
      contact: j['contact_number']?.toString() ?? '',
      address: j['address']?.toString() ?? '',
      logoUrl: j['logo_url']?.toString(),
      status: _parseStatus(j['status']?.toString()),
      rejectReason: j['rejection_reason']?.toString(),
      joinedAt: DateTime.tryParse(j['created_at']?.toString() ?? '')?.toLocal(),
      surveys: (j['surveys_count'] as num?)?.toInt() ?? 0,
      responses: (j['responses_count'] as num?)?.toInt() ?? 0,
    );
  }

  static ClientStatus _parseStatus(String? s) => switch (s) {
    'active' || 'approved' => ClientStatus.active,
    'rejected' => ClientStatus.rejected,
    'banned' => ClientStatus.banned,
    'deactivated' => ClientStatus.deactivated,
    _ => ClientStatus.pending,
  };

  /// "Dec 10, 2026"
  String get joined {
    final d = joinedAt;
    if (d == null) return '-';
    const m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${m[d.month - 1]} ${d.day}, ${d.year}';
  }
}

class AdminApi {
  AdminApi._();
  static final AdminApi instance = AdminApi._();

  final ApiClient _api = ApiClient.instance;

  /// Clients that registered and are waiting for the admin.
  Future<List<ClientRecord>> pendingClients() async {
    final res = await _api.get('/admin/pending-clients');
    final list = (res['data'] as List?) ?? const [];
    return list
        .map((e) => ClientRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Every registered client, newest first. Optional status filter:
  /// pending, active, rejected, banned.
  Future<List<ClientRecord>> allClients({String? status}) async {
    final res = await _api.get(
      '/admin/clients',
      query: status == null ? null : {'status': status},
    );
    final list = (res['data'] as List?) ?? const [];
    return list
        .map((e) => ClientRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> approve(int id) async {
    await _api.post('/admin/clients/$id/approve');
  }

  Future<void> reject(int id, String reason) async {
    await _api.post('/admin/clients/$id/reject', body: {'reason': reason});
  }
}
