# ASC Inventory Optimization database

MariaDB-first relational data foundation for surgery schedules, preference cards,
inventory, actual case consumption, replenishment, and auditable AI-assisted
optimization.

## Contents

- `sql/001_schema.sql` — tables, keys, constraints, indexes, and inline table/column comments.
- `sql/002_reference_data.sql` — initial lookup values used by the schema.
- `sql/003_case_costing.sql` — per-case estimate, labor rate, margin, and actual-cost tables.
- `sql/004_staffing_cost_optimization.sql` — individual staff rates, credentials, and candidate team options.
- `sql/005_internal_scheduler.sql` — operating-room calendars, staff availability, time-off, reservations, and internal scheduling options.
- `sql/006_security_authorization.sql` — OIDC identity links, RBAC permissions, access/authentication audit, data classifications, retention, and incident metadata.
- `sql/003_demo_data.sql` — deterministic fictitious tenant, surgeon, case, inventory, and AI demo records.
- `scripts/generate_synthetic_data.py` — emits deterministic synthetic surgery data as SQL.
- `scripts/validate_synthetic_patterns.py` — checks generated case count and known surgeon/item use patterns against MariaDB.
- `docker-compose.yml` — local MariaDB service; initializes schema and lookups on first startup.
- `.env.example` — environment-variable template for local Compose use.
- `DATA_DICTIONARY.md` — definitions for every table and column, including lookup tables.
- `PRODUCTION_DESIGN.md` — production target architecture, current IONOS shared-hosting boundary, security gaps, and recovery gates.

**Hosting boundary:** the current IONOS shared-hosting plan is for synthetic/demo
data only. Do not place real patient-linked schedules or case data there.
Review [PRODUCTION_DESIGN.md](./PRODUCTION_DESIGN.md) before selecting a
PHI-capable production environment.

## Run with Docker Compose

From this directory, create a local environment file, replace both placeholder
passwords with strong local-only values, then start the database:

```sh
cp .env.example .env
# Edit .env before starting the service.
docker-compose up -d
docker-compose ps
```

The service binds to `127.0.0.1` only. On the first start, the MariaDB image
executes the mounted SQL files in filename order, creating all tables and
inserting lookup rows, including costing, scheduling, security, and
authorization structures. Initialization scripts run only when the data volume
is empty; restarting preserves the database and does not re-seed it. To change
the host port, set `MARIADB_PORT` in `.env`.

If the database volume already exists, apply the additive costing migration
once:

```sh
docker-compose exec -T db sh -c \
  'mariadb -u"$MARIADB_USER" -p"$MARIADB_PASSWORD" asc_inventory' \
  < sql/003_case_costing.sql
```

This migration creates costing tables and reference data; it does not delete or
rewrite existing records.

Apply the staffing-comparison migration once after the costing migration:

```sh
docker-compose exec -T db sh -c \
  'mariadb -u"$MARIADB_USER" -p"$MARIADB_PASSWORD" asc_inventory' \
  < sql/004_staffing_cost_optimization.sql
```

This adds columns and tables without rewriting existing case or cost records.

Apply the internal scheduler migration once after the staffing-comparison
migration:

```sh
docker-compose exec -T db sh -c \
  'mariadb -u"$MARIADB_USER" -p"$MARIADB_PASSWORD" asc_inventory' \
  < sql/005_internal_scheduler.sql
```

The migration creates room records from existing `schedule_cases.room_code`
values, imports surgeon reservations for scheduled, confirmed, or in-progress
cases with a scheduled end time, and imports room reservations where a room
code is present. Existing candidate availability is changed to `unknown` and
the option marked `stale`, since it was not checked by the internal scheduler.
Review active cases with missing end times and add their support-staff
reservations before relying on conflict checks.

Apply the security/authorization migration once after the internal scheduler
migration:

```sh
docker-compose exec -T db sh -c \
  'mariadb -u"$MARIADB_USER" -p"$MARIADB_PASSWORD" asc_inventory' \
  < sql/006_security_authorization.sql
```

This adds role permissions and security metadata; it does not configure an
identity provider, MFA, database encryption, or audit-log immutability.

## Create the database

Run the SQL files in order with an account permitted to create a database:

```sh
mariadb -u <database-user> -p < sql/001_schema.sql
mariadb -u <database-user> -p asc_inventory < sql/002_reference_data.sql
mariadb -u <database-user> -p asc_inventory < sql/003_case_costing.sql
mariadb -u <database-user> -p asc_inventory < sql/003_demo_data.sql
mariadb -u <database-user> -p asc_inventory < sql/004_staffing_cost_optimization.sql
mariadb -u <database-user> -p asc_inventory < sql/005_internal_scheduler.sql
mariadb -u <database-user> -p asc_inventory < sql/006_security_authorization.sql
```

For manual setup, apply `003_case_costing.sql` before the demo seed, then apply
`004_staffing_cost_optimization.sql`, `005_internal_scheduler.sql`, and
`006_security_authorization.sql`. Compose runs schema SQL files in filename
order during fresh initialization.

The schema targets MariaDB 10.6+ with InnoDB. Table and selected column comments
are also embedded in the SQL. The initial lookup seed is intended for a fresh
database.

## Data flow

1. `schedule_cases` links facility, surgeon, procedure, schedule status, and a
   minimized patient age band.
2. A `preference_cards` record identifies a surgeon/procedure/facility card.
   Its immutable `preference_card_revisions` and `preference_card_lines`
   describe expected supplies.
3. `case_supply_usage` captures the expected quantity snapshot and reconciled
   issued/used/wasted/returned totals for each case and item.
   `supply_usage_events` stores granular actual scans and corrections.
4. `supply_items`, `item_vendors`, `inventory_lots`, and
   `inventory_transactions` support stock, expiration, cost, and lead-time
   optimization. `purchase_orders` and `purchase_order_lines` store ordering
   and receiving commitments.
5. `ai_recommendations` and `ai_recommendation_items` store model outputs,
   supporting inputs, review status, and proposed actions. Chat-backed schedule
   queries are represented by `assistant_conversations` and
   `assistant_messages`.
6. `case_cost_runs` and `case_cost_lines` hold versioned pre-op estimates and
   finalized post-op actuals, with labor rates, inventory costs, overhead, and
   optional realized revenue.
7. The internal scheduler uses room hours, staff work rules, time-off, room
   blocks, and case reservations to evaluate candidate slots and avoid
   double-bookings.

## Per-case cost and margin

The costing migration adds `case_costing_profiles` for effective-dated,
facility/procedure target margins; `labor_cost_rates` and
`procedure_labor_standards` for loaded hourly labor costs and planned staff
minutes; and `case_labor_entries` for actual role-level minutes without
requiring employee identity.

Create an `estimate` run before surgery. Snapshot expected supply lines from
the selected preference-card revision at their current estimated unit cost,
planned labor from the effective procedure labor standards, and any applicable
overhead/other direct costs into `case_cost_lines`. After the case, create an
`actual` run using reconciled supply usage and waste, actual labor minutes, and
other actual costs. Keep each run's quantities and rates as snapshots so later
price/rate changes do not rewrite history. Finalized runs should be immutable;
create a new numbered run to correct or restate one.

`target_margin_rate` is a **gross margin**, not a markup. The suggested price is
calculated as `total_cost / (1 - target_margin_rate)`. For example, a 20% target
margin on $800 cost implies a $1,000 suggested price. Keep `actual_revenue_amount`
separate: actual payer/contract revenue can differ from the suggested price.
When revenue is known, realized margin is
`(actual_revenue_amount - total_cost) / actual_revenue_amount`. A margin of 1.0
is invalid; configure rates below 100% and within your approved policy (for
example, 10%-30%).

The database stores the source detail and snapshots; the application must
calculate line totals, group them into the header totals, select effective
profiles/rates, and finalize each run in a transaction. Inventory cost for an
actual case should include consumed and wasted quantities, not returned
unused stock. This is a costing foundation, not payer billing, reimbursement,
or accounting software.

## Comparing surgeon and support-team costs

Role-level averages alone cannot show the cost difference between two doctors
or two nurses in the same role. The staffing migration adds individual surgeon
and support-staff rates, effective-dated facility/procedure privileges and
qualifications, and `case_staffing_options` with members in
`case_staffing_option_members`. Each candidate includes the preference-card
revision, rate snapshots, and availability check result/reference from the internal scheduling service. A linked estimate run (`case_cost_runs.staffing_option_id`)
can then capture the candidate's own inventory and labor costs.

The internal scheduler uses `facility_operating_hours`,
`staff_availability_rules`, `staff_unavailability`, room blocks, and active
reservations to check proposed slots. Exclude candidates without a currently
valid facility/procedure privilege or role qualification, and anyone who is
not available for the full proposed slot. Among the remaining complete teams,
rank by estimated total cost. The application must validate required roles
and staff counts, verify that rates and credentials are effective on the case
date, and re-check conflicts before confirmation. Treat an unknown or stale
availability check as ineligible.

This is a cost-only ranking **after** those operational eligibility checks; it
does not assess clinical outcomes or determine whether a particular provider
is appropriate for an individual patient's clinical needs. Store the
recommendation reason/rule, present alternatives and cost breakdown to the
admin, and require an authorized human to select an option. On approval, the
application should update the case's selected option, surgeon, room, and time
and create confirmed room/staff reservations in one transaction. Reconcile
actual staffing and actual costs after surgery. Candidate options do not
reserve resources until the admin confirms one.

The schema is the internal scheduler's persistence layer; a scheduling service
and manager UI still need to calculate candidate time slots, check interval
overlaps, and commit bookings. To prevent two concurrent requests from
double-booking a room or person, serialize confirmation by locking the
resource rows in a transaction, then check active reservation overlaps before
inserting reservations. Weekly hours use facility-local time and the
facility's IANA time zone; case and reservation instants are UTC. This
foundation does not replace credentialing workflows or clinical judgment.

## Synthetic 500-case dataset

The generator creates a separate synthetic tenant and exactly 500 completed,
fictitious cases with eight fictitious surgeons, four procedures, six supply
items, preference-card expectations, and item usage events. It creates no real
patient or staff identities. The fixed default seed is `20251227`; output is
repeatable and safe to re-run for the same generated IDs (existing rows are
ignored rather than overwritten). Weekday case slots are generated in the
synthetic facility's local time zone and persisted as UTC.

After the Compose database is healthy, from this directory run:

```sh
python3 scripts/generate_synthetic_data.py \
  | docker-compose exec -T db sh -c \
    'mariadb -u"$MARIADB_USER" -p"$MARIADB_PASSWORD" asc_inventory'
python3 scripts/validate_synthetic_patterns.py
```

Two intentional, stable patterns are embedded to prove the comparison path:
surgeons 01 and 02 use one more glove unit than their card expects on every
case; surgeons 03 and 04 use one fewer gauze unit than expected on every case.
The validator checks all 500 cases, 3,000 case-item summaries, and these
surgeon/item averages in the stored tables. Other item use includes seeded
variation. Do not use synthetic records for clinical or staffing decisions.
Changing the generator seed does not overwrite already inserted case IDs; use
a disposable database when testing a different seed.

## HIPAA/security readiness

The schema provides database structures that support safeguards: external
identity-provider subject mapping without password/token storage,
facility-scoped role/permission assignments, access/authentication audit
metadata, data classification, retention/disposition evidence, and restricted
incident references. Existing schedules, case-linked supply data, chat, and
AI snapshots are classified as sensitive because they may contain or reveal
PHI.

**This project is not production-ready or HIPAA-compliant solely because these
tables exist.** HIPAA readiness is an organization-wide legal, administrative,
physical, and technical program and requires a qualified privacy/security
review. Before real PHI is used, at minimum:

- Integrate a vetted OIDC/SAML identity provider, enforce MFA, lifecycle
  provisioning/deprovisioning, and verify its signed issuer/audience/claims.
  `users`, `user_identities`, memberships, and permissions store identity and
  authorization metadata; they do not authenticate users or enforce grants.
- Enforce tenant/facility and permission checks in every API and data query;
  enforce least-privilege DB accounts, separate audit-writing access, and
  prevent application identities from altering/deleting audit evidence.
- Configure and test TLS in transit and encryption at rest for database files,
  backups, replicas, and logs; manage and rotate encryption keys in a separate
  KMS/HSM. The local Compose service intentionally does not configure these.
- Deliver access and authentication events to a protected, monitored,
  tamper-resistant audit service/SIEM with approved retention, incident
  response, and periodic access reviews. Database tables alone are mutable by
  sufficiently privileged operators.
- Approve data-retention rules and deletion/de-identification jobs, legal
  holds, backup expiry, disaster recovery, and breach response operationally;
  verify the recorded disposition events against actual deletion.
- Review vendors and any LLM/data processor for permitted use and required
  agreements (including BAAs where applicable); minimize prompt content and
  verify no PHI is sent to unapproved systems.
- Complete risk analysis, workforce training, policies, physical safeguards,
  monitoring, penetration testing, and validation with qualified counsel and
  security/privacy officers.

Keep demo and generated records in a non-production environment. The `details`
and JSON fields in messages, audit, and AI records must never be treated as
safe storage for arbitrary PHI.

The selected hosting constraint for this project is IONOS shared hosting with
synthetic/demo data only. Real clinic data requires a separately reviewed
hosting product with the required agreements and controls; see
[PRODUCTION_DESIGN.md](./PRODUCTION_DESIGN.md). A pseudonymous patient/case
token does not by itself make linked schedules or case records de-identified.

## Readiness summary

- **Scheduling data model:** tables are ready for facility operating hours,
  rooms, staff shifts/blocks, credentials/qualifications, individual rates,
  candidate options, and room/staff reservations. The scheduler service,
  overlap checks, booking UI, and operating data still need to be implemented
  and configured.
- **Authentication/authorization data model:** users, external IdP identity
  links, facility memberships, role permissions, and audit event tables are
  present. Actual sign-in/MFA and permission enforcement are not implemented
  by SQL.
- **HIPAA:** the schema includes supporting data-classification, access-audit,
  retention, and incident metadata, but the project is **not HIPAA-ready for
  production PHI** until the safeguards and organizational requirements above
  are implemented, independently reviewed, and operationally tested.

## Table dictionary

All primary keys are unsigned auto-incrementing `BIGINT`, unless noted. Fields
named `organization_id` scope records to a customer; `facility_id` scopes
operational data to a site. See [DATA_DICTIONARY.md](./DATA_DICTIONARY.md) for
definitions of every field.

### Tenant, facility, and user access

| Table | Purpose | Important fields and relationships |
| --- | --- | --- |
| `organizations` | Customer/tenant root. | `organization_name`, optional source `external_id`, timestamps. |
| `facilities` | ASC or other site within a tenant. | `organization_id`, unique tenant `facility_code`, `facility_name`, IANA `time_zone`, region, `active`. |
| `users` | Application identity profile, not credentials. | Identity-provider `external_subject`, display name, optional email, active state. |
| `facility_memberships` | User access and role per facility. | `organization_id`, `facility_id`, `user_id`, role lookup, active state. |
| `audit_events` | Redacted append-only business/security audit metadata. | Tenant/site/user, action, entity type/id, timestamp, source, JSON details. |

### Schedule and procedure

| Table | Purpose | Important fields and relationships |
| --- | --- | --- |
| `specialties` | Tenant-managed specialty catalog. | Tenant-scoped code/name and active state. |
| `surgeons` | Surgeon directory. | Tenant-scoped `surgeon_code`, display name, optional specialty. |
| `procedures` | Procedure catalog. | Tenant-scoped `procedure_code`, name, optional specialty. |
| `schedule_cases` | Upcoming/completed procedure schedule and de-identified case context. | Facility, surgeon, selected staffing option, internal room, procedure, status, optional source case ID/token and age-band lookup, scheduled/actual UTC times. |

Do not load names, medical-record numbers, dates of birth, or other direct
patient identifiers into the schedule. `patient_token` is optional and must be
an irreversible or appropriately governed pseudonymous key.

### Supply catalog and inventory

| Table | Purpose | Important fields and relationships |
| --- | --- | --- |
| `supply_items` | Tenant supply catalog. | Item code/name, category and base-unit lookups, manufacturer/catalog number, lot/expiration tracking flags, active state. |
| `vendors` | Supplier directory. | Tenant-scoped vendor code/name and optional contact information. |
| `item_vendors` | Supplier-specific item terms. | Item/vendor, supplier SKU, purchase unit, base units per pack, cost/currency, lead time, minimum order quantity, preferred flag. |
| `inventory_locations` | Stockroom, OR, sterile core, or consignment location. | Facility-scoped location code/name/type lookup and active state. |
| `inventory_lots` | Lot/serial-level balance and expiry. | Site/location/item, lot/serial identifiers (blank serial for non-serialized items), receipt/expiration, on-hand/reserved base-unit quantities, receipt cost. |
| `inventory_transactions` | Append-only stock movement ledger. | Site/location/item/lot, movement type, signed base-unit delta, optional PO line/case, time, source, actor. |
| `purchase_orders` | Supplier replenishment order. | Facility, vendor, status, order number, ordered/delivery/received dates, currency, creator. |
| `purchase_order_lines` | Ordered and received amounts per item. | Order/item/vendor-item, ordered/received purchase-unit quantities, UOM and conversion snapshot, unit price, expected expiration. |

Keep inventory quantities in the item's base unit. Require an explicit unit
conversion when defining vendor terms, card lines, and purchase-order lines;
do not assume that unlike units are interchangeable. Snapshot the vendor
conversion on an order line. Update lot balances and append their matching
inventory transactions atomically; do not treat recommendations as stock
movements.

### Preference cards and case actuals

| Table | Purpose | Important fields and relationships |
| --- | --- | --- |
| `preference_cards` | Stable card identity for a facility/surgeon/procedure. | Tenant/site/surgeon/procedure, card name, active state, creator. |
| `preference_card_revisions` | Versioned and reviewable card definition. | Card, revision number, status/source lookups, effective dates, change summary, creator/approver. |
| `preference_card_lines` | Expected supplies for one revision. | Revision/item, expected quantity/UOM and conversion to base unit, required flag, sequence, notes. |
| `case_supply_usage` | Case-item expected-versus-actual summary. | Case/item, optional card line, expected snapshot, issued/used/wasted/returned amounts, unit-cost snapshot, reconciliation time. |
| `supply_usage_events` | Granular scanned/actual activity. | Usage summary, event type, positive quantity, source event id, time, source, recorder. |

Copy the expected quantities into `case_supply_usage` when planning the case.
This preserves history when a preference-card revision later changes.

### AI and chat

| Table | Purpose | Important fields and relationships |
| --- | --- | --- |
| `ai_recommendations` | Model output, provenance, and human review. | Facility/type/status, optional case/card revision, provider/model/prompt version, minimized JSON input snapshot, summary/rationale/confidence, generation and review metadata. |
| `ai_recommendation_items` | Item-level proposed action and rationale. | Recommendation/item, optional supplier terms and purchase unit, current/proposed/order quantities, estimated cost, reason. |
| `assistant_conversations` | User chat session and optional schedule context. | Facility/user, title, optional case, context-type lookup, start/last-message times. |
| `assistant_messages` | Chat messages and model/tool metadata. | Conversation, role, content, provider/model/prompt version, JSON tool metadata, token counts, time. |
| `case_costing_profiles` | Effective-dated target gross margin. | Facility/procedure, margin rate, currency, effective dates, creator. |
| `labor_cost_rates` | Loaded staff cost by role. | Facility, role, hourly cost, currency, effective dates. |
| `procedure_labor_standards` | Planned staffing for a procedure. | Facility/procedure/role, planned headcount and minutes per person, labor rate, effective dates. |
| `case_labor_entries` | Per-case planned and actual labor time. | Case, labor role, planned/actual minutes, rate snapshot, source-system reference. |
| `case_cost_runs` | Versioned per-case estimate or actual result. | Case, run type/status, cost totals, target margin, suggested price, optional actual revenue. |
| `case_cost_lines` | Auditable cost components for a run. | Category, optional item/staff role/source record, quantity/unit-cost and rounded line total snapshots. |
| `clinical_staff` | Non-surgeon workforce roster. | Tenant-scoped staff code/name and active flag. |
| `surgeon_procedure_privileges` | Verified surgeon eligibility. | Facility/surgeon/procedure, active period, verification source and time. |
| `clinical_staff_qualifications` | Verified support-staff role eligibility. | Facility/staff/role, optional procedure scope, active period and verification source. |
| `surgeon_cost_rates` | Individual surgeon cost. | Facility/surgeon, hourly or per-case rate and effective dates. |
| `clinical_staff_cost_rates` | Individual support-staff hourly cost. | Facility/staff/role, hourly cost and effective dates. |
| `case_staffing_options` | Alternative candidate surgeon/team/time/room for a case. | Privilege-backed surgeon, preference-card revision, proposed slot, room, internal availability evaluation, recommendation/approval metadata. |
| `case_staffing_option_members` | Qualified support staff in one candidate team. | Staff/role/qualification, internal availability evaluation, planned minutes and rate snapshot. |
| `user_identities` | External authentication-provider identity mapping. | Local user, OIDC/SAML issuer and subject, active state; never stores passwords/tokens. |
| `app_permissions` | Application permission catalog. | Stable resource/action code, description, data classification. |
| `membership_role_permissions` | RBAC grants. | Facility membership role to permission mapping. |
| `user_authentication_events` | Authentication audit metadata. | User, IdP, event, time, correlation and optional keyed IP hash. |
| `data_access_audit_events` | Sensitive resource access log. | Actor/resource/action/purpose/outcome/correlation; no PHI payload. |
| `data_retention_policies` | Tenant-approved retention rules. | Data category, retention duration, disposition, legal hold, approval. |
| `data_disposition_events` | Retention/deletion job evidence. | Category, action, counts, run reference and outcome. |
| `security_incidents` | Incident workflow metadata. | Protected incident-system reference, type, status and response times. |
| `data_resource_classifications` | Data handling catalog. | Classification, encryption/audit requirements, retention category. |
| `operating_rooms` | Facility operating-room catalog. | Room code/name/type, turnover buffer and active state. |
| `facility_operating_hours` | Recurring facility hours. | ISO weekday, local open/close time, effective dates. |
| `staff_availability_rules` | Recurring surgeon/support-staff hours. | Person, facility, ISO weekday, local available window, effective dates. |
| `staff_unavailability` | Dated staff time-off/blocked intervals. | Person, facility, UTC interval, reason and creator. |
| `operating_room_blocks` | Dated room closures. | Room, UTC interval, maintenance/closure reason. |
| `room_reservations` | Held/confirmed room bookings. | Case, candidate option, room, UTC interval and reservation state. |
| `case_staff_reservations` | Held/confirmed bookings for each assigned clinician. | Case, candidate option, surgeon or support staff, role, UTC interval and state. |

Treat LLM prompts, completions, tool arguments, snapshots, and audit metadata as
sensitive. Do not send or persist PHI unless the deployment has completed the
required privacy/security review, has appropriate vendor agreements (including
a BAA where required), and enforces approved safeguards. AI suggestions are
advisory; human approval is required before changing preference cards, stock,
or orders.

Tenant and facility access checks must be enforced by the application on every
read/write; IDs alone do not grant access. The initial schema uses foreign keys
for referential integrity, but does not yet add composite tenant-matching
constraints or implement row-level security.

## Lookup tables

Core lookup values are in `sql/002_reference_data.sql`; costing lookup values
are in `sql/003_case_costing.sql`; scheduler lookup values are in
`sql/005_internal_scheduler.sql`. Add values through reviewed migrations rather
than hard-coding display labels in application code.

| Lookup table | Purpose and seeded codes |
| --- | --- |
| `ref_case_statuses` | `scheduled`, `confirmed`, `in_progress`, `completed`, `cancelled`, `no_show`. |
| `ref_membership_roles` | `admin`, `manager`, `inventory`, `clinician`, `analyst`. |
| `ref_age_bands` | `under_18`, `18_34`, `35_49`, `50_64`, `65_plus`, `unknown`. |
| `ref_unit_of_measures` | `each`, `box`, `pack`, `mL`, `L`, `g`, `kg`, `cm`, `m`; costing migration adds `minute` and `hour`. |
| `ref_item_categories` | `consumable`, `implant`, `instrument`, `pharmaceutical`, `protective_equipment`, `other`. |
| `ref_inventory_location_types` | `central_store`, `operating_room`, `sterile_core`, `consignment`, `other`. |
| `ref_inventory_transaction_types` | `receipt`, `case_issue`, `case_return`, `waste`, `transfer_in`, `transfer_out`, `adjustment_in`, `adjustment_out`; `quantity_sign` states expected delta sign. |
| `ref_order_statuses` | `draft`, `submitted`, `acknowledged`, `partially_received`, `received`, `cancelled`. |
| `ref_usage_event_types` | `scanned`, `issued`, `used`, `wasted`, `returned`, `correction`. |
| `ref_recommendation_types` | `reorder`, `expiration_risk`, `preference_card`, `schedule_demand`. |
| `ref_recommendation_statuses` | `pending_review`, `accepted`, `rejected`, `applied`, `expired`. |
| `ref_message_roles` | `system`, `user`, `assistant`, `tool`. |
| `ref_preference_revision_statuses` | `draft`, `active`, `retired`. |
| `ref_preference_card_source_types` | `manual`, `imported`, `ai_proposed`. |
| `ref_assistant_context_types` | `general`, `schedule`, `preference_card`, `inventory`. |
| `ref_cost_categories` | `inventory`, `labor`, `facility_overhead`, `other`. |
| `ref_cost_run_types` | `estimate`, `actual`. |
| `ref_cost_run_statuses` | `draft`, `finalized`, `superseded`. |
| `ref_labor_roles` | `surgeon`, `anesthesiologist`, `crna`, `rn`, `scrub_technician`, `surgical_assistant`, `other_clinical`, `nonclinical`. |
| `ref_staff_availability_statuses` | `available`, `unavailable`, `unknown`. |
| `ref_surgeon_rate_bases` | `hourly`, `per_case`. |
| `ref_staffing_option_statuses` | `candidate`, `recommended`, `selected`, `rejected`, `stale`. |
| `ref_schedule_reservation_statuses` | `held`, `confirmed`, `released`, `cancelled`. |

To inspect all estimate/actual runs for a case, query `case_cost_runs` joined to
its run-type and status lookups:

```sql
SELECT
  run_type.code AS run_type,
  run.run_number,
  run_status.code AS status,
  run.currency_code,
  run.inventory_cost,
  run.labor_cost,
  run.facility_overhead_cost,
  run.other_cost,
  run.total_cost,
  run.target_margin_rate,
  run.suggested_price,
  run.actual_revenue_amount,
  run.generated_at,
  run.finalized_at
FROM case_cost_runs AS run
JOIN ref_cost_run_types AS run_type ON run_type.id = run.cost_run_type_id
JOIN ref_cost_run_statuses AS run_status ON run_status.id = run.cost_run_status_id
WHERE run.schedule_case_id = ?
ORDER BY run.generated_at DESC, run.run_number DESC;
```

## Current scope

This is the initial schema and lookup layer, not an application migration or
production-ready HIPAA control implementation. The current shared-hosting
target is synthetic-only. It includes a deterministic 500-case generator and
schema for identity/authorization metadata, but not
application sign-in/permission enforcement, integration connectors, the
scheduling service/manager UI, or production LLM configuration. Facility
hours, rooms, staff shifts, credentials, rates, and reservations must be
configured before using the scheduler.
