import 'package:jezaku_admin/models/admin_section.dart';
import 'package:material_ui/material_ui.dart';

/// One backend capability an area will offer, and how ready it is. Nothing
/// here is live data: it is the contract-readiness inventory that tells
/// operators why an area cannot act yet.
class WorkflowCapability {
  const WorkflowCapability({
    required this.icon,
    required this.title,
    required this.detail,
    required this.status,
  });

  final IconData icon;
  final String title;
  final String detail;
  final String status;
}

/// What an area's landing page says: a subtitle and its capabilities.
class WorkflowLanding {
  const WorkflowLanding({required this.subtitle, required this.capabilities});

  final String subtitle;
  final List<WorkflowCapability> capabilities;

  static const peopleAccessLabel = 'People & Access';
  static const trustSafetyLabel = 'Trust & Safety';

  /// The landing for [section], or null when the area has none yet and shows
  /// the generic "not implemented" page instead.
  static WorkflowLanding? forSection(AdminSection section) {
    return switch (section.label) {
      peopleAccessLabel => peopleAccess,
      trustSafetyLabel => trustSafety,
      _ => null,
    };
  }

  static const peopleAccess = WorkflowLanding(
    subtitle:
        'Operator access is deny-by-default and remains owned by the Identity service.',
    capabilities: _peopleAccessCapabilities,
  );

  static const trustSafety = WorkflowLanding(
    subtitle:
        'Review the verified Safety contract inventory before enabling governance workflows.',
    capabilities: _trustSafetyCapabilities,
  );
}

const _peopleAccessCapabilities = [
  WorkflowCapability(
    icon: Icons.people_outline,
    title: 'Operator directory',
    detail:
        'Identity owns operator profiles, but no admin directory endpoint or live operator dataset is available to this console.',
    status: 'Backend contract pending',
  ),
  WorkflowCapability(
    icon: Icons.admin_panel_settings_outlined,
    title: 'Roles and scoped grants',
    detail:
        'RBAC and scoped-grant requirements are documented. Runtime grant storage, role APIs and server-resolved capabilities are not implemented.',
    status: 'Design only',
  ),
  WorkflowCapability(
    icon: Icons.phonelink_lock_outlined,
    title: 'Sessions and access review',
    detail:
        'Privileged session revocation and operator access review require dedicated identity contracts and durable audit records.',
    status: 'Backend contract pending',
  ),
  WorkflowCapability(
    icon: Icons.fact_check_outlined,
    title: 'Independent approvals',
    detail:
        'High-impact changes must be approved by a distinct principal and bound to an immutable action version. Approval execution is not connected.',
    status: 'Design only',
  ),
];

const _trustSafetyCapabilities = [
  WorkflowCapability(
    icon: Icons.flag_outlined,
    title: 'Reports and content moderation',
    detail:
        'A moderation queue and decision API were not verified in the current Safety API contract. No reports or decisions are simulated.',
    status: 'Contract not verified',
  ),
  WorkflowCapability(
    icon: Icons.public_outlined,
    title: 'Spatial restriction policy',
    detail:
        'Safety documents restriction read, update, revoke and history endpoints. The Admin client is not connected, and each mutation requires a verified authority principal.',
    status: 'API documented · UI not connected',
  ),
  WorkflowCapability(
    icon: Icons.verified_user_outlined,
    title: 'Authority provisioning',
    detail:
        'Authority onboarding and grant management remain an out-of-band trusted workflow. They are not exposed as self-service controls here.',
    status: 'Out-of-band',
  ),
];
