USE asc_inventory;

CREATE TABLE ref_schedule_reservation_statuses (
  id SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(24) NOT NULL,
  label VARCHAR(80) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_ref_schedule_reservation_status_code (code)
) ENGINE=InnoDB COMMENT='Lookup: lifecycle for held, confirmed, released, or cancelled room/staff reservations.';

INSERT INTO ref_schedule_reservation_statuses (code, label) VALUES
  ('held', 'Held'),
  ('confirmed', 'Confirmed'),
  ('released', 'Released'),
  ('cancelled', 'Cancelled');

CREATE TABLE operating_rooms (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  room_code VARCHAR(40) NOT NULL,
  room_name VARCHAR(120) NOT NULL,
  room_type VARCHAR(40) NULL,
  turnover_minutes SMALLINT UNSIGNED NOT NULL DEFAULT 0 COMMENT 'Room cleanup/setup buffer reserved after a case.',
  active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  UNIQUE KEY uq_operating_room_facility_code (facility_id, room_code),
  CONSTRAINT fk_operating_room_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_operating_room_facility FOREIGN KEY (facility_id) REFERENCES facilities (id)
) ENGINE=InnoDB COMMENT='Facility operating rooms available for internal surgery scheduling.';

INSERT IGNORE INTO operating_rooms
  (organization_id, facility_id, room_code, room_name)
SELECT organization_id, facility_id, room_code, MAX(room_code)
FROM schedule_cases
WHERE room_code IS NOT NULL AND room_code <> ''
GROUP BY organization_id, facility_id, room_code;

CREATE TABLE facility_operating_hours (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  day_of_week TINYINT UNSIGNED NOT NULL COMMENT 'ISO weekday: Monday=1 through Sunday=7, in facility local time.',
  opens_at TIME NOT NULL,
  closes_at TIME NOT NULL,
  effective_from DATE NOT NULL,
  effective_to DATE NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  PRIMARY KEY (id),
  KEY ix_facility_hours_lookup (facility_id, day_of_week, active, effective_from, effective_to),
  CONSTRAINT fk_facility_hours_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_facility_hours_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT chk_facility_hours_weekday CHECK (day_of_week BETWEEN 1 AND 7),
  CONSTRAINT chk_facility_hours_time CHECK (closes_at > opens_at),
  CONSTRAINT chk_facility_hours_dates CHECK (effective_to IS NULL OR effective_to >= effective_from)
) ENGINE=InnoDB COMMENT='Recurring facility opening windows, expressed in the facility time zone.';

CREATE TABLE staff_availability_rules (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  surgeon_id BIGINT UNSIGNED NULL,
  clinical_staff_id BIGINT UNSIGNED NULL,
  day_of_week TINYINT UNSIGNED NOT NULL COMMENT 'ISO weekday: Monday=1 through Sunday=7, in facility local time.',
  available_from TIME NOT NULL,
  available_to TIME NOT NULL,
  effective_from DATE NOT NULL,
  effective_to DATE NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE,
  source_reference VARCHAR(120) NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  KEY ix_staff_availability_surgeon (facility_id, surgeon_id, day_of_week, active, effective_from, effective_to),
  KEY ix_staff_availability_clinical (facility_id, clinical_staff_id, day_of_week, active, effective_from, effective_to),
  CONSTRAINT fk_staff_availability_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_staff_availability_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_staff_availability_surgeon FOREIGN KEY (surgeon_id) REFERENCES surgeons (id),
  CONSTRAINT fk_staff_availability_clinical_staff FOREIGN KEY (clinical_staff_id) REFERENCES clinical_staff (id),
  CONSTRAINT chk_staff_availability_one_person CHECK (
    (surgeon_id IS NOT NULL AND clinical_staff_id IS NULL)
    OR (surgeon_id IS NULL AND clinical_staff_id IS NOT NULL)
  ),
  CONSTRAINT chk_staff_availability_weekday CHECK (day_of_week BETWEEN 1 AND 7),
  CONSTRAINT chk_staff_availability_time CHECK (available_to > available_from),
  CONSTRAINT chk_staff_availability_dates CHECK (effective_to IS NULL OR effective_to >= effective_from)
) ENGINE=InnoDB COMMENT='Recurring staff work/availability windows; no rule means the person is not schedulable.';

CREATE TABLE staff_unavailability (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  surgeon_id BIGINT UNSIGNED NULL,
  clinical_staff_id BIGINT UNSIGNED NULL,
  unavailable_from_utc DATETIME(3) NOT NULL,
  unavailable_to_utc DATETIME(3) NOT NULL,
  reason_code VARCHAR(40) NOT NULL COMMENT 'For example leave, training, personal_block, or administrative_block.',
  note VARCHAR(500) NULL,
  created_by_user_id BIGINT UNSIGNED NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  KEY ix_staff_unavailability_surgeon (facility_id, surgeon_id, unavailable_from_utc, unavailable_to_utc),
  KEY ix_staff_unavailability_clinical (facility_id, clinical_staff_id, unavailable_from_utc, unavailable_to_utc),
  CONSTRAINT fk_staff_unavailability_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_staff_unavailability_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_staff_unavailability_surgeon FOREIGN KEY (surgeon_id) REFERENCES surgeons (id),
  CONSTRAINT fk_staff_unavailability_clinical FOREIGN KEY (clinical_staff_id) REFERENCES clinical_staff (id),
  CONSTRAINT fk_staff_unavailability_user FOREIGN KEY (created_by_user_id) REFERENCES users (id),
  CONSTRAINT chk_staff_unavailability_one_person CHECK (
    (surgeon_id IS NOT NULL AND clinical_staff_id IS NULL)
    OR (surgeon_id IS NULL AND clinical_staff_id IS NOT NULL)
  ),
  CONSTRAINT chk_staff_unavailability_times CHECK (unavailable_to_utc > unavailable_from_utc)
) ENGINE=InnoDB COMMENT='Dated staff leave and blocked time, stored as UTC intervals.';

CREATE TABLE operating_room_blocks (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  operating_room_id BIGINT UNSIGNED NOT NULL,
  blocked_from_utc DATETIME(3) NOT NULL,
  blocked_to_utc DATETIME(3) NOT NULL,
  reason_code VARCHAR(40) NOT NULL COMMENT 'For example maintenance, cleaning, or administrative_block.',
  note VARCHAR(500) NULL,
  created_by_user_id BIGINT UNSIGNED NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  KEY ix_room_block_interval (operating_room_id, blocked_from_utc, blocked_to_utc),
  CONSTRAINT fk_room_block_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_room_block_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_room_block_room FOREIGN KEY (operating_room_id) REFERENCES operating_rooms (id),
  CONSTRAINT fk_room_block_user FOREIGN KEY (created_by_user_id) REFERENCES users (id),
  CONSTRAINT chk_room_block_times CHECK (blocked_to_utc > blocked_from_utc)
) ENGINE=InnoDB COMMENT='Room maintenance and other unavailable UTC intervals.';

ALTER TABLE case_staffing_options
  ADD COLUMN proposed_start_utc DATETIME(3) NULL
    COMMENT 'Candidate case start time; null for legacy options until re-evaluated.'
    AFTER schedule_case_id,
  ADD COLUMN proposed_end_utc DATETIME(3) NULL
    COMMENT 'Candidate case end time.'
    AFTER proposed_start_utc,
  ADD COLUMN operating_room_id BIGINT UNSIGNED NULL
    COMMENT 'Candidate room; null for legacy options until re-evaluated.'
    AFTER proposed_end_utc,
  ADD CONSTRAINT fk_staffing_option_room FOREIGN KEY (operating_room_id) REFERENCES operating_rooms (id),
  ADD CONSTRAINT chk_staffing_option_times CHECK (
    proposed_end_utc IS NULL OR proposed_start_utc IS NULL OR proposed_end_utc > proposed_start_utc
  );

ALTER TABLE schedule_cases
  ADD COLUMN operating_room_id BIGINT UNSIGNED NULL
    COMMENT 'Selected internal operating room; room_code remains for source-system compatibility.'
    AFTER selected_staffing_option_id,
  ADD CONSTRAINT fk_case_operating_room FOREIGN KEY (operating_room_id) REFERENCES operating_rooms (id);

UPDATE schedule_cases AS sc
JOIN operating_rooms AS room
  ON room.facility_id = sc.facility_id AND room.room_code = sc.room_code
SET sc.operating_room_id = room.id
WHERE sc.room_code IS NOT NULL AND sc.room_code <> '';

CREATE TABLE room_reservations (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  schedule_case_id BIGINT UNSIGNED NOT NULL,
  staffing_option_id BIGINT UNSIGNED NULL COMMENT 'NULL for pre-existing schedule entries imported during migration.',
  operating_room_id BIGINT UNSIGNED NOT NULL,
  reservation_status_id SMALLINT UNSIGNED NOT NULL,
  reserved_from_utc DATETIME(3) NOT NULL,
  reserved_to_utc DATETIME(3) NOT NULL,
  hold_expires_at DATETIME(3) NULL COMMENT 'Optional expiration for temporary held reservations.',
  created_by_user_id BIGINT UNSIGNED NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  KEY ix_room_reservation_conflict (operating_room_id, reservation_status_id, reserved_from_utc, reserved_to_utc),
  KEY ix_room_reservation_case (schedule_case_id, reservation_status_id),
  CONSTRAINT fk_room_reservation_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_room_reservation_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_room_reservation_case FOREIGN KEY (schedule_case_id) REFERENCES schedule_cases (id),
  CONSTRAINT fk_room_reservation_option FOREIGN KEY (staffing_option_id) REFERENCES case_staffing_options (id),
  CONSTRAINT fk_room_reservation_room FOREIGN KEY (operating_room_id) REFERENCES operating_rooms (id),
  CONSTRAINT fk_room_reservation_status FOREIGN KEY (reservation_status_id) REFERENCES ref_schedule_reservation_statuses (id),
  CONSTRAINT fk_room_reservation_user FOREIGN KEY (created_by_user_id) REFERENCES users (id),
  CONSTRAINT chk_room_reservation_times CHECK (reserved_to_utc > reserved_from_utc)
) ENGINE=InnoDB COMMENT='Held/confirmed room time for a selected candidate option, including setup/turnover buffer.';

INSERT INTO room_reservations
  (organization_id, facility_id, schedule_case_id, staffing_option_id,
   operating_room_id, reservation_status_id, reserved_from_utc, reserved_to_utc)
SELECT sc.organization_id, sc.facility_id, sc.id, NULL, room.id, status.id,
       sc.scheduled_start_utc,
       DATE_ADD(sc.scheduled_end_utc, INTERVAL room.turnover_minutes MINUTE)
FROM schedule_cases AS sc
JOIN ref_case_statuses AS case_status ON case_status.id = sc.case_status_id
JOIN operating_rooms AS room ON room.id = sc.operating_room_id
JOIN ref_schedule_reservation_statuses AS status ON status.code = 'confirmed'
WHERE case_status.code IN ('scheduled', 'confirmed', 'in_progress')
  AND sc.scheduled_end_utc IS NOT NULL;

CREATE TABLE case_staff_reservations (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  organization_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  schedule_case_id BIGINT UNSIGNED NOT NULL,
  staffing_option_id BIGINT UNSIGNED NULL COMMENT 'NULL for pre-existing schedule entries imported during migration.',
  staffing_option_member_id BIGINT UNSIGNED NULL,
  surgeon_id BIGINT UNSIGNED NULL,
  clinical_staff_id BIGINT UNSIGNED NULL,
  labor_role_id SMALLINT UNSIGNED NOT NULL,
  reservation_status_id SMALLINT UNSIGNED NOT NULL,
  reserved_from_utc DATETIME(3) NOT NULL,
  reserved_to_utc DATETIME(3) NOT NULL,
  hold_expires_at DATETIME(3) NULL COMMENT 'Optional expiration for temporary held reservations.',
  created_by_user_id BIGINT UNSIGNED NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (id),
  KEY ix_staff_reservation_surgeon_conflict (surgeon_id, reservation_status_id, reserved_from_utc, reserved_to_utc),
  KEY ix_staff_reservation_clinical_conflict (clinical_staff_id, reservation_status_id, reserved_from_utc, reserved_to_utc),
  KEY ix_staff_reservation_case (schedule_case_id, reservation_status_id),
  CONSTRAINT fk_case_staff_reservation_org FOREIGN KEY (organization_id) REFERENCES organizations (id),
  CONSTRAINT fk_case_staff_reservation_facility FOREIGN KEY (facility_id) REFERENCES facilities (id),
  CONSTRAINT fk_case_staff_reservation_case FOREIGN KEY (schedule_case_id) REFERENCES schedule_cases (id),
  CONSTRAINT fk_case_staff_reservation_option FOREIGN KEY (staffing_option_id) REFERENCES case_staffing_options (id),
  CONSTRAINT fk_case_staff_reservation_member FOREIGN KEY (staffing_option_member_id) REFERENCES case_staffing_option_members (id),
  CONSTRAINT fk_case_staff_reservation_surgeon FOREIGN KEY (surgeon_id) REFERENCES surgeons (id),
  CONSTRAINT fk_case_staff_reservation_clinical FOREIGN KEY (clinical_staff_id) REFERENCES clinical_staff (id),
  CONSTRAINT fk_case_staff_reservation_role FOREIGN KEY (labor_role_id) REFERENCES ref_labor_roles (id),
  CONSTRAINT fk_case_staff_reservation_status FOREIGN KEY (reservation_status_id) REFERENCES ref_schedule_reservation_statuses (id),
  CONSTRAINT fk_case_staff_reservation_user FOREIGN KEY (created_by_user_id) REFERENCES users (id),
  CONSTRAINT chk_case_staff_reservation_one_person CHECK (
    (surgeon_id IS NOT NULL AND clinical_staff_id IS NULL AND staffing_option_member_id IS NULL)
    OR (surgeon_id IS NULL AND clinical_staff_id IS NOT NULL)
  ),
  CONSTRAINT chk_case_staff_reservation_times CHECK (reserved_to_utc > reserved_from_utc)
) ENGINE=InnoDB COMMENT='Held/confirmed UTC time for each surgeon or support-staff member assigned to a case.';

INSERT INTO case_staff_reservations
  (organization_id, facility_id, schedule_case_id, staffing_option_id,
   surgeon_id, labor_role_id, reservation_status_id, reserved_from_utc,
   reserved_to_utc)
SELECT sc.organization_id, sc.facility_id, sc.id, NULL, sc.surgeon_id,
       role.id, status.id, sc.scheduled_start_utc, sc.scheduled_end_utc
FROM schedule_cases AS sc
JOIN ref_case_statuses AS case_status ON case_status.id = sc.case_status_id
JOIN ref_labor_roles AS role ON role.code = 'surgeon'
JOIN ref_schedule_reservation_statuses AS status ON status.code = 'confirmed'
WHERE case_status.code IN ('scheduled', 'confirmed', 'in_progress')
  AND sc.scheduled_end_utc IS NOT NULL;

ALTER TABLE case_staffing_options
  MODIFY COLUMN availability_source VARCHAR(100) NOT NULL
    COMMENT 'Internal scheduling service that evaluated the facility hours, staff rules, blocks, and reservations.',
  MODIFY COLUMN availability_reference VARCHAR(120) NULL
    COMMENT 'Optional internal evaluation/request identifier.',
  MODIFY COLUMN proposed_start_utc DATETIME(3) NULL
    COMMENT 'Candidate case start time; evaluated in facility local operating hours.',
  MODIFY COLUMN proposed_end_utc DATETIME(3) NULL
    COMMENT 'Candidate case end time.';

ALTER TABLE case_staffing_option_members
  MODIFY COLUMN availability_source VARCHAR(100) NOT NULL
    COMMENT 'Internal scheduling service that evaluated staff rules, blocks, and reservations.',
  MODIFY COLUMN availability_reference VARCHAR(120) NULL
    COMMENT 'Optional internal evaluation/request identifier.';

UPDATE case_staffing_options
SET option_status_id = (SELECT id FROM ref_staffing_option_statuses WHERE code = 'stale'),
    surgeon_availability_status_id = (SELECT id FROM ref_staff_availability_statuses WHERE code = 'unknown');

UPDATE case_staffing_option_members
SET availability_status_id = (SELECT id FROM ref_staff_availability_statuses WHERE code = 'unknown');
