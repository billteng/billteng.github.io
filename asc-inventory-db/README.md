# ASC Inventory Optimization database

MariaDB-first relational data foundation for surgery schedules, preference cards,
inventory, actual case consumption, replenishment, and auditable AI-assisted
optimization.

## Contents

- `sql/001_schema.sql` — tables, keys, constraints, indexes, and inline table/column comments.
- `sql/002_reference_data.sql` — initial lookup values used by the schema.
- `sql/003_demo_data.sql` — deterministic fictitious tenant, surgeon, case, inventory, and AI demo records.
- `docker-compose.yml` — local MariaDB service; initializes schema and lookups on first startup.
- `.env.example` — environment-variable template for local Compose use.
- `DATA_DICTIONARY.md` — definitions for every table and column, including lookup tables.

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
inserting lookup rows. Initialization scripts run only when the data volume is
empty; restarting preserves the database and does not re-seed it. To change the
host port, set `MARIADB_PORT` in `.env`.

## Create the database

Run the SQL files in order with an account permitted to create a database:

```sh
mariadb -u <database-user> -p < sql/001_schema.sql
mariadb -u <database-user> -p asc_inventory < sql/002_reference_data.sql
mariadb -u <database-user> -p asc_inventory < sql/003_demo_data.sql
```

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
| `schedule_cases` | Upcoming/completed procedure schedule and de-identified case context. | Facility, surgeon, procedure, status, optional source case ID/token and age-band lookup, scheduled/actual UTC times, room, source. |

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

Seed values are in `sql/002_reference_data.sql`. Add values through reviewed
migrations rather than hard-coding display labels in application code.

| Lookup table | Purpose and seeded codes |
| --- | --- |
| `ref_case_statuses` | `scheduled`, `confirmed`, `in_progress`, `completed`, `cancelled`, `no_show`. |
| `ref_membership_roles` | `admin`, `manager`, `inventory`, `clinician`, `analyst`. |
| `ref_age_bands` | `under_18`, `18_34`, `35_49`, `50_64`, `65_plus`, `unknown`. |
| `ref_unit_of_measures` | `each`, `box`, `pack`, `mL`, `L`, `g`, `kg`, `cm`, `m`. |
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

## Current scope

This is the initial schema and lookup layer, not an application migration or
production-ready HIPAA control implementation. It does not include synthetic
case generation, authentication/authorization enforcement, integration
connectors, or production LLM configuration yet. The next data milestone can
add a deterministic synthetic-data generator for 500 cases and validate
surgeon/item over- and under-use patterns against these tables.
