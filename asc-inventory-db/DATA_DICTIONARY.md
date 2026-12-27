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
- `dimension`: physical dimension such as count, mass, volume, or length.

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

