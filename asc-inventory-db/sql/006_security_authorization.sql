USE asc_inventory;

CREATE TABLE user_identities (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id BIGINT UNSIGNED NOT NULL,
  issuer_url VARCHAR(512) NOT NULL COMMENT 'Trusted OIDC/SAML identity-provider issuer; validate against configured allowlist.',
  subject_id VARCHAR(255) NOT NULL COMMENT 'Opaque IdP subject; do not store access, refresh, or ID tokens.',
  identity_provider_code VARCHAR(80) NOT NULL,
  linked_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  last_authenticated_at DATETIME(3) NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id),
  UNIQUE KEY uq_user_identity_issuer_subject (issuer_url, subject_id),
  KEY ix_user_identity_user_active (user_id, active),
  CONSTRAINT fk_user_identity_user FOREIGN KEY (user_id) REFERENCES users (id)
) ENGINE=InnoDB COMMENT='Links local application users to external identity-provider subjects; authentication and MFA remain with the IdP.';

CREATE TABLE app_permissions (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  permission_code VARCHAR(100) NOT NULL,
  description VARCHAR(240) NOT NULL,
  data_classification VARCHAR(24) NOT NULL COMMENT 'Application enforcement hint: operational, confidential, or restricted.',
  active BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id),
  UNIQUE KEY uq_app_permission_code (permission_code)
) ENGINE=InnoDB COMMENT='Application authorization permission catalog; API/UI must enforce every granted permission.';

CREATE TABLE membership_role_permissions (
  role_id SMALLINT UNSIGNED NOT NULL,
  permission_id SMALLINT UNSIGNED NOT NULL,
  granted_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (role_id, permission_id),
  CONSTRAINT fk_role_permission_role FOREIGN KEY (role_id) REFERENCES ref_membership_roles (id),
  CONSTRAINT fk_role_permission_permission FOREIGN KEY (permission_id) REFERENCES app_permissions (id)
) ENGINE=InnoDB COMMENT='RBAC mapping from facility membership roles to application permissions.';

INSERT INTO app_permissions (permission_code, description, data_classification) VALUES
  ('facility.read', 'Read facility configuration', 'operational'),
  ('facility.manage', 'Manage facility configuration', 'confidential'),
  ('schedule.read', 'Read case schedules and staffing', 'restricted'),
  ('schedule.manage', 'Create and change schedules and reservations', 'restricted'),
  ('staffing.evaluate', 'Evaluate qualified candidate teams and costs', 'confidential'),
  ('staffing.select', 'Approve and assign a candidate team', 'restricted'),
  ('credentials.manage', 'Manage credential and qualification records', 'restricted'),
  ('cost.read', 'Read case cost and pricing data', 'confidential'),
  ('cost.manage', 'Manage case costing inputs and runs', 'confidential'),
  ('inventory.read', 'Read supply and inventory data', 'confidential'),
  ('inventory.manage', 'Manage supply and inventory records', 'confidential'),
  ('preference_card.read', 'Read preference cards', 'restricted'),
  ('preference_card.manage', 'Manage preference card revisions', 'restricted'),
  ('usage.read', 'Read case supply usage', 'restricted'),
  ('usage.manage', 'Record and reconcile case supply usage', 'restricted'),
  ('recommendation.review', 'Review AI recommendations', 'confidential'),
  ('analytics.read', 'Read permitted analytics', 'confidential'),
  ('audit.read', 'Read access and security audit records', 'restricted'),
  ('user.manage', 'Manage users, memberships, and access', 'restricted'),
  ('security.manage', 'Manage security configuration and incident metadata', 'restricted');

INSERT INTO membership_role_permissions (role_id, permission_id)
SELECT role.id, permission.id
FROM ref_membership_roles AS role
CROSS JOIN app_permissions AS permission
WHERE role.code = 'admin';

INSERT INTO membership_role_permissions (role_id, permission_id)
SELECT role.id, permission.id
FROM ref_membership_roles AS role
JOIN app_permissions AS permission
  ON permission.permission_code IN (
    'facility.read', 'schedule.read', 'schedule.manage',
    'staffing.evaluate', 'staffing.select', 'cost.read', 'cost.manage',
    'inventory.read', 'preference_card.read', 'preference_card.manage',
    'usage.read', 'usage.manage', 'recommendation.review', 'analytics.read'
  )
WHERE role.code = 'manager';

INSERT INTO membership_role_permissions (role_id, permission_id)
SELECT role.id, permission.id
FROM ref_membership_roles AS role
JOIN app_permissions AS permission
  ON permission.permission_code IN (
    'facility.read', 'inventory.read', 'inventory.manage',
    'cost.read', 'analytics.read'
  )
WHERE role.code = 'inventory';

INSERT INTO membership_role_permissions (role_id, permission_id)
SELECT role.id, permission.id
FROM ref_membership_roles AS role
JOIN app_permissions AS permission
  ON permission.permission_code IN (
    'facility.read', 'schedule.read', 'preference_card.read',
    'usage.read', 'usage.manage'
  )
WHERE role.code = 'clinician';

INSERT INTO membership_role_permissions (role_id, permission_id)
SELECT role.id, permission.id
FROM ref_membership_roles AS role
JOIN app_permissions AS permission
  ON permission.permission_code IN (
    'facility.read', 'cost.read', 'inventory.read', 'analytics.read'
  )
WHERE role.code = 'analyst';

CREATE TABLE user_authentication_events (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id BIGINT UNSIGNED NULL,
  issuer_url VARCHAR(512) NOT NULL,
  identity_provider_code VARCHAR(80) NOT NULL,
  event_code VARCHAR(40) NOT NULL COMMENT 'For example login_success, login_failure, logout, mfa_failure, or account_disabled.',
  occurred_at DATETIME(3) NOT NULL,
  correlation_id VARCHAR(128) NULL,
  source_ip_hash BINARY(32) NULL COMMENT 'Optional keyed hash for abuse analysis; do not store raw credentials or tokens.',
  PRIMARY KEY (id),
  KEY ix_auth_event_user_time (user_id, occurred_at),
  KEY ix_auth_event_code_time (event_code, occurred_at),
  KEY ix_auth_event_correlation (correlation_id),
  CONSTRAINT fk_auth_event_user FOREIGN KEY (user_id) REFERENCES users (id)
) ENGINE=InnoDB COMMENT='Append-only authentication event metadata; passwords, MFA secrets, and tokens belong at the identity provider.';

CREATE TABLE data_access_audit_events (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NULL,
  facility_id BIGINT UNSIGNED NULL,
  user_id BIGINT UNSIGNED NULL,
  occurred_at DATETIME(3) NOT NULL,
  action_code VARCHAR(40) NOT NULL COMMENT 'Read, create, update, delete, export, or denied.',
  resource_type VARCHAR(80) NOT NULL,
  resource_id BIGINT UNSIGNED NULL COMMENT 'Internal row ID only; never copy clinical values or patient identifiers here.',
  purpose_of_use VARCHAR(40) NOT NULL COMMENT 'Application-defined purpose code, e.g. treatment, operations, payment, or administration.',
  outcome_code VARCHAR(24) NOT NULL COMMENT 'success, denied, or error.',
  correlation_id VARCHAR(128) NOT NULL,
  source_ip_hash BINARY(32) NULL COMMENT 'Optional keyed hash; avoid retaining raw IP if not required by policy.',
  details JSON NULL COMMENT 'Redacted metadata only; do not include request/response bodies, PHI, or credentials.',
  PRIMARY KEY (id),
  KEY ix_access_audit_tenant_time (organization_id, occurred_at),
  KEY ix_access_audit_user_time (user_id, occurred_at),
  KEY ix_access_audit_resource (resource_type, resource_id, occurred_at),
  KEY ix_access_audit_correlation (correlation_id),
  CONSTRAINT fk_access_audit_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_access_audit_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_access_audit_user FOREIGN KEY (user_id) REFERENCES users (id)
) ENGINE=InnoDB COMMENT='Append-only application access log for sensitive resource reads/writes, exports, and denials.';

CREATE TABLE data_retention_policies (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  data_category VARCHAR(80) NOT NULL,
  retention_days INT UNSIGNED NOT NULL,
  disposition_code VARCHAR(32) NOT NULL COMMENT 'Application workflow: delete, deidentify, or archive.',
  legal_hold BOOLEAN NOT NULL DEFAULT FALSE,
  effective_from DATE NOT NULL,
  effective_to DATE NULL,
  approved_by_user_id BIGINT UNSIGNED NULL,
  approved_at DATETIME(3) NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_retention_policy_effective (organization_id, data_category, effective_from),
  CONSTRAINT fk_retention_policy_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_retention_policy_approver FOREIGN KEY (approved_by_user_id) REFERENCES users (id),
  CONSTRAINT chk_retention_policy_days CHECK (retention_days > 0),
  CONSTRAINT chk_retention_policy_dates CHECK (effective_to IS NULL OR effective_to >= effective_from)
) ENGINE=InnoDB COMMENT='Organization-approved retention periods and dispositions; enforcement is implemented by controlled application jobs.';

CREATE TABLE data_disposition_events (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  data_category VARCHAR(80) NOT NULL,
  disposition_code VARCHAR(32) NOT NULL,
  affected_record_count BIGINT UNSIGNED NOT NULL,
  completed_at DATETIME(3) NOT NULL,
  executed_by_user_id BIGINT UNSIGNED NULL,
  change_reference VARCHAR(128) NOT NULL COMMENT 'Run/job or approved ticket ID; contains no patient data.',
  outcome_code VARCHAR(24) NOT NULL,
  PRIMARY KEY (id),
  KEY ix_data_disposition_org_time (organization_id, completed_at),
  CONSTRAINT fk_data_disposition_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_data_disposition_user FOREIGN KEY (executed_by_user_id) REFERENCES users (id)
) ENGINE=InnoDB COMMENT='Evidence metadata for approved retention/deletion/de-identification jobs; no deleted data is copied here.';

CREATE TABLE security_incidents (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NULL,
  incident_reference VARCHAR(128) NOT NULL COMMENT 'Reference to restricted incident-management record; do not store PHI or investigation evidence here.',
  incident_type VARCHAR(40) NOT NULL,
  status_code VARCHAR(24) NOT NULL,
  detected_at DATETIME(3) NOT NULL,
  contained_at DATETIME(3) NULL,
  closed_at DATETIME(3) NULL,
  reporting_owner_user_id BIGINT UNSIGNED NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_security_incident_reference (incident_reference),
  KEY ix_security_incident_org_status (organization_id, status_code, detected_at),
  CONSTRAINT fk_security_incident_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_security_incident_owner FOREIGN KEY (reporting_owner_user_id) REFERENCES users (id)
) ENGINE=InnoDB COMMENT='Incident tracking metadata and restricted-system reference, not a PHI-bearing investigation repository.';

CREATE TABLE data_resource_classifications (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  resource_type VARCHAR(80) NOT NULL,
  classification_code VARCHAR(24) NOT NULL COMMENT 'public, internal, confidential, or restricted_phi.',
  encryption_required BOOLEAN NOT NULL DEFAULT TRUE,
  access_audit_required BOOLEAN NOT NULL DEFAULT TRUE,
  retention_category VARCHAR(80) NOT NULL,
  handling_note VARCHAR(500) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_resource_classification_type (resource_type)
) ENGINE=InnoDB COMMENT='Data inventory and handling requirements for application enforcement and security review.';

INSERT INTO data_resource_classifications
  (resource_type, classification_code, encryption_required, access_audit_required, retention_category, handling_note)
VALUES
  ('schedule_cases', 'restricted_phi', TRUE, TRUE, 'clinical_schedule', 'Treat identifiable case context and linked schedule data as PHI; minimize fields and strictly scope access.'),
  ('case_supply_usage', 'restricted_phi', TRUE, TRUE, 'clinical_case_data', 'Case-linked supply usage may be PHI when combined with schedule or patient identity.'),
  ('supply_usage_events', 'restricted_phi', TRUE, TRUE, 'clinical_case_data', 'Case-linked event history may be PHI; exclude patient identifiers from source references.'),
  ('case_labor_entries', 'confidential', TRUE, TRUE, 'workforce_cost_data', 'Avoid employee-level identifiers unless operationally necessary; restrict compensation rates.'),
  ('assistant_messages', 'restricted_phi', TRUE, TRUE, 'assistant_conversation', 'May contain PHI if users enter it; prevent PHI where possible and enforce approved retention.'),
  ('ai_recommendations', 'restricted_phi', TRUE, TRUE, 'ai_input_output', 'Snapshots and rationale may contain PHI; minimize and govern model/vendor processing.'),
  ('ai_recommendation_items', 'confidential', TRUE, TRUE, 'ai_input_output', 'Contains supply and cost decisions; restrict access.'),
  ('case_cost_runs', 'confidential', TRUE, TRUE, 'case_cost_data', 'Contains sensitive case-linked financial data.'),
  ('case_cost_lines', 'confidential', TRUE, TRUE, 'case_cost_data', 'Contains detailed case-linked supply/labor costs.'),
  ('data_access_audit_events', 'restricted_phi', TRUE, TRUE, 'security_audit', 'Audit metadata is sensitive; never place PHI or request/response bodies in details.');
