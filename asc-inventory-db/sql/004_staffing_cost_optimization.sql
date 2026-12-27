USE asc_inventory;

CREATE TABLE ref_staff_availability_statuses (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(24) NOT NULL,
  label VARCHAR(80) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_staff_availability_code (code)
) ENGINE=InnoDB COMMENT='Lookup: external scheduler availability result captured for a staffing candidate.';

CREATE TABLE ref_surgeon_rate_bases (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(24) NOT NULL,
  label VARCHAR(80) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_surgeon_rate_basis_code (code)
) ENGINE=InnoDB COMMENT='Lookup: surgeon compensation is hourly or a fixed per-case amount.';

CREATE TABLE ref_staffing_option_statuses (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(24) NOT NULL,
  label VARCHAR(80) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_staffing_option_status_code (code)
) ENGINE=InnoDB COMMENT='Lookup: candidate staffing option evaluation and approval lifecycle.';

INSERT INTO ref_staff_availability_statuses (code, label) VALUES
  ('available', 'Available'),
  ('unavailable', 'Unavailable'),
  ('unknown', 'Unknown');

INSERT INTO ref_surgeon_rate_bases (code, label) VALUES
  ('hourly', 'Hourly'),
  ('per_case', 'Per case');

INSERT INTO ref_staffing_option_statuses (code, label) VALUES
  ('candidate', 'Candidate'),
  ('recommended', 'Recommended'),
  ('selected', 'Selected by administrator'),
  ('rejected', 'Rejected'),
  ('stale', 'Stale; re-evaluation required');

ALTER TABLE procedure_labor_standards
  ADD COLUMN planned_staff_count SMALLINT UNSIGNED NOT NULL DEFAULT 1
    COMMENT 'Number of staff in this role; planned_minutes applies to each person.'
    AFTER labor_cost_rate_id,
  ADD CONSTRAINT chk_procedure_labor_staff_count CHECK (planned_staff_count > 0);

CREATE TABLE clinical_staff (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  staff_code VARCHAR(80) NOT NULL,
  display_name VARCHAR(160) NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_clinical_staff_org_code (organization_id, staff_code),
  CONSTRAINT fk_clinical_staff_org FOREIGN KEY (organization_id) REFERENCES organizations (id)
) ENGINE=InnoDB COMMENT='Facility workforce roster for non-surgeon team members; identity is not copied into AI prompts.';

CREATE TABLE surgeon_procedure_privileges (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  surgeon_id BIGINT UNSIGNED NOT NULL,
  procedure_id BIGINT UNSIGNED NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  effective_from DATE NOT NULL,
  effective_to DATE NULL,
  verified_at DATETIME(3) NOT NULL,
  verification_source VARCHAR(100) NOT NULL COMMENT 'Credentialing/privileging system or authoritative reviewer.',
  verification_reference VARCHAR(120) NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_surgeon_privilege_effective (facility_id, surgeon_id, procedure_id, effective_from),
  KEY ix_surgeon_privilege_lookup (organization_id, facility_id, procedure_id, active, effective_from, effective_to),
  CONSTRAINT fk_surgeon_privilege_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_surgeon_privilege_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_surgeon_privilege_surgeon FOREIGN KEY (surgeon_id) REFERENCES surgeons (id),
  CONSTRAINT fk_surgeon_privilege_procedure FOREIGN KEY (procedure_id) REFERENCES procedures (id),
  CONSTRAINT chk_surgeon_privilege_dates CHECK (effective_to IS NULL OR effective_to >= effective_from)
) ENGINE=InnoDB COMMENT='Verified facility/procedure privileges; only active privileges covering case date qualify surgeons.';

CREATE TABLE clinical_staff_qualifications (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  clinical_staff_id BIGINT UNSIGNED NOT NULL,
  labor_role_id SMALLINT UNSIGNED NOT NULL,
  procedure_id BIGINT UNSIGNED NULL COMMENT 'NULL means the qualification applies generally at this facility.',
  active BOOLEAN NOT NULL DEFAULT TRUE,
  effective_from DATE NOT NULL,
  effective_to DATE NULL,
  verified_at DATETIME(3) NOT NULL,
  verification_source VARCHAR(100) NOT NULL,
  verification_reference VARCHAR(120) NULL,
  PRIMARY KEY (id),
  KEY ix_clinical_qualification_lookup (organization_id, facility_id, clinical_staff_id, labor_role_id, procedure_id, active),
  CONSTRAINT fk_clinical_qualification_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_clinical_qualification_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_clinical_qualification_staff FOREIGN KEY (clinical_staff_id) REFERENCES clinical_staff (id),
  CONSTRAINT fk_clinical_qualification_role FOREIGN KEY (labor_role_id) REFERENCES ref_labor_roles (id),
  CONSTRAINT fk_clinical_qualification_procedure FOREIGN KEY (procedure_id) REFERENCES procedures (id),
  CONSTRAINT chk_clinical_qualification_dates CHECK (effective_to IS NULL OR effective_to >= effective_from)
) ENGINE=InnoDB COMMENT='Verified staff role/facility qualifications, optionally specific to a procedure.';

CREATE TABLE surgeon_cost_rates (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  surgeon_id BIGINT UNSIGNED NOT NULL,
  rate_basis_id SMALLINT UNSIGNED NOT NULL,
  rate_amount DECIMAL(12,4) NOT NULL COMMENT 'Hourly cost when basis is hourly; fixed surgeon cost for one case when basis is per_case.',
  currency_code CHAR(3) NOT NULL DEFAULT 'USD',
  effective_from DATE NOT NULL,
  effective_to DATE NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_surgeon_cost_rate_effective (facility_id, surgeon_id, rate_basis_id, effective_from),
  KEY ix_surgeon_cost_rate_lookup (organization_id, facility_id, surgeon_id, effective_from, effective_to),
  CONSTRAINT fk_surgeon_cost_rate_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_surgeon_cost_rate_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_surgeon_cost_rate_surgeon FOREIGN KEY (surgeon_id) REFERENCES surgeons (id),
  CONSTRAINT fk_surgeon_cost_rate_basis FOREIGN KEY (rate_basis_id) REFERENCES ref_surgeon_rate_bases (id),
  CONSTRAINT chk_surgeon_cost_rate_amount CHECK (rate_amount >= 0),
  CONSTRAINT chk_surgeon_cost_rate_dates CHECK (effective_to IS NULL OR effective_to >= effective_from)
) ENGINE=InnoDB COMMENT='Effective-dated surgeon-specific hourly or per-case cost used for candidate comparisons.';

CREATE TABLE clinical_staff_cost_rates (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  clinical_staff_id BIGINT UNSIGNED NOT NULL,
  labor_role_id SMALLINT UNSIGNED NOT NULL,
  hourly_cost DECIMAL(12,4) NOT NULL,
  currency_code CHAR(3) NOT NULL DEFAULT 'USD',
  effective_from DATE NOT NULL,
  effective_to DATE NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_clinical_staff_cost_rate_effective (facility_id, clinical_staff_id, labor_role_id, effective_from),
  KEY ix_clinical_staff_cost_rate_lookup (organization_id, facility_id, clinical_staff_id, labor_role_id, effective_from, effective_to),
  CONSTRAINT fk_clinical_staff_cost_rate_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_clinical_staff_cost_rate_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_clinical_staff_cost_rate_staff FOREIGN KEY (clinical_staff_id) REFERENCES clinical_staff (id),
  CONSTRAINT fk_clinical_staff_cost_rate_role FOREIGN KEY (labor_role_id) REFERENCES ref_labor_roles (id),
  CONSTRAINT chk_clinical_staff_cost_rate_amount CHECK (hourly_cost >= 0),
  CONSTRAINT chk_clinical_staff_cost_rate_dates CHECK (effective_to IS NULL OR effective_to >= effective_from)
) ENGINE=InnoDB COMMENT='Effective-dated individual hourly labor cost for each qualified support-staff role.';

CREATE TABLE case_staffing_options (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  schedule_case_id BIGINT UNSIGNED NOT NULL,
  option_number SMALLINT UNSIGNED NOT NULL,
  option_status_id SMALLINT UNSIGNED NOT NULL,
  surgeon_id BIGINT UNSIGNED NOT NULL,
  surgeon_procedure_privilege_id BIGINT UNSIGNED NOT NULL,
  preference_card_revision_id BIGINT UNSIGNED NULL,
  surgeon_availability_status_id SMALLINT UNSIGNED NOT NULL,
  availability_source VARCHAR(100) NOT NULL COMMENT 'External scheduling system used to confirm the proposed time slot.',
  availability_checked_at DATETIME(3) NOT NULL,
  availability_reference VARCHAR(120) NULL,
  surgeon_cost_rate_id BIGINT UNSIGNED NOT NULL,
  surgeon_rate_basis_id SMALLINT UNSIGNED NOT NULL,
  surgeon_rate_amount_snapshot DECIMAL(12,4) NOT NULL,
  surgeon_planned_minutes DECIMAL(10,2) NOT NULL,
  currency_code CHAR(3) NOT NULL DEFAULT 'USD',
  evaluated_at DATETIME(3) NOT NULL,
  recommendation_reason VARCHAR(1000) NULL,
  recommended_by_rule VARCHAR(80) NULL COMMENT 'Versioned rule identifier; candidate ranking is cost-only after eligibility checks.',
  selected_by_user_id BIGINT UNSIGNED NULL,
  selected_at DATETIME(3) NULL,
  selection_note VARCHAR(1000) NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_case_staffing_option_number (schedule_case_id, option_number),
  KEY ix_case_staffing_option_rank (organization_id, schedule_case_id, option_status_id, evaluated_at),
  CONSTRAINT fk_staffing_option_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_staffing_option_case FOREIGN KEY (schedule_case_id) REFERENCES schedule_cases (id),
  CONSTRAINT fk_staffing_option_status FOREIGN KEY (option_status_id) REFERENCES ref_staffing_option_statuses (id),
  CONSTRAINT fk_staffing_option_surgeon FOREIGN KEY (surgeon_id) REFERENCES surgeons (id),
  CONSTRAINT fk_staffing_option_privilege FOREIGN KEY (surgeon_procedure_privilege_id) REFERENCES surgeon_procedure_privileges (id),
  CONSTRAINT fk_staffing_option_card FOREIGN KEY (preference_card_revision_id) REFERENCES preference_card_revisions (id),
  CONSTRAINT fk_staffing_option_availability FOREIGN KEY (surgeon_availability_status_id) REFERENCES ref_staff_availability_statuses (id),
  CONSTRAINT fk_staffing_option_surgeon_rate FOREIGN KEY (surgeon_cost_rate_id) REFERENCES surgeon_cost_rates (id),
  CONSTRAINT fk_staffing_option_rate_basis FOREIGN KEY (surgeon_rate_basis_id) REFERENCES ref_surgeon_rate_bases (id),
  CONSTRAINT fk_staffing_option_selector FOREIGN KEY (selected_by_user_id) REFERENCES users (id),
  CONSTRAINT chk_staffing_option_surgeon_rate CHECK (surgeon_rate_amount_snapshot >= 0 AND surgeon_planned_minutes >= 0)
) ENGINE=InnoDB COMMENT='Alternative qualified surgeon/team scenario; availability and rates are time-stamped snapshots for admin review.';

CREATE TABLE case_staffing_option_members (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  staffing_option_id BIGINT UNSIGNED NOT NULL,
  clinical_staff_id BIGINT UNSIGNED NOT NULL,
  labor_role_id SMALLINT UNSIGNED NOT NULL,
  clinical_staff_qualification_id BIGINT UNSIGNED NOT NULL,
  clinical_staff_cost_rate_id BIGINT UNSIGNED NOT NULL,
  availability_status_id SMALLINT UNSIGNED NOT NULL,
  availability_source VARCHAR(100) NOT NULL,
  availability_checked_at DATETIME(3) NOT NULL,
  availability_reference VARCHAR(120) NULL,
  planned_minutes DECIMAL(10,2) NOT NULL,
  hourly_cost_snapshot DECIMAL(12,4) NOT NULL,
  estimated_labor_cost DECIMAL(14,2) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_staffing_option_member (staffing_option_id, clinical_staff_id, labor_role_id),
  KEY ix_staffing_option_member_staff (organization_id, clinical_staff_id, labor_role_id),
  CONSTRAINT fk_staffing_member_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_staffing_member_option FOREIGN KEY (staffing_option_id) REFERENCES case_staffing_options (id),
  CONSTRAINT fk_staffing_member_staff FOREIGN KEY (clinical_staff_id) REFERENCES clinical_staff (id),
  CONSTRAINT fk_staffing_member_role FOREIGN KEY (labor_role_id) REFERENCES ref_labor_roles (id),
  CONSTRAINT fk_staffing_member_qualification FOREIGN KEY (clinical_staff_qualification_id) REFERENCES clinical_staff_qualifications (id),
  CONSTRAINT fk_staffing_member_rate FOREIGN KEY (clinical_staff_cost_rate_id) REFERENCES clinical_staff_cost_rates (id),
  CONSTRAINT fk_staffing_member_availability FOREIGN KEY (availability_status_id) REFERENCES ref_staff_availability_statuses (id),
  CONSTRAINT chk_staffing_member_cost CHECK (planned_minutes >= 0 AND hourly_cost_snapshot >= 0 AND estimated_labor_cost >= 0)
) ENGINE=InnoDB COMMENT='Qualified support staff, externally confirmed availability, and individual labor-cost snapshots for one candidate team.';

ALTER TABLE schedule_cases
  ADD COLUMN selected_staffing_option_id BIGINT UNSIGNED NULL
    COMMENT 'Administrator-approved candidate option; NULL until a team option is selected.'
    AFTER surgeon_id,
  ADD CONSTRAINT fk_case_selected_staffing_option
    FOREIGN KEY (selected_staffing_option_id) REFERENCES case_staffing_options (id);

ALTER TABLE case_cost_runs
  ADD COLUMN staffing_option_id BIGINT UNSIGNED NULL
    COMMENT 'Candidate team whose estimate this run evaluates; NULL for an unassigned baseline estimate.'
    AFTER schedule_case_id,
  ADD CONSTRAINT fk_case_cost_run_staffing_option
    FOREIGN KEY (staffing_option_id) REFERENCES case_staffing_options (id);

ALTER TABLE case_labor_entries
  ADD COLUMN surgeon_id BIGINT UNSIGNED NULL AFTER labor_role_id,
  ADD COLUMN clinical_staff_id BIGINT UNSIGNED NULL AFTER surgeon_id,
  ADD COLUMN surgeon_cost_rate_id BIGINT UNSIGNED NULL AFTER labor_cost_rate_id,
  ADD COLUMN clinical_staff_cost_rate_id BIGINT UNSIGNED NULL AFTER surgeon_cost_rate_id,
  ADD COLUMN rate_basis_id SMALLINT UNSIGNED NULL AFTER clinical_staff_cost_rate_id,
  ADD COLUMN rate_amount_snapshot DECIMAL(12,4) NULL
    COMMENT 'Person-specific hourly or per-case amount copied at actual cost calculation.'
    AFTER hourly_cost_snapshot,
  ADD CONSTRAINT fk_case_labor_surgeon FOREIGN KEY (surgeon_id) REFERENCES surgeons (id),
  ADD CONSTRAINT fk_case_labor_clinical_staff FOREIGN KEY (clinical_staff_id) REFERENCES clinical_staff (id),
  ADD CONSTRAINT fk_case_labor_surgeon_cost_rate FOREIGN KEY (surgeon_cost_rate_id) REFERENCES surgeon_cost_rates (id),
  ADD CONSTRAINT fk_case_labor_clinical_staff_cost_rate FOREIGN KEY (clinical_staff_cost_rate_id) REFERENCES clinical_staff_cost_rates (id),
  ADD CONSTRAINT fk_case_labor_rate_basis FOREIGN KEY (rate_basis_id) REFERENCES ref_surgeon_rate_bases (id),
  ADD CONSTRAINT chk_case_labor_single_person CHECK (surgeon_id IS NULL OR clinical_staff_id IS NULL),
  ADD CONSTRAINT chk_case_labor_person_rate CHECK (
    rate_amount_snapshot IS NULL OR rate_amount_snapshot >= 0
  );

ALTER TABLE case_cost_lines
  ADD COLUMN surgeon_id BIGINT UNSIGNED NULL AFTER labor_role_id,
  ADD COLUMN staffing_option_member_id BIGINT UNSIGNED NULL AFTER case_labor_entry_id,
  ADD CONSTRAINT fk_case_cost_line_surgeon FOREIGN KEY (surgeon_id) REFERENCES surgeons (id),
  ADD CONSTRAINT fk_case_cost_line_staffing_member FOREIGN KEY (staffing_option_member_id) REFERENCES case_staffing_option_members (id);
