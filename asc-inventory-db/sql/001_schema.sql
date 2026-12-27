-- Core schema for the ASC Inventory Optimization project.
-- Target: MariaDB 10.6+ with InnoDB and utf8mb4.
CREATE DATABASE IF NOT EXISTS asc_inventory
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE asc_inventory;

CREATE TABLE organizations (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_name VARCHAR(160) NOT NULL,
  external_id VARCHAR(100) NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_organizations_external_id (external_id)
) ENGINE=InnoDB COMMENT='Customer/health-system tenant boundary.';

CREATE TABLE facilities (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_code VARCHAR(50) NOT NULL,
  facility_name VARCHAR(160) NOT NULL,
  time_zone VARCHAR(64) NOT NULL COMMENT 'IANA time zone; schedule timestamps are stored in UTC.',
  address_region VARCHAR(100) NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_facilities_org_code (organization_id, facility_code),
  KEY ix_facilities_org_active (organization_id, active),
  CONSTRAINT fk_facilities_organization FOREIGN KEY (organization_id) REFERENCES organizations (id)
) ENGINE=InnoDB COMMENT='Ambulatory surgery centers and other inventory-owning sites.';

CREATE TABLE users (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  external_subject VARCHAR(191) NOT NULL COMMENT 'Opaque subject from the identity provider; do not store passwords here.',
  display_name VARCHAR(160) NOT NULL,
  email VARCHAR(254) NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_users_external_subject (external_subject),
  UNIQUE KEY uq_users_email (email)
) ENGINE=InnoDB COMMENT='Application user identity; authentication is delegated to an identity provider.';

CREATE TABLE ref_membership_roles (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(32) NOT NULL,
  label VARCHAR(80) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_membership_role_code (code)
) ENGINE=InnoDB COMMENT='Lookup: application access roles granted at a facility.';

CREATE TABLE facility_memberships (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  user_id BIGINT UNSIGNED NOT NULL,
  role_id SMALLINT UNSIGNED NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_membership_user_facility (user_id, facility_id),
  KEY ix_membership_org_user (organization_id, user_id),
  CONSTRAINT fk_membership_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_membership_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_membership_user FOREIGN KEY (user_id) REFERENCES users (id),
  CONSTRAINT fk_membership_role FOREIGN KEY (role_id) REFERENCES ref_membership_roles (id)
) ENGINE=InnoDB COMMENT='Grants a user access and a role at a facility.';

CREATE TABLE ref_case_statuses (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(32) NOT NULL,
  label VARCHAR(80) NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  sort_order SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_case_status_code (code)
) ENGINE=InnoDB COMMENT='Lookup: lifecycle states for scheduled surgical cases.';

CREATE TABLE ref_age_bands (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(32) NOT NULL,
  label VARCHAR(80) NOT NULL,
  minimum_years TINYINT UNSIGNED NULL,
  maximum_years TINYINT UNSIGNED NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_age_band_code (code)
) ENGINE=InnoDB COMMENT='Lookup: coarse, de-identified patient age ranges; never use date of birth.';

CREATE TABLE ref_unit_of_measures (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(24) NOT NULL,
  label VARCHAR(80) NOT NULL,
  dimension VARCHAR(24) NOT NULL COMMENT 'Count, mass, volume, length, or other.',
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_uom_code (code)
) ENGINE=InnoDB COMMENT='Lookup: canonical units used for supply quantities.';

CREATE TABLE ref_item_categories (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(40) NOT NULL,
  label VARCHAR(100) NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_item_category_code (code)
) ENGINE=InnoDB COMMENT='Lookup: standardized supply and implant categories.';

CREATE TABLE ref_inventory_location_types (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(32) NOT NULL,
  label VARCHAR(80) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_inventory_location_type_code (code)
) ENGINE=InnoDB COMMENT='Lookup: operational types for inventory locations.';

CREATE TABLE ref_inventory_transaction_types (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(32) NOT NULL,
  label VARCHAR(80) NOT NULL,
  quantity_sign SMALLINT NOT NULL COMMENT 'Expected sign for quantity_delta: -1, 0 (either), or 1.',
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_inventory_transaction_type_code (code),
  CONSTRAINT chk_transaction_type_sign CHECK (quantity_sign IN (-1, 0, 1))
) ENGINE=InnoDB COMMENT='Lookup: reasons inventory quantity changed.';

CREATE TABLE ref_order_statuses (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(32) NOT NULL,
  label VARCHAR(80) NOT NULL,
  sort_order SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_order_status_code (code)
) ENGINE=InnoDB COMMENT='Lookup: purchase-order lifecycle states.';

CREATE TABLE ref_usage_event_types (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(32) NOT NULL,
  label VARCHAR(80) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_usage_event_type_code (code)
) ENGINE=InnoDB COMMENT='Lookup: scanned, issued, used, wasted, returned, or corrected usage events.';

CREATE TABLE ref_recommendation_types (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(32) NOT NULL,
  label VARCHAR(100) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_recommendation_type_code (code)
) ENGINE=InnoDB COMMENT='Lookup: supported AI recommendation categories.';

CREATE TABLE ref_recommendation_statuses (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(32) NOT NULL,
  label VARCHAR(80) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_recommendation_status_code (code)
) ENGINE=InnoDB COMMENT='Lookup: recommendation review and execution lifecycle states.';

CREATE TABLE ref_message_roles (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(24) NOT NULL,
  label VARCHAR(80) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_message_role_code (code)
) ENGINE=InnoDB COMMENT='Lookup: roles for messages in an AI assistant conversation.';

CREATE TABLE ref_preference_revision_statuses (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(24) NOT NULL,
  label VARCHAR(80) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_preference_revision_status_code (code)
) ENGINE=InnoDB COMMENT='Lookup: lifecycle states for preference-card revisions.';

CREATE TABLE ref_preference_card_source_types (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(24) NOT NULL,
  label VARCHAR(80) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_preference_card_source_type_code (code)
) ENGINE=InnoDB COMMENT='Lookup: origin of a preference-card revision.';

CREATE TABLE ref_assistant_context_types (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(32) NOT NULL,
  label VARCHAR(80) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_assistant_context_type_code (code)
) ENGINE=InnoDB COMMENT='Lookup: application context for an assistant conversation.';

CREATE TABLE specialties (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  specialty_code VARCHAR(40) NOT NULL,
  specialty_name VARCHAR(120) NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id),
  UNIQUE KEY uq_specialty_org_code (organization_id, specialty_code),
  CONSTRAINT fk_specialty_org FOREIGN KEY (organization_id) REFERENCES organizations (id)
) ENGINE=InnoDB COMMENT='Tenant-managed surgical specialties.';

CREATE TABLE surgeons (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  specialty_id BIGINT UNSIGNED NULL,
  surgeon_code VARCHAR(60) NOT NULL,
  display_name VARCHAR(160) NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_surgeon_org_code (organization_id, surgeon_code),
  KEY ix_surgeon_org_specialty (organization_id, specialty_id),
  CONSTRAINT fk_surgeon_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_surgeon_specialty FOREIGN KEY (specialty_id) REFERENCES specialties (id)
) ENGINE=InnoDB COMMENT='Surgeon directory used for schedules and preference cards.';

CREATE TABLE procedures (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  specialty_id BIGINT UNSIGNED NULL,
  procedure_code VARCHAR(60) NOT NULL,
  procedure_name VARCHAR(180) NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_procedure_org_code (organization_id, procedure_code),
  KEY ix_procedure_org_specialty (organization_id, specialty_id),
  CONSTRAINT fk_procedure_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_procedure_specialty FOREIGN KEY (specialty_id) REFERENCES specialties (id)
) ENGINE=InnoDB COMMENT='Procedure catalog linked to schedules and preference cards.';

CREATE TABLE schedule_cases (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  surgeon_id BIGINT UNSIGNED NOT NULL,
  procedure_id BIGINT UNSIGNED NOT NULL,
  case_status_id SMALLINT UNSIGNED NOT NULL,
  external_case_id VARCHAR(100) NULL COMMENT 'Source-system case identifier; avoid patient identifiers.',
  patient_token VARCHAR(128) NULL COMMENT 'Optional irreversible/pseudonymous source token; not a medical-record number.',
  patient_age_band_id SMALLINT UNSIGNED NULL,
  scheduled_start_utc DATETIME(3) NOT NULL,
  scheduled_end_utc DATETIME(3) NULL,
  actual_start_utc DATETIME(3) NULL,
  actual_end_utc DATETIME(3) NULL,
  room_code VARCHAR(40) NULL,
  source_system VARCHAR(80) NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_case_external (organization_id, facility_id, external_case_id),
  KEY ix_case_facility_schedule (facility_id, scheduled_start_utc, case_status_id),
  KEY ix_case_surgeon_schedule (surgeon_id, scheduled_start_utc),
  KEY ix_case_procedure_schedule (procedure_id, scheduled_start_utc),
  CONSTRAINT fk_case_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_case_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_case_surgeon FOREIGN KEY (surgeon_id) REFERENCES surgeons (id),
  CONSTRAINT fk_case_procedure FOREIGN KEY (procedure_id) REFERENCES procedures (id),
  CONSTRAINT fk_case_status FOREIGN KEY (case_status_id) REFERENCES ref_case_statuses (id),
  CONSTRAINT fk_case_age_band FOREIGN KEY (patient_age_band_id) REFERENCES ref_age_bands (id),
  CONSTRAINT chk_case_scheduled_times CHECK (scheduled_end_utc IS NULL OR scheduled_end_utc > scheduled_start_utc),
  CONSTRAINT chk_case_actual_times CHECK (actual_end_utc IS NULL OR actual_start_utc IS NULL OR actual_end_utc > actual_start_utc)
) ENGINE=InnoDB COMMENT='Upcoming and completed cases; demographics are minimized and de-identified.';

CREATE TABLE supply_items (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  item_category_id SMALLINT UNSIGNED NOT NULL,
  base_unit_id SMALLINT UNSIGNED NOT NULL,
  item_code VARCHAR(80) NOT NULL,
  item_name VARCHAR(180) NOT NULL,
  description TEXT NULL,
  manufacturer VARCHAR(120) NULL,
  manufacturer_catalog_number VARCHAR(100) NULL,
  track_lot BOOLEAN NOT NULL DEFAULT TRUE,
  track_expiration BOOLEAN NOT NULL DEFAULT TRUE,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_item_org_code (organization_id, item_code),
  KEY ix_item_org_category (organization_id, item_category_id, active),
  CONSTRAINT fk_item_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_item_category FOREIGN KEY (item_category_id) REFERENCES ref_item_categories (id),
  CONSTRAINT fk_item_base_unit FOREIGN KEY (base_unit_id) REFERENCES ref_unit_of_measures (id)
) ENGINE=InnoDB COMMENT='Master catalog of consumables, implants, and other tracked supplies.';

CREATE TABLE vendors (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  vendor_code VARCHAR(60) NOT NULL,
  vendor_name VARCHAR(180) NOT NULL,
  contact_email VARCHAR(254) NULL,
  phone VARCHAR(40) NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_vendor_org_code (organization_id, vendor_code),
  CONSTRAINT fk_vendor_org FOREIGN KEY (organization_id) REFERENCES organizations (id)
) ENGINE=InnoDB COMMENT='Supplier directory.';

CREATE TABLE item_vendors (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  item_id BIGINT UNSIGNED NOT NULL,
  vendor_id BIGINT UNSIGNED NOT NULL,
  vendor_item_code VARCHAR(100) NULL,
  purchase_unit_id SMALLINT UNSIGNED NOT NULL,
  units_per_purchase_unit DECIMAL(12,4) NOT NULL COMMENT 'Quantity in item base units per purchasable unit.',
  unit_cost DECIMAL(12,4) NOT NULL,
  currency_code CHAR(3) NOT NULL DEFAULT 'USD',
  lead_time_days SMALLINT UNSIGNED NOT NULL,
  minimum_order_quantity DECIMAL(12,4) NOT NULL DEFAULT 1.0000 COMMENT 'Measured in purchase units.',
  preferred BOOLEAN NOT NULL DEFAULT FALSE,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_item_vendor (item_id, vendor_id),
  KEY ix_item_vendor_org_item (organization_id, item_id, active),
  CONSTRAINT fk_item_vendor_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_item_vendor_item FOREIGN KEY (item_id) REFERENCES supply_items (id),
  CONSTRAINT fk_item_vendor_vendor FOREIGN KEY (vendor_id) REFERENCES vendors (id),
  CONSTRAINT fk_item_vendor_uom FOREIGN KEY (purchase_unit_id) REFERENCES ref_unit_of_measures (id),
  CONSTRAINT chk_item_vendor_pack_size CHECK (units_per_purchase_unit > 0),
  CONSTRAINT chk_item_vendor_cost CHECK (unit_cost >= 0),
  CONSTRAINT chk_item_vendor_moq CHECK (minimum_order_quantity > 0)
) ENGINE=InnoDB COMMENT='Vendor-specific cost, pack conversion, and replenishment lead-time terms.';

CREATE TABLE inventory_locations (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  location_code VARCHAR(60) NOT NULL,
  location_name VARCHAR(120) NOT NULL,
  location_type_id SMALLINT UNSIGNED NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id),
  UNIQUE KEY uq_location_facility_code (facility_id, location_code),
  KEY ix_location_org_facility (organization_id, facility_id),
  CONSTRAINT fk_location_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_location_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_location_type FOREIGN KEY (location_type_id) REFERENCES ref_inventory_location_types (id)
) ENGINE=InnoDB COMMENT='Facility stockrooms, operating rooms, and other inventory locations.';

CREATE TABLE inventory_lots (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  location_id BIGINT UNSIGNED NOT NULL,
  item_id BIGINT UNSIGNED NOT NULL,
  lot_code VARCHAR(100) NOT NULL,
  serial_number VARCHAR(100) NOT NULL DEFAULT '' COMMENT 'Blank when the item is not serialized.',
  received_at DATETIME(3) NULL,
  expiration_date DATE NULL,
  quantity_on_hand DECIMAL(14,4) NOT NULL DEFAULT 0.0000,
  quantity_reserved DECIMAL(14,4) NOT NULL DEFAULT 0.0000,
  unit_cost DECIMAL(12,4) NULL COMMENT 'Cost per base unit at receipt, for valuation.',
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_inventory_lot (location_id, item_id, lot_code, serial_number),
  KEY ix_lot_expiration (facility_id, expiration_date, item_id),
  KEY ix_lot_item_location (item_id, location_id),
  CONSTRAINT fk_lot_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_lot_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_lot_location FOREIGN KEY (location_id) REFERENCES inventory_locations (id),
  CONSTRAINT fk_lot_item FOREIGN KEY (item_id) REFERENCES supply_items (id),
  CONSTRAINT chk_lot_quantities CHECK (quantity_on_hand >= 0 AND quantity_reserved >= 0 AND quantity_reserved <= quantity_on_hand),
  CONSTRAINT chk_lot_unit_cost CHECK (unit_cost IS NULL OR unit_cost >= 0)
) ENGINE=InnoDB COMMENT='Lot/serial-level stock balance and expiration tracking; quantities use the item base unit.';

CREATE TABLE purchase_orders (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  vendor_id BIGINT UNSIGNED NOT NULL,
  order_status_id SMALLINT UNSIGNED NOT NULL,
  order_number VARCHAR(80) NOT NULL,
  ordered_at DATETIME(3) NULL,
  expected_delivery_date DATE NULL,
  received_at DATETIME(3) NULL,
  currency_code CHAR(3) NOT NULL DEFAULT 'USD',
  external_order_id VARCHAR(100) NULL,
  created_by_user_id BIGINT UNSIGNED NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_purchase_order_number (facility_id, order_number),
  KEY ix_purchase_order_status_date (facility_id, order_status_id, expected_delivery_date),
  CONSTRAINT fk_po_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_po_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_po_vendor FOREIGN KEY (vendor_id) REFERENCES vendors (id),
  CONSTRAINT fk_po_status FOREIGN KEY (order_status_id) REFERENCES ref_order_statuses (id),
  CONSTRAINT fk_po_created_by FOREIGN KEY (created_by_user_id) REFERENCES users (id)
) ENGINE=InnoDB COMMENT='Replenishment orders and delivery milestones.';

CREATE TABLE purchase_order_lines (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  purchase_order_id BIGINT UNSIGNED NOT NULL,
  item_id BIGINT UNSIGNED NOT NULL,
  item_vendor_id BIGINT UNSIGNED NULL,
  quantity_ordered DECIMAL(14,4) NOT NULL,
  quantity_received DECIMAL(14,4) NOT NULL DEFAULT 0.0000,
  purchase_unit_id SMALLINT UNSIGNED NOT NULL,
  units_per_purchase_unit DECIMAL(12,4) NOT NULL COMMENT 'Conversion snapshot to item base units at order time.',
  unit_cost DECIMAL(12,4) NOT NULL,
  expected_expiration_date DATE NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_po_line_item (purchase_order_id, item_id),
  KEY ix_po_line_item (organization_id, item_id),
  CONSTRAINT fk_po_line_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_po_line_order FOREIGN KEY (purchase_order_id) REFERENCES purchase_orders (id),
  CONSTRAINT fk_po_line_item FOREIGN KEY (item_id) REFERENCES supply_items (id),
  CONSTRAINT fk_po_line_item_vendor FOREIGN KEY (item_vendor_id) REFERENCES item_vendors (id),
  CONSTRAINT fk_po_line_uom FOREIGN KEY (purchase_unit_id) REFERENCES ref_unit_of_measures (id),
  CONSTRAINT chk_po_line_quantities CHECK (quantity_ordered > 0 AND quantity_received >= 0 AND quantity_received <= quantity_ordered),
  CONSTRAINT chk_po_line_conversion CHECK (units_per_purchase_unit > 0),
  CONSTRAINT chk_po_line_cost CHECK (unit_cost >= 0)
) ENGINE=InnoDB COMMENT='Items, quantities, and prices on a purchase order; receipt is recorded in inventory transactions.';

CREATE TABLE inventory_transactions (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  location_id BIGINT UNSIGNED NOT NULL,
  item_id BIGINT UNSIGNED NOT NULL,
  inventory_lot_id BIGINT UNSIGNED NULL,
  transaction_type_id SMALLINT UNSIGNED NOT NULL,
  purchase_order_line_id BIGINT UNSIGNED NULL,
  schedule_case_id BIGINT UNSIGNED NULL,
  quantity_delta DECIMAL(14,4) NOT NULL COMMENT 'Signed quantity in item base units; source of truth for stock movement.',
  unit_cost DECIMAL(12,4) NULL,
  occurred_at DATETIME(3) NOT NULL,
  source_reference VARCHAR(120) NULL,
  note VARCHAR(500) NULL,
  created_by_user_id BIGINT UNSIGNED NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  KEY ix_inventory_tx_item_date (facility_id, item_id, occurred_at),
  KEY ix_inventory_tx_case (schedule_case_id, occurred_at),
  KEY ix_inventory_tx_po_line (purchase_order_line_id),
  CONSTRAINT fk_inventory_tx_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_inventory_tx_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_inventory_tx_location FOREIGN KEY (location_id) REFERENCES inventory_locations (id),
  CONSTRAINT fk_inventory_tx_item FOREIGN KEY (item_id) REFERENCES supply_items (id),
  CONSTRAINT fk_inventory_tx_lot FOREIGN KEY (inventory_lot_id) REFERENCES inventory_lots (id),
  CONSTRAINT fk_inventory_tx_type FOREIGN KEY (transaction_type_id) REFERENCES ref_inventory_transaction_types (id),
  CONSTRAINT fk_inventory_tx_po_line FOREIGN KEY (purchase_order_line_id) REFERENCES purchase_order_lines (id),
  CONSTRAINT fk_inventory_tx_case FOREIGN KEY (schedule_case_id) REFERENCES schedule_cases (id),
  CONSTRAINT fk_inventory_tx_user FOREIGN KEY (created_by_user_id) REFERENCES users (id),
  CONSTRAINT chk_inventory_tx_quantity CHECK (quantity_delta <> 0),
  CONSTRAINT chk_inventory_tx_cost CHECK (unit_cost IS NULL OR unit_cost >= 0)
) ENGINE=InnoDB COMMENT='Append-only inventory movement ledger; update lot balances in the same transaction.';

CREATE TABLE preference_cards (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  surgeon_id BIGINT UNSIGNED NOT NULL,
  procedure_id BIGINT UNSIGNED NOT NULL,
  card_name VARCHAR(160) NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_by_user_id BIGINT UNSIGNED NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_preference_card_scope (facility_id, surgeon_id, procedure_id, card_name),
  KEY ix_preference_card_org_active (organization_id, active),
  CONSTRAINT fk_card_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_card_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_card_surgeon FOREIGN KEY (surgeon_id) REFERENCES surgeons (id),
  CONSTRAINT fk_card_procedure FOREIGN KEY (procedure_id) REFERENCES procedures (id),
  CONSTRAINT fk_card_created_by FOREIGN KEY (created_by_user_id) REFERENCES users (id)
) ENGINE=InnoDB COMMENT='Stable preference-card identity; changes are kept as immutable revisions.';

CREATE TABLE preference_card_revisions (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  preference_card_id BIGINT UNSIGNED NOT NULL,
  revision_number INT UNSIGNED NOT NULL,
  revision_status_id SMALLINT UNSIGNED NOT NULL,
  effective_from DATE NOT NULL,
  effective_to DATE NULL,
  source_type_id SMALLINT UNSIGNED NOT NULL,
  change_summary VARCHAR(500) NULL,
  approved_by_user_id BIGINT UNSIGNED NULL,
  approved_at DATETIME(3) NULL,
  created_by_user_id BIGINT UNSIGNED NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_card_revision_number (preference_card_id, revision_number),
  KEY ix_card_revision_effective (preference_card_id, revision_status_id, effective_from, effective_to),
  CONSTRAINT fk_card_revision_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_card_revision_card FOREIGN KEY (preference_card_id) REFERENCES preference_cards (id),
  CONSTRAINT fk_card_revision_status FOREIGN KEY (revision_status_id) REFERENCES ref_preference_revision_statuses (id),
  CONSTRAINT fk_card_revision_source FOREIGN KEY (source_type_id) REFERENCES ref_preference_card_source_types (id),
  CONSTRAINT fk_card_revision_approver FOREIGN KEY (approved_by_user_id) REFERENCES users (id),
  CONSTRAINT fk_card_revision_creator FOREIGN KEY (created_by_user_id) REFERENCES users (id),
  CONSTRAINT chk_card_revision_dates CHECK (effective_to IS NULL OR effective_to >= effective_from)
) ENGINE=InnoDB COMMENT='Versioned, auditable preference card revisions with approval and effective dates.';

CREATE TABLE preference_card_lines (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  revision_id BIGINT UNSIGNED NOT NULL,
  item_id BIGINT UNSIGNED NOT NULL,
  expected_quantity DECIMAL(14,4) NOT NULL,
  unit_id SMALLINT UNSIGNED NOT NULL,
  units_per_line_unit DECIMAL(12,4) NOT NULL COMMENT 'Conversion from line unit to item base units.',
  required BOOLEAN NOT NULL DEFAULT FALSE,
  sequence_number SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  notes VARCHAR(500) NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_card_line_item (revision_id, item_id),
  KEY ix_card_line_org_item (organization_id, item_id),
  CONSTRAINT fk_card_line_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_card_line_revision FOREIGN KEY (revision_id) REFERENCES preference_card_revisions (id),
  CONSTRAINT fk_card_line_item FOREIGN KEY (item_id) REFERENCES supply_items (id),
  CONSTRAINT fk_card_line_uom FOREIGN KEY (unit_id) REFERENCES ref_unit_of_measures (id),
  CONSTRAINT chk_card_line_quantity CHECK (expected_quantity >= 0 AND units_per_line_unit > 0)
) ENGINE=InnoDB COMMENT='Expected item quantities for one preference-card revision.';

CREATE TABLE case_supply_usage (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  schedule_case_id BIGINT UNSIGNED NOT NULL,
  item_id BIGINT UNSIGNED NOT NULL,
  preference_card_line_id BIGINT UNSIGNED NULL,
  expected_quantity DECIMAL(14,4) NULL COMMENT 'Snapshot from card at case planning time, in base units.',
  issued_quantity DECIMAL(14,4) NOT NULL DEFAULT 0.0000,
  used_quantity DECIMAL(14,4) NOT NULL DEFAULT 0.0000,
  wasted_quantity DECIMAL(14,4) NOT NULL DEFAULT 0.0000,
  returned_quantity DECIMAL(14,4) NOT NULL DEFAULT 0.0000,
  unit_cost DECIMAL(12,4) NULL COMMENT 'Snapshot of cost per base unit for historical analysis.',
  reconciled_at DATETIME(3) NULL,
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_case_supply_item (schedule_case_id, item_id),
  KEY ix_case_supply_org_item (organization_id, item_id),
  CONSTRAINT fk_case_supply_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_case_supply_case FOREIGN KEY (schedule_case_id) REFERENCES schedule_cases (id),
  CONSTRAINT fk_case_supply_item FOREIGN KEY (item_id) REFERENCES supply_items (id),
  CONSTRAINT fk_case_supply_card_line FOREIGN KEY (preference_card_line_id) REFERENCES preference_card_lines (id),
  CONSTRAINT chk_case_supply_quantities CHECK (
    (expected_quantity IS NULL OR expected_quantity >= 0)
    AND issued_quantity >= 0 AND used_quantity >= 0
    AND wasted_quantity >= 0 AND returned_quantity >= 0
  )
) ENGINE=InnoDB COMMENT='Per-case expected-versus-actual supply summary, retained for analytics.';

CREATE TABLE supply_usage_events (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  case_supply_usage_id BIGINT UNSIGNED NOT NULL,
  event_type_id SMALLINT UNSIGNED NOT NULL,
  quantity DECIMAL(14,4) NOT NULL,
  source_event_id VARCHAR(120) NULL COMMENT 'Idempotency key from the scanner or source system.',
  occurred_at DATETIME(3) NOT NULL,
  source_system VARCHAR(80) NULL,
  recorded_by_user_id BIGINT UNSIGNED NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_usage_source_event (organization_id, source_system, source_event_id),
  KEY ix_usage_event_time (case_supply_usage_id, occurred_at),
  CONSTRAINT fk_usage_event_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_usage_event_summary FOREIGN KEY (case_supply_usage_id) REFERENCES case_supply_usage (id),
  CONSTRAINT fk_usage_event_type FOREIGN KEY (event_type_id) REFERENCES ref_usage_event_types (id),
  CONSTRAINT fk_usage_event_user FOREIGN KEY (recorded_by_user_id) REFERENCES users (id),
  CONSTRAINT chk_usage_event_quantity CHECK (quantity > 0)
) ENGINE=InnoDB COMMENT='Append-only scan/issue/use/waste/return events used to reconcile actual consumption.';

CREATE TABLE ai_recommendations (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  recommendation_type_id SMALLINT UNSIGNED NOT NULL,
  recommendation_status_id SMALLINT UNSIGNED NOT NULL,
  schedule_case_id BIGINT UNSIGNED NULL,
  preference_card_revision_id BIGINT UNSIGNED NULL,
  created_by_user_id BIGINT UNSIGNED NULL COMMENT 'Null when generated automatically.',
  model_provider VARCHAR(80) NULL,
  model_name VARCHAR(120) NULL,
  model_version VARCHAR(80) NULL,
  prompt_version VARCHAR(80) NULL,
  input_snapshot JSON NULL COMMENT 'Minimized, de-identified input snapshot used for reproducibility.',
  summary TEXT NOT NULL,
  rationale TEXT NULL,
  confidence DECIMAL(5,4) NULL,
  generated_at DATETIME(3) NOT NULL,
  reviewed_by_user_id BIGINT UNSIGNED NULL,
  reviewed_at DATETIME(3) NULL,
  review_note VARCHAR(1000) NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  KEY ix_ai_recommendation_facility_date (facility_id, recommendation_type_id, generated_at),
  KEY ix_ai_recommendation_status (recommendation_status_id, generated_at),
  CONSTRAINT fk_ai_rec_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_ai_rec_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_ai_rec_type FOREIGN KEY (recommendation_type_id) REFERENCES ref_recommendation_types (id),
  CONSTRAINT fk_ai_rec_status FOREIGN KEY (recommendation_status_id) REFERENCES ref_recommendation_statuses (id),
  CONSTRAINT fk_ai_rec_case FOREIGN KEY (schedule_case_id) REFERENCES schedule_cases (id),
  CONSTRAINT fk_ai_rec_card_revision FOREIGN KEY (preference_card_revision_id) REFERENCES preference_card_revisions (id),
  CONSTRAINT fk_ai_rec_creator FOREIGN KEY (created_by_user_id) REFERENCES users (id),
  CONSTRAINT fk_ai_rec_reviewer FOREIGN KEY (reviewed_by_user_id) REFERENCES users (id),
  CONSTRAINT chk_ai_rec_confidence CHECK (confidence IS NULL OR (confidence >= 0 AND confidence <= 1))
) ENGINE=InnoDB COMMENT='Auditable AI outputs; recommendations require human review before operational changes.';

CREATE TABLE ai_recommendation_items (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  recommendation_id BIGINT UNSIGNED NOT NULL,
  item_id BIGINT UNSIGNED NOT NULL,
  item_vendor_id BIGINT UNSIGNED NULL COMMENT 'Supplier terms and purchase unit for a proposed order.',
  current_quantity DECIMAL(14,4) NULL,
  proposed_quantity DECIMAL(14,4) NULL,
  proposed_order_quantity DECIMAL(14,4) NULL,
  estimated_unit_cost DECIMAL(12,4) NULL,
  reason VARCHAR(1000) NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_recommendation_item (recommendation_id, item_id),
  KEY ix_ai_rec_item (organization_id, item_id),
  CONSTRAINT fk_ai_rec_item_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_ai_rec_item_rec FOREIGN KEY (recommendation_id) REFERENCES ai_recommendations (id),
  CONSTRAINT fk_ai_rec_item_item FOREIGN KEY (item_id) REFERENCES supply_items (id),
  CONSTRAINT fk_ai_rec_item_vendor FOREIGN KEY (item_vendor_id) REFERENCES item_vendors (id),
  CONSTRAINT chk_ai_rec_item_quantities CHECK (
    (current_quantity IS NULL OR current_quantity >= 0)
    AND (proposed_quantity IS NULL OR proposed_quantity >= 0)
    AND (proposed_order_quantity IS NULL OR proposed_order_quantity >= 0)
    AND (estimated_unit_cost IS NULL OR estimated_unit_cost >= 0)
  ),
  CONSTRAINT chk_ai_rec_order_unit CHECK (proposed_order_quantity IS NULL OR item_vendor_id IS NOT NULL)
) ENGINE=InnoDB COMMENT='Item-level quantities and rationale belonging to an AI recommendation.';

CREATE TABLE assistant_conversations (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  user_id BIGINT UNSIGNED NOT NULL,
  title VARCHAR(200) NULL,
  context_case_id BIGINT UNSIGNED NULL,
  context_type_id SMALLINT UNSIGNED NOT NULL,
  started_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  last_message_at DATETIME(3) NULL,
  PRIMARY KEY (id),
  KEY ix_conversation_user_time (organization_id, user_id, started_at),
  KEY ix_conversation_facility_time (facility_id, started_at),
  CONSTRAINT fk_conversation_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_conversation_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_conversation_user FOREIGN KEY (user_id) REFERENCES users (id),
  CONSTRAINT fk_conversation_case FOREIGN KEY (context_case_id) REFERENCES schedule_cases (id),
  CONSTRAINT fk_conversation_context_type FOREIGN KEY (context_type_id) REFERENCES ref_assistant_context_types (id)
) ENGINE=InnoDB COMMENT='Chat session metadata for manager queries and AI-assisted workflows.';

CREATE TABLE assistant_messages (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  conversation_id BIGINT UNSIGNED NOT NULL,
  message_role_id SMALLINT UNSIGNED NOT NULL,
  content MEDIUMTEXT NOT NULL,
  model_provider VARCHAR(80) NULL,
  model_name VARCHAR(120) NULL,
  prompt_version VARCHAR(80) NULL,
  tool_metadata JSON NULL COMMENT 'Structured tool calls/results; never include secrets or raw PHI.',
  token_input_count INT UNSIGNED NULL,
  token_output_count INT UNSIGNED NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  KEY ix_assistant_message_conversation (conversation_id, created_at),
  CONSTRAINT fk_assistant_message_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_assistant_message_conversation FOREIGN KEY (conversation_id) REFERENCES assistant_conversations (id),
  CONSTRAINT fk_assistant_message_role FOREIGN KEY (message_role_id) REFERENCES ref_message_roles (id)
) ENGINE=InnoDB COMMENT='Conversation messages, model metadata, and structured tool metadata.';

CREATE TABLE audit_events (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NULL,
  user_id BIGINT UNSIGNED NULL,
  action_code VARCHAR(80) NOT NULL,
  entity_type VARCHAR(80) NOT NULL,
  entity_id BIGINT UNSIGNED NULL,
  occurred_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  source_system VARCHAR(80) NULL,
  details JSON NULL COMMENT 'Redacted metadata only; do not duplicate patient or credential data.',
  PRIMARY KEY (id),
  KEY ix_audit_org_time (organization_id, occurred_at),
  KEY ix_audit_entity (entity_type, entity_id, occurred_at),
  CONSTRAINT fk_audit_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_audit_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_audit_user FOREIGN KEY (user_id) REFERENCES users (id)
) ENGINE=InnoDB COMMENT='Append-only business and security audit trail with sensitive values excluded.';
