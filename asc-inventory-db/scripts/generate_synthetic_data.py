#!/usr/bin/env python3
"""Emit deterministic, fictitious 500-case surgical history as MariaDB SQL."""

from __future__ import annotations

import argparse
import random
import sys
from datetime import date, datetime, time, timedelta, timezone
from typing import TextIO
from zoneinfo import ZoneInfo


ORGANIZATION_CODE = "SYNTHETIC-ASC-500"
FACILITY_CODE = "SYNTH-ASC"
CASE_COUNT = 500

SURGEONS = [
    ("SYN-SUR-01", "Dr. Avery Example"),
    ("SYN-SUR-02", "Dr. Blair Example"),
    ("SYN-SUR-03", "Dr. Casey Example"),
    ("SYN-SUR-04", "Dr. Devon Example"),
    ("SYN-SUR-05", "Dr. Ellis Example"),
    ("SYN-SUR-06", "Dr. Finley Example"),
    ("SYN-SUR-07", "Dr. Gray Example"),
    ("SYN-SUR-08", "Dr. Harper Example"),
]

PROCEDURES = [
    ("SYN-PROC-01", "Synthetic arthroscopy", "ORTHO"),
    ("SYN-PROC-02", "Synthetic joint repair", "ORTHO"),
    ("SYN-PROC-03", "Synthetic endoscopy", "ENT"),
    ("SYN-PROC-04", "Synthetic soft-tissue excision", "GENERAL"),
]

ITEMS = [
    ("SYN-ITEM-GLOVE", "Synthetic sterile gloves", "protective_equipment", 3, 0.85),
    ("SYN-ITEM-GAUZE", "Synthetic gauze pack", "consumable", 4, 1.25),
    ("SYN-ITEM-SUTURE", "Synthetic suture pack", "consumable", 2, 8.50),
    ("SYN-ITEM-DRAPE", "Synthetic sterile drape", "consumable", 1, 12.00),
    ("SYN-ITEM-CANNULA", "Synthetic cannula", "consumable", 1, 18.00),
    ("SYN-ITEM-DRESSING", "Synthetic dressing", "consumable", 2, 2.75),
]

AGE_BANDS = ["18_34", "35_49", "50_64", "65_plus"]
PROCEDURE_MINUTES = [90, 120, 75, 60]


def sql_string(value: str) -> str:
    return "'" + value.replace("\\", "\\\\").replace("'", "''") + "'"


def sql_datetime(value: datetime) -> str:
    return sql_string(value.strftime("%Y-%m-%d %H:%M:%S.000"))


def next_weekday(current: date) -> date:
    while current.weekday() >= 5:
        current += timedelta(days=1)
    return current


def case_rows(seed: int, count: int) -> list[tuple[object, ...]]:
    rng = random.Random(seed)
    rows = []
    current_day = date(2025, 1, 6)
    facility_zone = ZoneInfo("America/Los_Angeles")
    surgeon_count = len(SURGEONS)
    procedure_count = len(PROCEDURES)

    for case_number in range(1, count + 1):
        current_day = next_weekday(current_day)
        slot_number = (case_number - 1) % 2
        if slot_number == 0 and case_number > 1:
            current_day += timedelta(days=1)
            current_day = next_weekday(current_day)
        local_start = datetime.combine(
            current_day,
            time(7, 30) if slot_number == 0 else time(12, 0),
            tzinfo=facility_zone,
        )
        scheduled_start = local_start.astimezone(timezone.utc)
        surgeon_index = (case_number - 1) % surgeon_count
        procedure_index = ((case_number - 1) * 5 + (case_number - 1) // surgeon_count) % procedure_count
        planned_minutes = PROCEDURE_MINUTES[procedure_index] + rng.choice([-15, 0, 0, 15])
        actual_start = scheduled_start + timedelta(minutes=rng.choice([0, 0, 5, 10]))
        actual_minutes = max(30, planned_minutes + rng.choice([-20, -10, 0, 10, 20]))
        room_code = "SYN-OR-1" if slot_number == 0 else "SYN-OR-2"
        rows.append(
            (
                case_number,
                SURGEONS[surgeon_index][0],
                PROCEDURES[procedure_index][0],
                AGE_BANDS[(case_number + rng.randrange(len(AGE_BANDS))) % len(AGE_BANDS)],
                sql_datetime(scheduled_start),
                sql_datetime(scheduled_start + timedelta(minutes=planned_minutes)),
                sql_datetime(actual_start),
                sql_datetime(actual_start + timedelta(minutes=actual_minutes)),
                room_code,
            )
        )
    return rows


def usage_rows(seed: int, count: int) -> list[tuple[int, str, int, int, int, int, int, float]]:
    rng = random.Random(seed ^ 0x5A5A5A5A)
    results = []
    item_codes = [item[0] for item in ITEMS]
    expected_by_item = {item[0]: item[3] for item in ITEMS}
    costs_by_item = {item[0]: item[4] for item in ITEMS}

    for case_number in range(1, count + 1):
        surgeon_index = (case_number - 1) % len(SURGEONS)
        for item_code in item_codes:
            expected = expected_by_item[item_code]
            if item_code == "SYN-ITEM-GLOVE" and surgeon_index in (0, 1):
                used = expected + 1
            elif item_code == "SYN-ITEM-GAUZE" and surgeon_index in (2, 3):
                used = expected - 1
            else:
                used = max(0, expected + rng.choice([-1, 0, 0, 0, 1]))
            wasted = 1 if rng.randrange(20) == 0 else 0
            returned = rng.randrange(3)
            issued = used + wasted + returned
            results.append(
                (case_number, item_code, expected, issued, used, wasted, returned, costs_by_item[item_code])
            )
    return results


def emit_sql(seed: int, count: int, output: TextIO) -> None:
    output.write(
        "-- Deterministic synthetic data; no real patients or personnel.\n"
        f"-- generator_version=1 seed={seed} cases={count}\n"
        "USE asc_inventory;\n"
        "SET NAMES utf8mb4;\n"
        "START TRANSACTION;\n"
        f"INSERT IGNORE INTO organizations (organization_name, external_id) VALUES "
        f"('Synthetic ASC Test Organization', {sql_string(ORGANIZATION_CODE)});\n"
        f"SET @syn_org = (SELECT id FROM organizations WHERE external_id = {sql_string(ORGANIZATION_CODE)});\n"
        f"INSERT IGNORE INTO facilities (organization_id, facility_code, facility_name, time_zone, address_region) "
        f"VALUES (@syn_org, {sql_string(FACILITY_CODE)}, 'Synthetic ASC', 'America/Los_Angeles', 'Synthetic');\n"
        f"SET @syn_facility = (SELECT id FROM facilities WHERE organization_id=@syn_org AND facility_code={sql_string(FACILITY_CODE)});\n"
    )

    for specialty_code, specialty_name in (
        ("ORTHO", "Synthetic Orthopedics"),
        ("ENT", "Synthetic ENT"),
        ("GENERAL", "Synthetic General Surgery"),
    ):
        output.write(
            "INSERT IGNORE INTO specialties (organization_id, specialty_code, specialty_name) "
            f"VALUES (@syn_org, {sql_string(specialty_code)}, {sql_string(specialty_name)});\n"
        )

    for surgeon_code, display_name in SURGEONS:
        output.write(
            "INSERT IGNORE INTO surgeons (organization_id, surgeon_code, display_name) "
            f"VALUES (@syn_org, {sql_string(surgeon_code)}, {sql_string(display_name)});\n"
            f"SET @surgeon_{surgeon_code[-2:]} = (SELECT id FROM surgeons WHERE organization_id=@syn_org AND surgeon_code={sql_string(surgeon_code)});\n"
        )

    for procedure_code, procedure_name, specialty_code in PROCEDURES:
        output.write(
            "INSERT IGNORE INTO procedures (organization_id, specialty_id, procedure_code, procedure_name) "
            f"SELECT @syn_org, id, {sql_string(procedure_code)}, {sql_string(procedure_name)} "
            f"FROM specialties WHERE organization_id=@syn_org AND specialty_code={sql_string(specialty_code)};\n"
            f"SET @procedure_{procedure_code[-2:]} = (SELECT id FROM procedures WHERE organization_id=@syn_org AND procedure_code={sql_string(procedure_code)});\n"
        )

    for item_code, item_name, category, _expected, _cost in ITEMS:
        output.write(
            "INSERT IGNORE INTO supply_items "
            "(organization_id, item_category_id, base_unit_id, item_code, item_name, track_lot, track_expiration) "
            "SELECT @syn_org, category.id, unit.id, "
            f"{sql_string(item_code)}, {sql_string(item_name)}, FALSE, FALSE "
            "FROM ref_item_categories AS category "
            "JOIN ref_unit_of_measures AS unit ON unit.code='each' "
            f"WHERE category.code={sql_string(category)};\n"
            f"SET @item_{item_code.removeprefix('SYN-ITEM-')} = "
            f"(SELECT id FROM supply_items WHERE organization_id=@syn_org AND item_code={sql_string(item_code)});\n"
        )

    for surgeon_code, _display_name in SURGEONS:
        surgeon_var = f"@surgeon_{surgeon_code[-2:]}"
        for procedure_code, _procedure_name, _specialty in PROCEDURES:
            procedure_var = f"@procedure_{procedure_code[-2:]}"
            card_name = f"{surgeon_code}-{procedure_code}"
            output.write(
                "INSERT IGNORE INTO preference_cards "
                "(organization_id, facility_id, surgeon_id, procedure_id, card_name) "
                f"VALUES (@syn_org, @syn_facility, {surgeon_var}, {procedure_var}, {sql_string(card_name)});\n"
                "INSERT IGNORE INTO preference_card_revisions "
                "(organization_id, preference_card_id, revision_number, revision_status_id, effective_from, source_type_id, change_summary) "
                "SELECT @syn_org, card.id, 1, status.id, '2024-01-01', source.id, 'Synthetic baseline preference card.' "
                "FROM preference_cards AS card "
                "JOIN ref_preference_revision_statuses AS status ON status.code='active' "
                "JOIN ref_preference_card_source_types AS source ON source.code='manual' "
                f"WHERE card.organization_id=@syn_org AND card.surgeon_id={surgeon_var} "
                f"AND card.procedure_id={procedure_var} AND card.card_name={sql_string(card_name)};\n"
            )
            for item_code, _item_name, _category, expected, _cost in ITEMS:
                output.write(
                    "INSERT IGNORE INTO preference_card_lines "
                    "(organization_id, revision_id, item_id, expected_quantity, unit_id, units_per_line_unit, required) "
                    "SELECT @syn_org, revision.id, item.id, "
                    f"{expected}.0000, unit.id, 1.0000, TRUE "
                    "FROM preference_cards AS card "
                    "JOIN preference_card_revisions AS revision ON revision.preference_card_id=card.id AND revision.revision_number=1 "
                    "JOIN supply_items AS item ON item.organization_id=@syn_org "
                    f"AND item.item_code={sql_string(item_code)} "
                    "JOIN ref_unit_of_measures AS unit ON unit.code='each' "
                    f"WHERE card.organization_id=@syn_org AND card.surgeon_id={surgeon_var} "
                    f"AND card.procedure_id={procedure_var} AND card.card_name={sql_string(card_name)};\n"
                )

    output.write(
        "INSERT IGNORE INTO operating_rooms (organization_id, facility_id, room_code, room_name) VALUES\n"
        "  (@syn_org, @syn_facility, 'SYN-OR-1', 'Synthetic OR 1'),\n"
        "  (@syn_org, @syn_facility, 'SYN-OR-2', 'Synthetic OR 2');\n"
        "CREATE TEMPORARY TABLE synthetic_case_rows (\n"
        "  case_number SMALLINT UNSIGNED NOT NULL PRIMARY KEY,\n"
        "  surgeon_code VARCHAR(40) NOT NULL,\n"
        "  procedure_code VARCHAR(40) NOT NULL,\n"
        "  age_band_code VARCHAR(32) NOT NULL,\n"
        "  scheduled_start_utc DATETIME(3) NOT NULL,\n"
        "  scheduled_end_utc DATETIME(3) NOT NULL,\n"
        "  actual_start_utc DATETIME(3) NOT NULL,\n"
        "  actual_end_utc DATETIME(3) NOT NULL,\n"
        "  room_code VARCHAR(40) NOT NULL\n"
        ") ENGINE=MEMORY;\n"
    )
    rows = case_rows(seed, count)
    for offset in range(0, len(rows), 100):
        batch = rows[offset : offset + 100]
        output.write("INSERT INTO synthetic_case_rows VALUES\n")
        output.write(
            ",\n".join(
                "(" + ", ".join(
                    [str(row[0]), sql_string(str(row[1])), sql_string(str(row[2])),
                     sql_string(str(row[3])), str(row[4]), str(row[5]), str(row[6]), str(row[7]),
                     sql_string(str(row[8]))]
                ) + ")"
                for row in batch
            )
            + ";\n"
        )

    output.write(
        "INSERT IGNORE INTO schedule_cases "
        "(organization_id, facility_id, surgeon_id, procedure_id, operating_room_id, case_status_id, external_case_id, "
        "patient_age_band_id, scheduled_start_utc, scheduled_end_utc, actual_start_utc, actual_end_utc, "
        "room_code, source_system) "
        "SELECT @syn_org, @syn_facility, surgeon.id, proc.id, room.id, status.id, "
        "CONCAT('SYN-CASE-', LPAD(source.case_number, 4, '0')), age_band.id, "
        "source.scheduled_start_utc, source.scheduled_end_utc, source.actual_start_utc, source.actual_end_utc, "
        "source.room_code, 'Synthetic generator v1' "
        "FROM synthetic_case_rows AS source "
        "JOIN surgeons AS surgeon ON surgeon.organization_id=@syn_org AND surgeon.surgeon_code=source.surgeon_code "
        "JOIN procedures AS proc ON proc.organization_id=@syn_org AND proc.procedure_code=source.procedure_code "
        "JOIN operating_rooms AS room ON room.facility_id=@syn_facility AND room.room_code=source.room_code "
        "JOIN ref_case_statuses AS status ON status.code='completed' "
        "JOIN ref_age_bands AS age_band ON age_band.code=source.age_band_code;\n"
    )

    output.write(
        "CREATE TEMPORARY TABLE synthetic_usage_rows (\n"
        "  case_number SMALLINT UNSIGNED NOT NULL,\n"
        "  item_code VARCHAR(60) NOT NULL,\n"
        "  expected_quantity DECIMAL(14,4) NOT NULL,\n"
        "  issued_quantity DECIMAL(14,4) NOT NULL,\n"
        "  used_quantity DECIMAL(14,4) NOT NULL,\n"
        "  wasted_quantity DECIMAL(14,4) NOT NULL,\n"
        "  returned_quantity DECIMAL(14,4) NOT NULL,\n"
        "  unit_cost DECIMAL(12,4) NOT NULL,\n"
        "  PRIMARY KEY (case_number, item_code)\n"
        ") ENGINE=MEMORY;\n"
    )
    usages = usage_rows(seed, count)
    for offset in range(0, len(usages), 250):
        batch = usages[offset : offset + 250]
        output.write("INSERT INTO synthetic_usage_rows VALUES\n")
        output.write(
            ",\n".join(
                "(" + ", ".join(
                    [str(row[0]), sql_string(row[1]), f"{row[2]}.0000", f"{row[3]}.0000",
                     f"{row[4]}.0000", f"{row[5]}.0000", f"{row[6]}.0000", f"{row[7]:.4f}"]
                ) + ")"
                for row in batch
            )
            + ";\n"
        )

    output.write(
        "INSERT IGNORE INTO case_supply_usage "
        "(organization_id, schedule_case_id, item_id, preference_card_line_id, expected_quantity, "
        "issued_quantity, used_quantity, wasted_quantity, returned_quantity, unit_cost, reconciled_at) "
        "SELECT @syn_org, case_row.id, item.id, card_line.id, usage_row.expected_quantity, usage_row.issued_quantity, "
        "usage_row.used_quantity, usage_row.wasted_quantity, usage_row.returned_quantity, usage_row.unit_cost, case_row.actual_end_utc "
        "FROM synthetic_usage_rows AS usage_row "
        "JOIN schedule_cases AS case_row ON case_row.organization_id=@syn_org "
        "AND case_row.external_case_id=CONCAT('SYN-CASE-', LPAD(usage_row.case_number, 4, '0')) "
        "JOIN supply_items AS item ON item.organization_id=@syn_org AND item.item_code=usage_row.item_code "
        "JOIN preference_cards AS card ON card.organization_id=@syn_org "
        "AND card.surgeon_id=case_row.surgeon_id AND card.procedure_id=case_row.procedure_id "
        "JOIN preference_card_revisions AS revision ON revision.preference_card_id=card.id AND revision.revision_number=1 "
        "JOIN preference_card_lines AS card_line ON card_line.revision_id=revision.id AND card_line.item_id=item.id;\n"
    )

    for event_code, quantity_column in (
        ("used", "used_quantity"),
        ("wasted", "wasted_quantity"),
        ("returned", "returned_quantity"),
    ):
        output.write(
            "INSERT IGNORE INTO supply_usage_events "
            "(organization_id, case_supply_usage_id, event_type_id, quantity, source_event_id, "
            "occurred_at, source_system) "
            f"SELECT @syn_org, summary.id, event_type.id, usage_row.{quantity_column}, "
            f"CONCAT('SYN-EVENT-', usage_row.case_number, '-', usage_row.item_code, '-', {sql_string(event_code)}), "
            "case_row.actual_end_utc, 'Synthetic generator v1' "
            "FROM synthetic_usage_rows AS usage_row "
            "JOIN schedule_cases AS case_row ON case_row.organization_id=@syn_org "
            "AND case_row.external_case_id=CONCAT('SYN-CASE-', LPAD(usage_row.case_number, 4, '0')) "
            "JOIN supply_items AS item ON item.organization_id=@syn_org AND item.item_code=usage_row.item_code "
            "JOIN case_supply_usage AS summary ON summary.schedule_case_id=case_row.id AND summary.item_id=item.id "
            "JOIN ref_usage_event_types AS event_type ON event_type.code="
            f"{sql_string(event_code)} "
            f"WHERE usage_row.{quantity_column} > 0;\n"
        )

    output.write("COMMIT;\n")
    output.write("DROP TEMPORARY TABLE IF EXISTS synthetic_usage_rows;\n")
    output.write("DROP TEMPORARY TABLE IF EXISTS synthetic_case_rows;\n")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seed", type=int, default=20251227, help="PRNG seed (default: 20251227)")
    parser.add_argument("--cases", type=int, default=CASE_COUNT, help=f"number of synthetic cases (default: {CASE_COUNT})")
    args = parser.parse_args()
    if args.cases < 1 or args.cases > 500:
        parser.error("--cases must be between 1 and 500")
    emit_sql(args.seed, args.cases, sys.stdout)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
