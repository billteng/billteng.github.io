# Data dictionary

Column types, nullability, defaults, keys, and constraints are defined in
[`sql/001_schema.sql`](./sql/001_schema.sql). `id` is the table's primary key
unless listed otherwise. `organization_id` identifies the tenant. Timestamps
ending in `_utc` are UTC; other `DATETIME` values are also stored in UTC unless
the field is explicitly a local calendar `DATE`.

## Tenant and access

### `organizations`

- `id`: internal tenant identifier.
- `organization_name`: customer organization name.
- `external_id`: optional identifier from a customer/source system.
- `created_at`, `updated_at`: row creation and last-update times.

### `facilities`

- `id`: internal facility identifier.
- `organization_id`: owning tenant.
- `facility_code`: tenant-unique facility code.
- `facility_name`: display name.
- `time_zone`: IANA time zone used to interpret facility-local schedules.
- `address_region`: optional region/state; avoid storing unnecessary address data.
- `active`: whether the facility is available for operations.
- `created_at`, `updated_at`: row creation and last-update times.

### `users`

- `id`: internal user identifier.
- `external_subject`: unique opaque identity-provider subject; never a password.
- `display_name`: application display name.
- `email`: optional email address.
- `active`: whether the user may access the application.
- `created_at`, `updated_at`: row creation and last-update times.

### `facility_memberships`

- `id`: internal membership identifier.
- `organization_id`, `facility_id`, `user_id`: tenant, facility, and granted user.
- `role_id`: application access-role lookup.
- `active`: whether this grant is active.
- `created_at`: when the grant was created.

### `audit_events`

- `id`: internal audit-event identifier.
- `organization_id`, `facility_id`, `user_id`: tenant, optional facility, and
  optional actor.
- `action_code`: action performed, using a stable application code.
- `entity_type`, `entity_id`: affected entity type and optional internal ID.
- `occurred_at`: event time.
- `source_system`: optional originating application/integration.
- `details`: optional redacted JSON metadata; never duplicate patient or
  credential data.

### `user_identities`

- `id`: local identity-link identifier.
- `user_id`: local application user.
- `issuer_url`: configured OIDC/SAML issuer, validated against an application
  allowlist.
- `subject_id`: opaque identity-provider subject.
- `identity_provider_code`: configured identity-provider identifier.
- `linked_at`: identity-link time.
- `last_authenticated_at`: optional most recent successful authentication time.
- `active`: whether this external identity link may be used.

No passwords, MFA secrets, ID tokens, access tokens, or refresh tokens belong
in this table. Authentication and MFA are performed by the configured identity
provider.

### `app_permissions`

- `id`: permission identifier.
- `permission_code`: stable resource/action permission code enforced by the
  application.
- `description`: permission meaning.
- `data_classification`: handling level for application enforcement/review.
- `active`: whether grants for this permission are currently valid.

### `membership_role_permissions`

- `role_id`: facility membership role.
- `permission_id`: permission granted to that role.
- `granted_at`: time this mapping was installed.

### `user_authentication_events`

- `id`: authentication-event identifier.
- `user_id`: optional local account, null when identity resolution failed.
- `issuer_url`, `identity_provider_code`: identity provider that reported the
  event.
- `event_code`: success/failure/logout/MFA/account lifecycle event code.
- `occurred_at`: event time.
- `correlation_id`: request trace identifier.
- `source_ip_hash`: optional keyed hash for abuse analysis; not a raw IP or
  credential.

### `data_access_audit_events`

- `id`: access-event identifier.
- `organization_id`, `facility_id`, `user_id`: optional tenant, facility, and
  actor references.
- `occurred_at`: access time.
- `action_code`: read/create/update/delete/export/denied action.
- `resource_type`, `resource_id`: accessed resource type and optional internal
  row ID; no clinical values.
- `purpose_of_use`: controlled application purpose code.
- `outcome_code`: success/denied/error result.
- `correlation_id`: request trace identifier.
- `source_ip_hash`: optional keyed hash; no raw address.
- `details`: redacted metadata only; never request/response bodies, PHI, or
  credentials.

### `data_retention_policies`

- `id`: retention policy identifier.
- `organization_id`: tenant approving the policy.
- `data_category`: application-defined data domain.
- `retention_days`: approved retention duration.
- `disposition_code`: delete/deidentify/archive action.
- `legal_hold`: whether disposition is paused by an approved hold.
- `effective_from`, `effective_to`: inclusive policy dates.
- `approved_by_user_id`, `approved_at`: optional approver and approval time.
- `created_at`: policy row creation time.

### `data_disposition_events`

- `id`: disposition evidence identifier.
- `organization_id`: tenant whose data was processed.
- `data_category`: data domain processed.
- `disposition_code`: disposition performed.
- `affected_record_count`: count reported by the job.
- `completed_at`: completion time.
- `executed_by_user_id`: optional job owner.
- `change_reference`: approved job/run/ticket identifier without patient data.
- `outcome_code`: application-defined completion result.

### `security_incidents`

- `id`: incident metadata identifier.
- `organization_id`: optional tenant scope.
- `incident_reference`: unique pointer to the protected incident-management
  system; no PHI/evidence in this row.
- `incident_type`, `status_code`: incident category and workflow state.
- `detected_at`, `contained_at`, `closed_at`: incident response milestones.
- `reporting_owner_user_id`: optional accountable owner.
- `created_at`: record creation time.

### `data_resource_classifications`

- `id`: classification row identifier.
- `resource_type`: application resource/table name.
- `classification_code`: public/internal/confidential/restricted-PHI category.
- `encryption_required`: handling requirement for the application/deployment.
- `access_audit_required`: whether sensitive access should be logged.
- `retention_category`: key for approved retention policy.
- `handling_note`: safe-handling guidance; do not put real PHI here.

## Scheduling and clinical catalogs

### `specialties`

- `id`: internal specialty identifier.
- `organization_id`: owning tenant.
- `specialty_code`: tenant-unique specialty code.
- `specialty_name`: display name.
- `active`: whether the specialty is in use.

### `surgeons`

- `id`: internal surgeon identifier.
- `organization_id`: owning tenant.
- `specialty_id`: optional specialty reference.
- `surgeon_code`: tenant-unique source/roster code.
- `display_name`: surgeon display name; use only the minimum necessary identity.
- `active`: whether the surgeon is in use.
- `created_at`, `updated_at`: row creation and last-update times.

### `procedures`

- `id`: internal procedure identifier.
- `organization_id`: owning tenant.
- `specialty_id`: optional specialty reference.
- `procedure_code`: tenant-unique procedure code.
- `procedure_name`: display name.
- `active`: whether the procedure is in use.
- `created_at`: row creation time.

### `schedule_cases`

- `id`: internal case identifier.
- `organization_id`, `facility_id`: tenant and scheduled site.
- `surgeon_id`, `procedure_id`: assigned surgeon and planned procedure.
- `selected_staffing_option_id`: optional administrator-approved candidate
  team; null until a staffing option is selected.
- `operating_room_id`: optional selected internal operating room; `room_code`
  remains for source-system compatibility.
- `case_status_id`: lifecycle status lookup.
- `external_case_id`: optional source schedule identifier; must not contain
  patient identifiers.
- `patient_token`: optional irreversible or appropriately governed
  pseudonymous source token; not a medical-record number.
- `patient_age_band_id`: optional coarse age-band lookup, never date of birth.
- `scheduled_start_utc`, `scheduled_end_utc`: scheduled interval in UTC.
- `actual_start_utc`, `actual_end_utc`: actual interval in UTC, when available.
- `room_code`: optional facility room identifier.
- `source_system`: optional schedule source.
- `created_at`, `updated_at`: row creation and last-update times.

## Lookup/reference tables

### `ref_case_statuses`

- `id`: status lookup identifier.
- `code`: stable status code used by applications/integrations.
- `label`: human-readable status.
- `active`: whether new records may use the status.
- `sort_order`: display ordering.

### `ref_membership_roles`

- `id`: role lookup identifier.
- `code`: stable access role such as `admin`, `manager`, `inventory`,
  `clinician`, or `analyst`.
- `label`: display role.

### `ref_age_bands`

- `id`: age-band lookup identifier.
- `code`: stable age-band code.
- `label`: display label.
- `minimum_years`, `maximum_years`: optional inclusive age boundaries;
  `NULL` means open-ended or unknown.

### `ref_unit_of_measures`

- `id`: unit lookup identifier.
- `code`: canonical unit code.
- `label`: display unit.
- `dimension`: physical dimension such as count, mass, volume, length, or time.
  The case-costing migration adds `minute` and `hour`.

### `ref_item_categories`

- `id`: category lookup identifier.
- `code`: stable supply category code.
- `label`: display category.
- `active`: whether new items may use the category.

### `ref_inventory_location_types`

- `id`: location-type lookup identifier.
- `code`: stable location category.
- `label`: display category.

### `ref_inventory_transaction_types`

- `id`: transaction-type lookup identifier.
- `code`: stable movement reason.
- `label`: display reason.
- `quantity_sign`: expected sign for a movement delta (`1`, `-1`, or `0` for
  either sign).

### `ref_order_statuses`

- `id`: order-status lookup identifier.
- `code`: stable lifecycle status.
- `label`: display status.
- `sort_order`: display ordering.

### `ref_usage_event_types`

- `id`: usage-event lookup identifier.
- `code`: stable scan/use/return event code.
- `label`: display event name.

### `ref_recommendation_types`

- `id`: recommendation-type lookup identifier.
- `code`: stable recommendation category.
- `label`: display category.

### `ref_recommendation_statuses`

- `id`: recommendation-status lookup identifier.
- `code`: stable review/execution state.
- `label`: display state.

### `ref_message_roles`

- `id`: message-role lookup identifier.
- `code`: stable conversation role (`system`, `user`, `assistant`, or `tool`).
- `label`: display role.

### `ref_preference_revision_statuses`

- `id`: revision-status lookup identifier.
- `code`: stable lifecycle state (`draft`, `active`, or `retired`).
- `label`: display state.

### `ref_preference_card_source_types`

- `id`: source-type lookup identifier.
- `code`: stable revision origin (`manual`, `imported`, or `ai_proposed`).
- `label`: display source.

### `ref_assistant_context_types`

- `id`: context-type lookup identifier.
- `code`: stable context category (`general`, `schedule`, `preference_card`,
  or `inventory`).
- `label`: display context.

### `ref_cost_categories`

- `id`: cost-category lookup identifier.
- `code`: stable category: `inventory`, `labor`, `facility_overhead`, or `other`.
- `label`: display category.

### `ref_cost_run_types`

- `id`: cost-run type identifier.
- `code`: `estimate` for a pre-op estimate or `actual` for post-op cost.
- `label`: display type.

### `ref_cost_run_statuses`

- `id`: cost-run status identifier.
- `code`: `draft`, `finalized`, or `superseded`.
- `label`: display status.

### `ref_labor_roles`

- `id`: labor-role identifier.
- `code`: stable staffing role code.
- `label`: display role.
- `active`: whether the role is available for new rates/entries.

### `ref_staff_availability_statuses`

- `id`: availability lookup identifier.
- `code`: `available`, `unavailable`, or `unknown`, as reported by the external
  scheduling system.
- `label`: display status.

An `unknown` result is not eligible for cost ranking.

### `ref_surgeon_rate_bases`

- `id`: surgeon-rate basis identifier.
- `code`: `hourly` or `per_case`.
- `label`: display basis.

### `ref_staffing_option_statuses`

- `id`: staffing-option state identifier.
- `code`: `candidate`, `recommended`, `selected`, `rejected`, or `stale`.
- `label`: display state.

### `ref_schedule_reservation_statuses`

- `id`: reservation-status lookup identifier.
- `code`: `held`, `confirmed`, `released`, or `cancelled`.
- `label`: display status.

## Supply catalog and inventory

### `supply_items`

- `id`: internal item identifier.
- `organization_id`: owning tenant.
- `item_category_id`: category lookup.
- `base_unit_id`: canonical unit for inventory and case quantities.
- `item_code`: tenant-unique item code.
- `item_name`: display name.
- `description`: optional item description.
- `manufacturer`, `manufacturer_catalog_number`: optional manufacturer details.
- `track_lot`, `track_expiration`: whether receiving/stock workflows must
  capture lot and expiration attributes.
- `active`: whether the item is available for new use/order.
- `created_at`, `updated_at`: row creation and last-update times.

### `vendors`

- `id`: internal vendor identifier.
- `organization_id`: owning tenant.
- `vendor_code`: tenant-unique supplier code.
- `vendor_name`: supplier display name.
- `contact_email`, `phone`: optional supplier contact details.
- `active`: whether the vendor can be used for new orders.
- `created_at`: row creation time.

### `item_vendors`

- `id`: internal item/vendor relationship identifier.
- `organization_id`: owning tenant.
- `item_id`, `vendor_id`: catalog item and supplier.
- `vendor_item_code`: optional supplier catalog/SKU.
- `purchase_unit_id`: unit in which the supplier sells the item.
- `units_per_purchase_unit`: required conversion to item base units.
- `unit_cost`: current supplier price per purchase unit, in `currency_code`.
- `currency_code`: ISO 4217 currency.
- `lead_time_days`: expected supplier lead time in calendar days.
- `minimum_order_quantity`: minimum purchasable quantity, in purchase units.
- `preferred`: whether this supplier is preferred for the item.
- `active`: whether this vendor-item relationship is currently orderable.
- `updated_at`: last time the terms were changed.

### `inventory_locations`

- `id`: internal stock-location identifier.
- `organization_id`, `facility_id`: owning tenant and site.
- `location_code`: facility-unique location code.
- `location_name`: display name.
- `location_type_id`: operational location-type lookup.
- `active`: whether stock may be assigned to this location.

### `inventory_lots`

- `id`: internal lot-balance identifier.
- `organization_id`, `facility_id`, `location_id`: tenant, facility, and stock
  location.
- `item_id`: stocked catalog item.
- `lot_code`: manufacturer/source lot number.
- `serial_number`: serial number, or an empty string for non-serialized items.
- `received_at`: optional receipt timestamp.
- `expiration_date`: optional expiration date.
- `quantity_on_hand`: current lot quantity in item base units.
- `quantity_reserved`: quantity committed but not yet consumed, in base units.
- `unit_cost`: optional receipt cost per base unit.
- `updated_at`: last balance update time.

### `inventory_transactions`

- `id`: internal movement identifier.
- `organization_id`, `facility_id`, `location_id`: tenant, site, and affected
  stock location.
- `item_id`, `inventory_lot_id`: affected item and optional lot.
- `transaction_type_id`: movement reason lookup.
- `purchase_order_line_id`, `schedule_case_id`: optional receipt/order or case
  associations.
- `quantity_delta`: non-zero signed movement in item base units.
- `unit_cost`: optional cost per base unit at movement time.
- `occurred_at`: time the movement occurred.
- `source_reference`: optional source-system event/reference identifier.
- `note`: optional operational note.
- `created_by_user_id`: optional actor.
- `created_at`: ledger insertion time.

### `purchase_orders`

- `id`: internal purchase-order identifier.
- `organization_id`, `facility_id`: tenant and ordering site.
- `vendor_id`: supplier.
- `order_status_id`: order lifecycle lookup.
- `order_number`: facility-unique order number.
- `ordered_at`: optional submission time.
- `expected_delivery_date`: optional expected local delivery date.
- `received_at`: optional completion receipt time.
- `currency_code`: ISO 4217 currency for order prices.
- `external_order_id`: optional external procurement-system identifier.
- `created_by_user_id`: optional creator.
- `created_at`, `updated_at`: row creation and last-update times.

### `purchase_order_lines`

- `id`: internal order-line identifier.
- `organization_id`: owning tenant.
- `purchase_order_id`: parent order.
- `item_id`: ordered catalog item.
- `item_vendor_id`: optional supplier-specific catalog/terms reference.
- `quantity_ordered`, `quantity_received`: purchase-unit quantities.
- `purchase_unit_id`: unit used for the line quantities.
- `units_per_purchase_unit`: required conversion snapshot to item base units at
  order time, retained if vendor terms later change.
- `unit_cost`: price per purchase unit.
- `expected_expiration_date`: optional expected shelf-life date on receipt.
- `created_at`: row creation time.

## Preference cards and actual consumption

### `preference_cards`

- `id`: stable preference-card identifier.
- `organization_id`, `facility_id`: owning tenant and site.
- `surgeon_id`, `procedure_id`: surgeon/procedure combination.
- `card_name`: display name; permits named variants for the same combination.
- `active`: whether the card is available for planning.
- `created_by_user_id`: optional creator.
- `created_at`, `updated_at`: row creation and last-update times.

### `preference_card_revisions`

- `id`: immutable revision identifier.
- `organization_id`: owning tenant.
- `preference_card_id`: parent card.
- `revision_number`: card-local increasing revision number.
- `revision_status_id`: workflow-state lookup (`draft`, `active`, or `retired`).
- `effective_from`, `effective_to`: date interval for the revision; end is
  inclusive.
- `source_type_id`: origin lookup (manual, imported, or AI-proposed).
- `change_summary`: optional revision rationale.
- `approved_by_user_id`, `approved_at`: optional approval actor and time.
- `created_by_user_id`, `created_at`: optional author and creation time.

### `preference_card_lines`

- `id`: internal card-line identifier.
- `organization_id`: owning tenant.
- `revision_id`: parent revision.
- `item_id`: expected catalog item.
- `expected_quantity`: expected quantity in `unit_id`.
- `unit_id`: unit for the expected quantity.
- `units_per_line_unit`: required conversion from line unit to item base units.
- `required`: whether the item is mandatory.
- `sequence_number`: preferred display/preparation order.
- `notes`: optional preparation instructions.

### `case_supply_usage`

- `id`: internal case/item usage-summary identifier.
- `organization_id`: owning tenant.
- `schedule_case_id`, `item_id`: case and supply item.
- `preference_card_line_id`: optional source expected line.
- `expected_quantity`: planning-time expected quantity snapshot in base units.
- `issued_quantity`: total quantity issued to the case in base units.
- `used_quantity`: total actually consumed in base units.
- `wasted_quantity`: total wasted in base units.
- `returned_quantity`: total returned unused in base units.
- `unit_cost`: historical cost snapshot per base unit.
- `reconciled_at`: when actual quantities were finalized.
- `updated_at`: last summary update time.

### `supply_usage_events`

- `id`: internal usage-event identifier.
- `organization_id`: owning tenant.
- `case_supply_usage_id`: parent case/item summary.
- `event_type_id`: scan, issue, use, waste, return, or correction lookup.
- `quantity`: positive event magnitude in item base units; interpretation depends
  on event type.
- `source_event_id`: optional scanner/source idempotency key.
- `occurred_at`: event time.
- `source_system`: optional scanner/source application.
- `recorded_by_user_id`: optional user who recorded the event.
- `created_at`: event insertion time.

## AI recommendations and chat

### `ai_recommendations`

- `id`: internal recommendation identifier.
- `organization_id`, `facility_id`: tenant and affected site.
- `recommendation_type_id`: reorder, expiration, preference-card, or demand
  recommendation type.
- `recommendation_status_id`: review/execution status.
- `schedule_case_id`: optional related case.
- `preference_card_revision_id`: optional card revision context.
- `created_by_user_id`: optional user who initiated generation; null for
  automated runs.
- `model_provider`, `model_name`, `model_version`: optional model provenance.
- `prompt_version`: optional prompt/template version.
- `input_snapshot`: minimized JSON input used for reproducibility; no direct PHI.
- `summary`, `rationale`: generated recommendation and supporting explanation.
- `confidence`: optional model confidence between zero and one.
- `generated_at`: generation time.
- `reviewed_by_user_id`, `reviewed_at`: optional human reviewer and review time.
- `review_note`: optional reviewer decision/rationale.
- `created_at`: database insertion time.

### `ai_recommendation_items`

- `id`: internal recommendation-item identifier.
- `organization_id`: owning tenant.
- `recommendation_id`, `item_id`: parent recommendation and affected supply.
- `item_vendor_id`: optional supplier terms defining the purchase unit for an
  order proposal.
- `current_quantity`: optional current quantity in item base units.
- `proposed_quantity`: optional recommended target quantity in base units.
- `proposed_order_quantity`: optional recommended order amount in the purchase
  unit defined by `item_vendor_id`.
- `estimated_unit_cost`: optional estimated cost per base unit.
- `reason`: optional item-specific rationale.

### `assistant_conversations`

- `id`: internal conversation identifier.
- `organization_id`, `facility_id`: tenant and facility context.
- `user_id`: conversation owner.
- `title`: optional display title.
- `context_case_id`: optional schedule case in context.
- `context_type_id`: context lookup such as general, schedule, preference-card,
  or inventory.
- `started_at`, `last_message_at`: conversation start and most recent message.

### `assistant_messages`

- `id`: internal message identifier.
- `organization_id`: owning tenant.
- `conversation_id`: parent conversation.
- `message_role_id`: system/user/assistant/tool role lookup.
- `content`: message content; treat as sensitive and apply retention controls.
- `model_provider`, `model_name`: optional model provenance.
- `prompt_version`: optional prompt/template version.
- `tool_metadata`: optional structured tool calls/results; exclude secrets and
  raw PHI.
- `token_input_count`, `token_output_count`: optional model token counts.
- `created_at`: message insertion time.

## Case cost and pricing

### `case_costing_profiles`

- `id`: internal pricing-profile identifier.
- `organization_id`, `facility_id`, `procedure_id`: tenant, facility, and
  procedure to which the profile applies.
- `target_margin_rate`: gross margin fraction from zero (inclusive) to less
  than one; `0.2000` means 20%.
- `currency_code`: ISO 4217 currency for profile-derived prices.
- `effective_from`, `effective_to`: inclusive calendar dates for the policy.
- `active`: whether the profile can be selected for new cost runs.
- `created_by_user_id`: optional policy author.
- `created_at`: profile creation time.

The application must choose the active profile whose effective period contains
the case's scheduled date and avoid overlapping periods for the same
facility/procedure.

### `labor_cost_rates`

- `id`: internal labor-rate identifier.
- `organization_id`, `facility_id`: tenant and facility.
- `labor_role_id`: staff role.
- `hourly_cost`: loaded cost per hour, including the organization's chosen
  benefits/burden assumptions.
- `currency_code`: ISO 4217 currency.
- `effective_from`, `effective_to`: inclusive dates for the rate.
- `created_at`: rate creation time.

### `procedure_labor_standards`

- `id`: internal staffing-standard identifier.
- `organization_id`, `facility_id`, `procedure_id`: tenant, facility, and
  procedure.
- `labor_role_id`: staff role expected for the procedure.
- `labor_cost_rate_id`: hourly rate used by this standard.
- `planned_staff_count`: number of staff expected in this role.
- `planned_minutes`: expected minutes per staff member for the case.
- `effective_from`, `effective_to`: inclusive dates for the standard.

### `case_labor_entries`

- `id`: internal case-labor record identifier.
- `organization_id`: owning tenant.
- `schedule_case_id`: case whose staff time is being recorded.
- `labor_role_id`: role for the recorded time.
- `surgeon_id`, `clinical_staff_id`: optional actual person reference; at most
  one may be set.
- `labor_cost_rate_id`: optional source hourly rate.
- `surgeon_cost_rate_id`, `clinical_staff_cost_rate_id`: optional
  person-specific rate records.
- `rate_basis_id`: optional hourly/per-case basis for a person-specific surgeon
  rate.
- `planned_minutes`: optional case-specific planned time.
- `actual_minutes`: actual duration to cost; actual staff count can be
  represented by multiple entries for the same role.
- `hourly_cost_snapshot`: optional captured loaded hourly cost used for costing.
- `rate_amount_snapshot`: optional person-specific rate captured at costing
  time, hourly or per-case according to `rate_basis_id`.
- `currency_code`: currency for the captured rate.
- `source_system`, `source_entry_id`: optional source and idempotency key from a
  staffing/timekeeping system.
- `occurred_at`: optional time associated with the entry.
- `created_at`: row insertion time.

No employee name or identifier is required for this cost model.

### `case_cost_runs`

- `id`: internal cost-run identifier.
- `organization_id`, `schedule_case_id`: tenant and surgery case.
- `staffing_option_id`: optional candidate team whose estimate this run prices;
  null for an unassigned baseline run.
- `cost_run_type_id`: estimate or actual lookup.
- `cost_run_status_id`: draft, finalized, or superseded lookup.
- `case_costing_profile_id`: optional margin policy used for the run.
- `run_number`: increasing sequence for each case and run type.
- `currency_code`: currency for every amount in this run.
- `inventory_cost`, `labor_cost`, `facility_overhead_cost`, `other_cost`:
  category totals copied from cost lines.
- `total_cost`: sum of the category totals.
- `target_margin_rate`: optional margin policy snapshot.
- `suggested_price`: optional target price snapshot, calculated as
  `total_cost / (1 - target_margin_rate)`.
- `actual_revenue_amount`: optional realized/recognized revenue imported from
  an authorized finance source; it is not the suggested price.
- `generated_at`: calculation time.
- `finalized_at`: optional time the run was frozen.
- `created_by_user_id`: optional initiating user.

For known revenue, realized gross margin is
`(actual_revenue_amount - total_cost) / actual_revenue_amount`; derive it in the
application/report rather than confusing it with the target margin.

### `case_cost_lines`

- `id`: internal cost-line identifier.
- `organization_id`: owning tenant.
- `case_cost_run_id`: parent estimate or actual run.
- `line_number`: stable ordering within the run.
- `cost_category_id`: inventory, labor, facility overhead, or other lookup.
- `item_id`: optional supply item reference.
- `labor_role_id`: optional staff role reference.
- `surgeon_id`: optional surgeon associated with a surgeon-specific estimate
  line.
- `unit_id`: optional unit for the quantity (for example each, minute, or hour).
- `case_supply_usage_id`: optional source usage summary for actual supply cost.
- `case_labor_entry_id`: optional source actual labor entry.
- `staffing_option_member_id`: optional candidate team member associated with
  an estimate line.
- `description`: human-readable cost component.
- `quantity`: non-negative quantity in `unit_id`.
- `unit_cost`: non-negative snapped cost per line unit.
- `line_total`: non-negative rounded currency amount used in run totals.
- `source_reference`: optional external source record identifier.

Estimate lines can be linked to expected card supplies and labor standards by
the application. Actual supply lines should reflect consumed plus wasted stock;
unused returns are excluded. Actual labor lines use actual minutes and the
captured hourly rate. Keep the line and run currency consistent.

### `clinical_staff`

- `id`: internal non-surgeon workforce identifier.
- `organization_id`: owning tenant.
- `staff_code`: tenant-unique roster identifier.
- `display_name`: workforce display name.
- `active`: whether the person may be considered for new candidate teams.
- `created_at`, `updated_at`: row creation and last-update times.

### `surgeon_procedure_privileges`

- `id`: verified privilege record identifier.
- `organization_id`, `facility_id`: tenant and facility where privilege applies.
- `surgeon_id`, `procedure_id`: privileged surgeon/procedure pairing.
- `active`: whether this privilege record remains valid.
- `effective_from`, `effective_to`: inclusive validity period.
- `verified_at`: time credentialing/privileging was last checked.
- `verification_source`: authoritative credentialing source or reviewer.
- `verification_reference`: optional identifier in that source.
- `created_at`: row creation time.

### `clinical_staff_qualifications`

- `id`: verified qualification identifier.
- `organization_id`, `facility_id`: tenant and facility.
- `clinical_staff_id`: support-team member.
- `labor_role_id`: qualified staffing role.
- `procedure_id`: optional procedure-specific qualification; null means the
  role qualification is general for the facility.
- `active`: whether the qualification remains valid.
- `effective_from`, `effective_to`: inclusive validity period.
- `verified_at`: last verification time.
- `verification_source`, `verification_reference`: source and optional source
  record identifier.

### `surgeon_cost_rates`

- `id`: surgeon rate identifier.
- `organization_id`, `facility_id`, `surgeon_id`: owning tenant, facility, and
  surgeon.
- `rate_basis_id`: hourly or fixed per-case compensation basis.
- `rate_amount`: hourly cost or one-case cost according to the basis.
- `currency_code`: ISO 4217 currency.
- `effective_from`, `effective_to`: inclusive rate validity period.
- `created_at`: row creation time.

### `clinical_staff_cost_rates`

- `id`: support-staff rate identifier.
- `organization_id`, `facility_id`, `clinical_staff_id`: tenant, facility, and
  workforce member.
- `labor_role_id`: role for this cost rate.
- `hourly_cost`: individual loaded labor cost per hour.
- `currency_code`: ISO 4217 currency.
- `effective_from`, `effective_to`: inclusive rate validity period.
- `created_at`: row creation time.

### `case_staffing_options`

- `id`: candidate team option identifier.
- `organization_id`, `schedule_case_id`: tenant and case being evaluated.
- `proposed_start_utc`, `proposed_end_utc`: candidate slot in UTC; evaluate
  against the facility's local operating hours.
- `operating_room_id`: candidate room.
- `option_number`: case-local candidate sequence.
- `option_status_id`: candidate/recommended/selected/rejected/stale lookup.
- `surgeon_id`: candidate surgeon.
- `surgeon_procedure_privilege_id`: verified facility/procedure privilege
  supporting eligibility.
- `preference_card_revision_id`: optional card revision for this surgeon and
  case; affects estimated supply cost.
- `surgeon_availability_status_id`: internal scheduler result; only `available`
  is eligible.
- `availability_source`, `availability_checked_at`: internal scheduling
  service and check time.
- `availability_reference`: optional internal evaluation/request ID.
- `surgeon_cost_rate_id`, `surgeon_rate_basis_id`: effective rate record and
  compensation basis.
- `surgeon_rate_amount_snapshot`: rate copied into the candidate evaluation.
- `surgeon_planned_minutes`: planned surgeon time used for hourly costing and
  schedule comparison.
- `currency_code`: currency used by the candidate cost estimate.
- `evaluated_at`: candidate evaluation time.
- `recommendation_reason`, `recommended_by_rule`: explanation and versioned
  application ranking-rule identifier.
- `selected_by_user_id`, `selected_at`, `selection_note`: optional admin
  approval actor, time, and rationale.
- `created_at`: row creation time.

### `case_staffing_option_members`

- `id`: candidate support-staff member assignment identifier.
- `organization_id`: owning tenant.
- `staffing_option_id`: candidate team option.
- `clinical_staff_id`: proposed support-team member.
- `labor_role_id`: role in this candidate team.
- `clinical_staff_qualification_id`: verified qualification record.
- `clinical_staff_cost_rate_id`: effective individual rate record.
- `availability_status_id`: internal scheduler status; only `available` is
  eligible for cost ranking.
- `availability_source`, `availability_checked_at`: internal scheduling
  service and snapshot time.
- `availability_reference`: optional internal evaluation/request ID.
- `planned_minutes`: planned time for this role assignment.
- `hourly_cost_snapshot`: individual hourly cost copied into this candidate.
- `estimated_labor_cost`: rounded estimated amount for this team member.

## Internal scheduling

### `operating_rooms`

- `id`: internal room identifier.
- `organization_id`, `facility_id`: owning tenant and facility.
- `room_code`: facility-unique room identifier.
- `room_name`: display name.
- `room_type`: optional room category.
- `turnover_minutes`: buffer reserved after the procedure for cleaning/setup.
- `active`: whether the room can receive new bookings.
- `created_at`, `updated_at`: row creation and last-update times.

### `facility_operating_hours`

- `id`: operating-hours rule identifier.
- `organization_id`, `facility_id`: tenant and facility.
- `day_of_week`: ISO weekday, Monday=1 through Sunday=7, in facility-local time.
- `opens_at`, `closes_at`: local facility opening interval; overnight intervals
  must be split across weekdays.
- `effective_from`, `effective_to`: inclusive dates when the rule applies.
- `active`: whether the rule is used for new schedule checks.

Use the facility's IANA `time_zone` to translate weekly local hours into UTC
intervals when evaluating cases and reservations.

### `staff_availability_rules`

- `id`: recurring availability rule identifier.
- `organization_id`, `facility_id`: tenant and facility.
- `surgeon_id`, `clinical_staff_id`: exactly one person whose working window is
  described.
- `day_of_week`: ISO weekday, Monday=1 through Sunday=7, in facility-local time.
- `available_from`, `available_to`: local working window; overnight shifts
  should be split across weekdays.
- `effective_from`, `effective_to`: inclusive dates when the rule applies.
- `active`: whether the rule is used for scheduling.
- `source_reference`: optional workforce-system/source identifier.
- `created_at`: row creation time.

No active rule means the person is not schedulable for that facility.

### `staff_unavailability`

- `id`: dated staff block identifier.
- `organization_id`, `facility_id`: tenant and facility.
- `surgeon_id`, `clinical_staff_id`: exactly one blocked person.
- `unavailable_from_utc`, `unavailable_to_utc`: blocked UTC interval.
- `reason_code`: leave, training, personal block, or another application
  category.
- `note`: optional administrative detail.
- `created_by_user_id`: optional user who entered the block.
- `created_at`: row creation time.

### `operating_room_blocks`

- `id`: room block identifier.
- `organization_id`, `facility_id`, `operating_room_id`: tenant, facility, and
  blocked room.
- `blocked_from_utc`, `blocked_to_utc`: maintenance/closure UTC interval.
- `reason_code`: maintenance, cleaning, or another application category.
- `note`: optional administrative detail.
- `created_by_user_id`: optional user who entered the block.
- `created_at`: row creation time.

### `room_reservations`

- `id`: room-booking identifier.
- `organization_id`, `facility_id`: tenant and facility.
- `schedule_case_id`, `staffing_option_id`: booked case and optional candidate;
  candidate is null for reservations imported from existing schedule rows.
- `operating_room_id`: booked room.
- `reservation_status_id`: held, confirmed, released, or cancelled state.
- `reserved_from_utc`, `reserved_to_utc`: UTC interval including any setup or
  turnover buffer.
- `hold_expires_at`: optional expiration for a temporary hold.
- `created_by_user_id`: optional booking actor.
- `created_at`, `updated_at`: booking creation and last-update times.

### `case_staff_reservations`

- `id`: individual staff-booking identifier.
- `organization_id`, `facility_id`: tenant and facility.
- `schedule_case_id`, `staffing_option_id`: booked case and optional candidate
  option; candidate is null for imported pre-existing assignments.
- `staffing_option_member_id`: optional support-staff assignment from the
  candidate team.
- `surgeon_id`, `clinical_staff_id`: exactly one booked person.
- `labor_role_id`: role for the reservation.
- `reservation_status_id`: held, confirmed, released, or cancelled state.
- `reserved_from_utc`, `reserved_to_utc`: UTC time the person is committed.
- `hold_expires_at`: optional expiration for a temporary hold.
- `created_by_user_id`: optional booking actor.
- `created_at`, `updated_at`: booking creation and last-update times.

Scheduling code must re-check active reservations and dated blocks inside a
transaction before confirmation. The schema stores intervals and indexes them
for overlap queries; MariaDB does not enforce non-overlapping intervals by
itself.

