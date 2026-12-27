USE asc_inventory;

CREATE TABLE ref_cost_categories (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(32) NOT NULL,
  label VARCHAR(80) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_cost_category_code (code)
) ENGINE=InnoDB COMMENT='Lookup: direct cost categories used in per-case cost runs.';

CREATE TABLE ref_cost_run_types (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(24) NOT NULL,
  label VARCHAR(80) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_cost_run_type_code (code)
) ENGINE=InnoDB COMMENT='Lookup: estimate or finalized actual cost snapshots.';

CREATE TABLE ref_cost_run_statuses (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(24) NOT NULL,
  label VARCHAR(80) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_cost_run_status_code (code)
) ENGINE=InnoDB COMMENT='Lookup: draft, finalized, or superseded cost-run state.';

CREATE TABLE ref_labor_roles (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(40) NOT NULL,
  label VARCHAR(100) NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_labor_role_code (code)
) ENGINE=InnoDB COMMENT='Lookup: staff role used to estimate and record case labor cost.';

INSERT INTO ref_cost_categories (code, label) VALUES
  ('inventory', 'Inventory and supplies'),
  ('labor', 'Labor'),
  ('facility_overhead', 'Facility overhead'),
  ('other', 'Other direct cost');

INSERT INTO ref_cost_run_types (code, label) VALUES
  ('estimate', 'Preoperative estimate'),
  ('actual', 'Postoperative actual');

INSERT INTO ref_cost_run_statuses (code, label) VALUES
  ('draft', 'Draft'),
  ('finalized', 'Finalized'),
  ('superseded', 'Superseded');

INSERT INTO ref_labor_roles (code, label) VALUES
  ('surgeon', 'Surgeon'),
  ('anesthesiologist', 'Anesthesiologist'),
  ('crna', 'Certified registered nurse anesthetist'),
  ('rn', 'Registered nurse'),
  ('scrub_technician', 'Surgical technologist'),
  ('surgical_assistant', 'Surgical assistant'),
  ('other_clinical', 'Other clinical staff'),
  ('nonclinical', 'Nonclinical staff');

INSERT IGNORE INTO ref_unit_of_measures (code, label, dimension) VALUES
  ('minute', 'Minute', 'time'),
  ('hour', 'Hour', 'time');

CREATE TABLE case_costing_profiles (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  procedure_id BIGINT UNSIGNED NOT NULL,
  target_margin_rate DECIMAL(5,4) NOT NULL COMMENT 'Gross margin fraction; 0.2000 means a 20% margin.',
  currency_code CHAR(3) NOT NULL DEFAULT 'USD',
  effective_from DATE NOT NULL,
  effective_to DATE NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_by_user_id BIGINT UNSIGNED NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_cost_profile_effective (facility_id, procedure_id, effective_from),
  KEY ix_cost_profile_lookup (organization_id, facility_id, procedure_id, active, effective_from, effective_to),
  CONSTRAINT fk_cost_profile_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_cost_profile_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_cost_profile_procedure FOREIGN KEY (procedure_id) REFERENCES procedures (id),
  CONSTRAINT fk_cost_profile_creator FOREIGN KEY (created_by_user_id) REFERENCES users (id),
  CONSTRAINT chk_cost_profile_margin CHECK (target_margin_rate >= 0 AND target_margin_rate < 1),
  CONSTRAINT chk_cost_profile_dates CHECK (effective_to IS NULL OR effective_to >= effective_from)
) ENGINE=InnoDB COMMENT='Effective-dated facility/procedure pricing target; application selects the profile applicable on case date.';

CREATE TABLE labor_cost_rates (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  labor_role_id SMALLINT UNSIGNED NOT NULL,
  hourly_cost DECIMAL(12,4) NOT NULL COMMENT 'Loaded labor cost per hour, including locally defined benefits/burden.',
  currency_code CHAR(3) NOT NULL DEFAULT 'USD',
  effective_from DATE NOT NULL,
  effective_to DATE NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_labor_rate_effective (facility_id, labor_role_id, effective_from),
  KEY ix_labor_rate_lookup (organization_id, facility_id, labor_role_id, effective_from, effective_to),
  CONSTRAINT fk_labor_rate_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_labor_rate_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_labor_rate_role FOREIGN KEY (labor_role_id) REFERENCES ref_labor_roles (id),
  CONSTRAINT chk_labor_rate_cost CHECK (hourly_cost >= 0),
  CONSTRAINT chk_labor_rate_dates CHECK (effective_to IS NULL OR effective_to >= effective_from)
) ENGINE=InnoDB COMMENT='Effective-dated loaded hourly labor cost by facility and staff role.';

CREATE TABLE procedure_labor_standards (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  procedure_id BIGINT UNSIGNED NOT NULL,
  labor_role_id SMALLINT UNSIGNED NOT NULL,
  labor_cost_rate_id BIGINT UNSIGNED NOT NULL,
  planned_minutes DECIMAL(10,2) NOT NULL,
  effective_from DATE NOT NULL,
  effective_to DATE NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_procedure_labor_standard (facility_id, procedure_id, labor_role_id, effective_from),
  KEY ix_procedure_labor_standard_lookup (organization_id, facility_id, procedure_id, effective_from, effective_to),
  CONSTRAINT fk_labor_standard_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_labor_standard_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_labor_standard_procedure FOREIGN KEY (procedure_id) REFERENCES procedures (id),
  CONSTRAINT fk_labor_standard_role FOREIGN KEY (labor_role_id) REFERENCES ref_labor_roles (id),
  CONSTRAINT fk_labor_standard_rate FOREIGN KEY (labor_cost_rate_id) REFERENCES labor_cost_rates (id),
  CONSTRAINT chk_labor_standard_minutes CHECK (planned_minutes >= 0),
  CONSTRAINT chk_labor_standard_dates CHECK (effective_to IS NULL OR effective_to >= effective_from)
) ENGINE=InnoDB COMMENT='Expected staff role/minutes for a facility procedure, used to build preoperative estimates.';

CREATE TABLE case_labor_entries (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  schedule_case_id BIGINT UNSIGNED NOT NULL,
  labor_role_id SMALLINT UNSIGNED NOT NULL,
  labor_cost_rate_id BIGINT UNSIGNED NULL,
  planned_minutes DECIMAL(10,2) NULL,
  actual_minutes DECIMAL(10,2) NULL,
  hourly_cost_snapshot DECIMAL(12,4) NULL COMMENT 'Rate captured when actual labor cost is calculated.',
  currency_code CHAR(3) NOT NULL DEFAULT 'USD',
  source_system VARCHAR(80) NULL,
  source_entry_id VARCHAR(120) NULL COMMENT 'Optional idempotency key from staffing/timekeeping source.',
  occurred_at DATETIME(3) NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_case_labor_source (organization_id, source_system, source_entry_id),
  KEY ix_case_labor_case_role (schedule_case_id, labor_role_id),
  CONSTRAINT fk_case_labor_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_case_labor_case FOREIGN KEY (schedule_case_id) REFERENCES schedule_cases (id),
  CONSTRAINT fk_case_labor_role FOREIGN KEY (labor_role_id) REFERENCES ref_labor_roles (id),
  CONSTRAINT fk_case_labor_rate FOREIGN KEY (labor_cost_rate_id) REFERENCES labor_cost_rates (id),
  CONSTRAINT chk_case_labor_minutes CHECK (
    (planned_minutes IS NULL OR planned_minutes >= 0)
    AND (actual_minutes IS NULL OR actual_minutes >= 0)
  ),
  CONSTRAINT chk_case_labor_rate CHECK (hourly_cost_snapshot IS NULL OR hourly_cost_snapshot >= 0)
) ENGINE=InnoDB COMMENT='Per-case role-level staffing durations; no employee identity is required for cost accounting.';

CREATE TABLE case_cost_runs (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  schedule_case_id BIGINT UNSIGNED NOT NULL,
  cost_run_type_id SMALLINT UNSIGNED NOT NULL,
  cost_run_status_id SMALLINT UNSIGNED NOT NULL,
  case_costing_profile_id BIGINT UNSIGNED NULL,
  run_number SMALLINT UNSIGNED NOT NULL,
  currency_code CHAR(3) NOT NULL DEFAULT 'USD',
  inventory_cost DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  labor_cost DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  facility_overhead_cost DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  other_cost DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  total_cost DECIMAL(14,2) NOT NULL DEFAULT 0.00,
  target_margin_rate DECIMAL(5,4) NULL COMMENT 'Snapshot of the applicable pricing profile; 0.2000 means 20% margin.',
  suggested_price DECIMAL(14,2) NULL COMMENT 'Target price = total_cost / (1 - target_margin_rate); excludes payer-contract adjustments.',
  actual_revenue_amount DECIMAL(14,2) NULL COMMENT 'Optional realized/recognized revenue imported from an authorized financial source.',
  generated_at DATETIME(3) NOT NULL,
  finalized_at DATETIME(3) NULL,
  created_by_user_id BIGINT UNSIGNED NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_case_cost_run_number (schedule_case_id, cost_run_type_id, run_number),
  KEY ix_case_cost_latest (organization_id, schedule_case_id, cost_run_type_id, cost_run_status_id, generated_at),
  CONSTRAINT fk_case_cost_run_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_case_cost_run_case FOREIGN KEY (schedule_case_id) REFERENCES schedule_cases (id),
  CONSTRAINT fk_case_cost_run_type FOREIGN KEY (cost_run_type_id) REFERENCES ref_cost_run_types (id),
  CONSTRAINT fk_case_cost_run_status FOREIGN KEY (cost_run_status_id) REFERENCES ref_cost_run_statuses (id),
  CONSTRAINT fk_case_cost_run_profile FOREIGN KEY (case_costing_profile_id) REFERENCES case_costing_profiles (id),
  CONSTRAINT fk_case_cost_run_creator FOREIGN KEY (created_by_user_id) REFERENCES users (id),
  CONSTRAINT chk_case_cost_run_amounts CHECK (
    inventory_cost >= 0 AND labor_cost >= 0
    AND facility_overhead_cost >= 0 AND other_cost >= 0 AND total_cost >= 0
    AND (suggested_price IS NULL OR suggested_price >= 0)
    AND (actual_revenue_amount IS NULL OR actual_revenue_amount >= 0)
  ),
  CONSTRAINT chk_case_cost_run_margin CHECK (target_margin_rate IS NULL OR (target_margin_rate >= 0 AND target_margin_rate < 1))
) ENGINE=InnoDB COMMENT='Versioned estimate or finalized actual per-case cost and target-price snapshots.';

CREATE TABLE case_cost_lines (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  case_cost_run_id BIGINT UNSIGNED NOT NULL,
  line_number SMALLINT UNSIGNED NOT NULL,
  cost_category_id SMALLINT UNSIGNED NOT NULL,
  item_id BIGINT UNSIGNED NULL,
  labor_role_id SMALLINT UNSIGNED NULL,
  unit_id SMALLINT UNSIGNED NULL,
  case_supply_usage_id BIGINT UNSIGNED NULL,
  case_labor_entry_id BIGINT UNSIGNED NULL,
  description VARCHAR(240) NOT NULL,
  quantity DECIMAL(14,4) NOT NULL,
  unit_cost DECIMAL(14,4) NOT NULL COMMENT 'Cost per line unit, snapshotted when the run is calculated.',
  line_total DECIMAL(14,2) NOT NULL COMMENT 'Rounded currency amount for this line.',
  source_reference VARCHAR(120) NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_case_cost_line_number (case_cost_run_id, line_number),
  KEY ix_case_cost_line_category (organization_id, cost_category_id),
  CONSTRAINT fk_case_cost_line_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_case_cost_line_run FOREIGN KEY (case_cost_run_id) REFERENCES case_cost_runs (id),
  CONSTRAINT fk_case_cost_line_category FOREIGN KEY (cost_category_id) REFERENCES ref_cost_categories (id),
  CONSTRAINT fk_case_cost_line_item FOREIGN KEY (item_id) REFERENCES supply_items (id),
  CONSTRAINT fk_case_cost_line_role FOREIGN KEY (labor_role_id) REFERENCES ref_labor_roles (id),
  CONSTRAINT fk_case_cost_line_unit FOREIGN KEY (unit_id) REFERENCES ref_unit_of_measures (id),
  CONSTRAINT fk_case_cost_line_usage FOREIGN KEY (case_supply_usage_id) REFERENCES case_supply_usage (id),
  CONSTRAINT fk_case_cost_line_labor FOREIGN KEY (case_labor_entry_id) REFERENCES case_labor_entries (id),
  CONSTRAINT chk_case_cost_line_amounts CHECK (quantity >= 0 AND unit_cost >= 0 AND line_total >= 0),
  CONSTRAINT chk_case_cost_line_sources CHECK (case_supply_usage_id IS NULL OR case_labor_entry_id IS NULL)
) ENGINE=InnoDB COMMENT='Auditable line-level cost detail for estimates and actual runs, with unit-price snapshots.';
