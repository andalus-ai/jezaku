import 'package:material_ui/material_ui.dart';

enum AdminApprovalStatus {
  draft,
  pending,
  approved,
  rejected,
  expired,
  invalidated,
}

/// Read-only presentation of a server-owned approval record.
///
/// Approval eligibility, requester/approver separation, payload binding,
/// expiry and final execution must be revalidated by the owning backend.
class AdminApprovalPanel extends StatelessWidget {
  const AdminApprovalPanel({
    required this.status,
    required this.requester,
    required this.scope,
    required this.actionSummary,
    required this.requestVersion,
    this.currentPayloadVersion,
    this.approver,
    this.reason,
    this.expiresAt,
    super.key,
  });

  final AdminApprovalStatus status;
  final String requester;
  final String scope;
  final String actionSummary;
  final int requestVersion;
  final int? currentPayloadVersion;
  final String? approver;
  final String? reason;
  final DateTime? expiresAt;

  bool get _payloadChanged =>
      currentPayloadVersion != null &&
      currentPayloadVersion != requestVersion;

  bool get _samePrincipal =>
      approver != null && approver!.trim() == requester.trim();

  String get _statusLabel {
    if (_payloadChanged && status == AdminApprovalStatus.pending) {
      return 'Approval invalidated';
    }
    switch (status) {
      case AdminApprovalStatus.draft:
        return 'Draft';
      case AdminApprovalStatus.pending:
        return 'Awaiting independent approval';
      case AdminApprovalStatus.approved:
        return 'Approved';
      case AdminApprovalStatus.rejected:
        return 'Rejected';
      case AdminApprovalStatus.expired:
        return 'Expired';
      case AdminApprovalStatus.invalidated:
        return 'Invalidated';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final invalid = _payloadChanged ||
        status == AdminApprovalStatus.invalidated ||
        _samePrincipal;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  invalid ? Icons.warning_amber_outlined : Icons.fact_check_outlined,
                  color: invalid ? colors.error : colors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Approval record',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Chip(label: Text(_statusLabel)),
              ],
            ),
            const SizedBox(height: 12),
            _ApprovalDetail(label: 'Requested by', value: requester),
            _ApprovalDetail(label: 'Scope', value: scope),
            _ApprovalDetail(label: 'Action', value: actionSummary),
            _ApprovalDetail(label: 'Payload version', value: '$requestVersion'),
            if (approver != null)
              _ApprovalDetail(label: 'Approver', value: approver!),
            if (reason != null && reason!.trim().isNotEmpty)
              _ApprovalDetail(label: 'Reason', value: reason!),
            if (expiresAt != null)
              _ApprovalDetail(
                label: 'Expires',
                value: expiresAt!.toLocal().toString(),
              ),
            if (_payloadChanged || _samePrincipal) ...[
              const SizedBox(height: 10),
              Text(
                _payloadChanged
                    ? 'The action payload changed after this approval was requested. The previous approval must not authorize the updated action.'
                    : 'The requester cannot approve their own request. A distinct authorized principal is required.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.error,
                    ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'This is a read-only presentation. The backend must verify approval eligibility and bind approval to the exact action payload before execution.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ApprovalDetail extends StatelessWidget {
  const _ApprovalDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}
