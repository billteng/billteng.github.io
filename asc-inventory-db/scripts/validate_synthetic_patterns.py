#!/usr/bin/env python3
"""Validate the deterministic surgeon/item over- and under-use demo in MariaDB."""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path


PROJECT_ROOT = Path(__file__).resolve().parents[1]
ORG_CODE = "SYNTHETIC-ASC-500"

COUNTS_SQL = f"""
SELECT COUNT(DISTINCT c.id), COUNT(DISTINCT CONCAT(c.id, ':', usage_row.id))
FROM schedule_cases AS c
JOIN organizations AS org ON org.id = c.organization_id
LEFT JOIN case_supply_usage AS usage_row ON usage_row.schedule_case_id = c.id
WHERE org.external_id = '{ORG_CODE}'
  AND c.external_case_id LIKE 'SYN-CASE-%';
"""

PATTERN_SQL = f"""
SELECT surgeon.surgeon_code, item.item_code,
       COUNT(*) AS case_item_count,
       ROUND(AVG(usage_row.used_quantity - usage_row.expected_quantity), 3) AS avg_delta,
       SUM(usage_row.used_quantity > usage_row.expected_quantity) AS over_expected_cases,
       SUM(usage_row.used_quantity < usage_row.expected_quantity) AS under_expected_cases
FROM case_supply_usage AS usage_row
JOIN schedule_cases AS c ON c.id = usage_row.schedule_case_id
JOIN organizations AS org ON org.id = c.organization_id
JOIN surgeons AS surgeon ON surgeon.id = c.surgeon_id
JOIN supply_items AS item ON item.id = usage_row.item_id
WHERE org.external_id = '{ORG_CODE}'
  AND c.external_case_id LIKE 'SYN-CASE-%'
GROUP BY surgeon.surgeon_code, item.item_code
ORDER BY avg_delta DESC, surgeon.surgeon_code, item.item_code;
"""


def run_query(sql: str) -> list[str]:
    command = [
        "docker-compose",
        "exec",
        "-T",
        "db",
        "sh",
        "-c",
        'mariadb -u"$MARIADB_USER" -p"$MARIADB_PASSWORD" --batch --skip-column-names asc_inventory',
    ]
    result = subprocess.run(
        command,
        input=sql,
        text=True,
        capture_output=True,
        cwd=PROJECT_ROOT,
        check=False,
    )
    if result.returncode:
        raise RuntimeError(result.stderr.strip() or "MariaDB query failed")
    return [line for line in result.stdout.splitlines() if line.strip()]


def main() -> int:
    try:
        counts = run_query(COUNTS_SQL)
        if len(counts) != 1:
            raise RuntimeError("Expected one synthetic case count row")
        case_count, usage_count = map(int, counts[0].split("\t"))
        if case_count != 500 or usage_count != 3000:
            raise RuntimeError(
                f"Expected 500 cases and 3000 case-item rows; found {case_count} and {usage_count}"
            )

        rows = run_query(PATTERN_SQL)
        results: dict[tuple[str, str], tuple[int, float, int, int]] = {}
        for row in rows:
            surgeon, item, count, avg_delta, over_count, under_count = row.split("\t")
            results[(surgeon, item)] = (
                int(count),
                float(avg_delta),
                int(over_count),
                int(under_count),
            )

        expected_patterns = {
            ("SYN-SUR-01", "SYN-ITEM-GLOVE"): 1.0,
            ("SYN-SUR-02", "SYN-ITEM-GLOVE"): 1.0,
            ("SYN-SUR-03", "SYN-ITEM-GAUZE"): -1.0,
            ("SYN-SUR-04", "SYN-ITEM-GAUZE"): -1.0,
        }
        for key, expected_delta in expected_patterns.items():
            if key not in results:
                raise RuntimeError(f"Missing expected surgeon/item pattern: {key}")
            count, avg_delta, over_count, under_count = results[key]
            if count < 60 or avg_delta != expected_delta:
                raise RuntimeError(
                    f"Pattern {key} failed: cases={count}, average delta={avg_delta}, "
                    f"over={over_count}, under={under_count}; expected at least 60 cases "
                    f"and average delta {expected_delta}"
                )

        print(f"PASS: {case_count} synthetic cases; {usage_count} case-item usage rows.")
        print("Verified persistent item-use patterns (used minus preference-card expected):")
        for key, expected_delta in expected_patterns.items():
            count, avg_delta, over_count, under_count = results[key]
            direction = "over-use" if expected_delta > 0 else "under-use"
            print(
                f"  {key[0]} / {key[1]}: {direction}; {count} cases; "
                f"average delta {avg_delta:+.3f}; over={over_count}; under={under_count}"
            )

        print("Top over-use surgeon/item combinations:")
        for row in rows[:5]:
            surgeon, item, count, avg_delta, over_count, under_count = row.split("\t")
            print(f"  {surgeon} / {item}: avg delta {float(avg_delta):+.3f} across {count} cases")
        print("Top under-use surgeon/item combinations:")
        for row in reversed(rows[-5:]):
            surgeon, item, count, avg_delta, over_count, under_count = row.split("\t")
            print(f"  {surgeon} / {item}: avg delta {float(avg_delta):+.3f} across {count} cases")
        print("Validation uses synthetic data only; this is not clinical guidance.")
        return 0
    except (OSError, RuntimeError, ValueError) as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
