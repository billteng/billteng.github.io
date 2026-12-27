USE asc_inventory;

-- Deterministic, fictitious demo data. This script is intended for a fresh
-- database and may be run manually after 001 and 002.

INSERT IGNORE INTO organizations (organization_name, external_id)
VALUES ('Riverside Ambulatory Health', 'DEMO-RIVERSIDE');

INSERT IGNORE INTO facilities
  (organization_id, facility_code, facility_name, time_zone, address_region)
SELECT id, 'ASC-NORTH', 'Riverside North Ambulatory Surgery Center',
       'America/Los_Angeles', 'North District'
FROM organizations
WHERE external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO facilities
  (organization_id, facility_code, facility_name, time_zone, address_region)
SELECT id, 'ASC-EAST', 'Riverside East Ambulatory Surgery Center',
       'America/Los_Angeles', 'East District'
FROM organizations
WHERE external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO users (external_subject, display_name, email)
VALUES
  ('demo:identity-provider:admin', 'Alex Morgan', 'alex.morgan@example.demo'),
  ('demo:identity-provider:manager', 'Jamie Rivera', 'jamie.rivera@example.demo'),
  ('demo:identity-provider:inventory', 'Taylor Kim', 'taylor.kim@example.demo'),
  ('demo:identity-provider:clinician', 'Dr. Casey Chen', 'casey.chen@example.demo');

INSERT IGNORE INTO facility_memberships
  (organization_id, facility_id, user_id, role_id)
SELECT o.id, f.id, u.id, r.id
FROM organizations o
JOIN facilities f ON f.organization_id = o.id
JOIN users u ON u.external_subject = 'demo:identity-provider:admin'
JOIN ref_membership_roles r ON r.code = 'admin'
WHERE o.external_id = 'DEMO-RIVERSIDE' AND f.facility_code = 'ASC-NORTH';

INSERT IGNORE INTO facility_memberships
  (organization_id, facility_id, user_id, role_id)
SELECT o.id, f.id, u.id, r.id
FROM organizations o
JOIN facilities f ON f.organization_id = o.id
JOIN users u ON u.external_subject = 'demo:identity-provider:manager'
JOIN ref_membership_roles r ON r.code = 'manager'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO facility_memberships
  (organization_id, facility_id, user_id, role_id)
SELECT o.id, f.id, u.id, r.id
FROM organizations o
JOIN facilities f ON f.organization_id = o.id
JOIN users u ON u.external_subject = 'demo:identity-provider:inventory'
JOIN ref_membership_roles r ON r.code = 'inventory'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO facility_memberships
  (organization_id, facility_id, user_id, role_id)
SELECT o.id, f.id, u.id, r.id
FROM organizations o
JOIN facilities f ON f.organization_id = o.id
JOIN users u ON u.external_subject = 'demo:identity-provider:clinician'
JOIN ref_membership_roles r ON r.code = 'clinician'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO specialties (organization_id, specialty_code, specialty_name)
SELECT id, 'ORTHO', 'Orthopedics'
FROM organizations
WHERE external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO specialties (organization_id, specialty_code, specialty_name)
SELECT id, 'ENT', 'Ear, Nose, and Throat'
FROM organizations
WHERE external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO surgeons
  (organization_id, specialty_id, surgeon_code, display_name)
SELECT o.id, s.id, 'SUR-CHEN', 'Dr. Casey Chen'
FROM organizations o
JOIN specialties s ON s.organization_id = o.id AND s.specialty_code = 'ORTHO'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO surgeons
  (organization_id, specialty_id, surgeon_code, display_name)
SELECT o.id, s.id, 'SUR-PATEL', 'Dr. Priya Patel'
FROM organizations o
JOIN specialties s ON s.organization_id = o.id AND s.specialty_code = 'ENT'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO procedures
  (organization_id, specialty_id, procedure_code, procedure_name)
SELECT o.id, s.id, 'ORTH-ACL', 'Knee arthroscopy with ACL reconstruction'
FROM organizations o
JOIN specialties s ON s.organization_id = o.id AND s.specialty_code = 'ORTHO'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO procedures
  (organization_id, specialty_id, procedure_code, procedure_name)
SELECT o.id, s.id, 'ENT-TONSIL', 'Tonsillectomy'
FROM organizations o
JOIN specialties s ON s.organization_id = o.id AND s.specialty_code = 'ENT'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO schedule_cases
  (organization_id, facility_id, surgeon_id, procedure_id, case_status_id,
   external_case_id, patient_token, patient_age_band_id, scheduled_start_utc,
   scheduled_end_utc, actual_start_utc, actual_end_utc, room_code, source_system)
SELECT o.id, f.id, sg.id, p.id, st.id,
       'DEMO-CASE-1001', 'demo-patient-token-1001', a.id,
       '2026-12-28 14:00:00.000', '2026-12-28 16:00:00.000',
       NULL, NULL, 'OR-1', 'Demo Scheduler'
FROM organizations o
JOIN facilities f ON f.organization_id = o.id AND f.facility_code = 'ASC-NORTH'
JOIN surgeons sg ON sg.organization_id = o.id AND sg.surgeon_code = 'SUR-CHEN'
JOIN procedures p ON p.organization_id = o.id AND p.procedure_code = 'ORTH-ACL'
JOIN ref_case_statuses st ON st.code = 'confirmed'
JOIN ref_age_bands a ON a.code = '35_49'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO schedule_cases
  (organization_id, facility_id, surgeon_id, procedure_id, case_status_id,
   external_case_id, patient_token, patient_age_band_id, scheduled_start_utc,
   scheduled_end_utc, actual_start_utc, actual_end_utc, room_code, source_system)
SELECT o.id, f.id, sg.id, p.id, st.id,
       'DEMO-CASE-1002', 'demo-patient-token-1002', a.id,
       '2026-12-27 13:30:00.000', '2026-12-27 15:00:00.000',
       '2026-12-27 13:35:00.000', '2026-12-27 14:50:00.000',
       'OR-2', 'Demo Scheduler'
FROM organizations o
JOIN facilities f ON f.organization_id = o.id AND f.facility_code = 'ASC-EAST'
JOIN surgeons sg ON sg.organization_id = o.id AND sg.surgeon_code = 'SUR-PATEL'
JOIN procedures p ON p.organization_id = o.id AND p.procedure_code = 'ENT-TONSIL'
JOIN ref_case_statuses st ON st.code = 'completed'
JOIN ref_age_bands a ON a.code = '18_34'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO supply_items
  (organization_id, item_category_id, base_unit_id, item_code, item_name,
   description, manufacturer, manufacturer_catalog_number)
SELECT o.id, c.id, u.id, 'SUP-ACL-GRAFT', 'Sterile ACL graft',
       'Fictitious graft used for demo preference and usage records.',
       'Demo Biomedical', 'DBG-ACL-100'
FROM organizations o
JOIN ref_item_categories c ON c.code = 'implant'
JOIN ref_unit_of_measures u ON u.code = 'each'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO supply_items
  (organization_id, item_category_id, base_unit_id, item_code, item_name,
   description, manufacturer, manufacturer_catalog_number)
SELECT o.id, c.id, u.id, 'SUP-GLOVE-M', 'Sterile glove, medium',
       'Fictitious medium sterile glove for inventory balancing.',
       'Demo Medical', 'DMG-M-50'
FROM organizations o
JOIN ref_item_categories c ON c.code = 'protective_equipment'
JOIN ref_unit_of_measures u ON u.code = 'box'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO supply_items
  (organization_id, item_category_id, base_unit_id, item_code, item_name,
   description, manufacturer, manufacturer_catalog_number)
SELECT o.id, c.id, u.id, 'SUP-SUTURE-30', 'Absorbable suture 3-0',
       'Fictitious absorbable suture for preference-card examples.',
       'Demo Surgical', 'DSS-30-12'
FROM organizations o
JOIN ref_item_categories c ON c.code = 'consumable'
JOIN ref_unit_of_measures u ON u.code = 'pack'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO vendors
  (organization_id, vendor_code, vendor_name, contact_email)
SELECT id, 'VEND-DEMO', 'Demo Surgical Supply',
       'orders@demosurgical.example'
FROM organizations
WHERE external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO item_vendors
  (organization_id, item_id, vendor_id, vendor_item_code, purchase_unit_id,
   units_per_purchase_unit, unit_cost, lead_time_days, minimum_order_quantity, preferred)
SELECT o.id, i.id, v.id, 'DS-ACL-100', u.id, 1.0000, 850.0000, 5, 1.0000, TRUE
FROM organizations o
JOIN supply_items i ON i.organization_id = o.id AND i.item_code = 'SUP-ACL-GRAFT'
JOIN vendors v ON v.organization_id = o.id AND v.vendor_code = 'VEND-DEMO'
JOIN ref_unit_of_measures u ON u.code = 'each'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO item_vendors
  (organization_id, item_id, vendor_id, vendor_item_code, purchase_unit_id,
   units_per_purchase_unit, unit_cost, lead_time_days, minimum_order_quantity, preferred)
SELECT o.id, i.id, v.id, 'DS-GLOVE-M-50', u.id, 50.0000, 42.5000, 3, 2.0000, TRUE
FROM organizations o
JOIN supply_items i ON i.organization_id = o.id AND i.item_code = 'SUP-GLOVE-M'
JOIN vendors v ON v.organization_id = o.id AND v.vendor_code = 'VEND-DEMO'
JOIN ref_unit_of_measures u ON u.code = 'box'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO inventory_locations
  (organization_id, facility_id, location_code, location_name, location_type_id)
SELECT o.id, f.id, 'CENTRAL-NORTH', 'North Central Store', lt.id
FROM organizations o
JOIN facilities f ON f.organization_id = o.id AND f.facility_code = 'ASC-NORTH'
JOIN ref_inventory_location_types lt ON lt.code = 'central_store'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO inventory_locations
  (organization_id, facility_id, location_code, location_name, location_type_id)
SELECT o.id, f.id, 'OR-EAST-CORE', 'East Operating Room Core', lt.id
FROM organizations o
JOIN facilities f ON f.organization_id = o.id AND f.facility_code = 'ASC-EAST'
JOIN ref_inventory_location_types lt ON lt.code = 'operating_room'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO inventory_lots
  (organization_id, facility_id, location_id, item_id, lot_code, serial_number,
   received_at, expiration_date, quantity_on_hand, unit_cost)
SELECT o.id, f.id, l.id, i.id, 'DEMO-LOT-ACL-001', '',
       '2026-12-01 16:00:00.000', '2027-06-30',
       8.0000, 850.0000
FROM organizations o
JOIN facilities f ON f.organization_id = o.id AND f.facility_code = 'ASC-NORTH'
JOIN inventory_locations l ON l.organization_id = o.id AND l.location_code = 'CENTRAL-NORTH'
JOIN supply_items i ON i.organization_id = o.id AND i.item_code = 'SUP-ACL-GRAFT'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO inventory_lots
  (organization_id, facility_id, location_id, item_id, lot_code, serial_number,
   received_at, expiration_date, quantity_on_hand, unit_cost)
SELECT o.id, f.id, l.id, i.id, 'DEMO-LOT-GLOVE-001', '',
       '2026-12-10 16:00:00.000', '2028-12-31',
       20.0000, 0.8500
FROM organizations o
JOIN facilities f ON f.organization_id = o.id AND f.facility_code = 'ASC-EAST'
JOIN inventory_locations l ON l.organization_id = o.id AND l.location_code = 'OR-EAST-CORE'
JOIN supply_items i ON i.organization_id = o.id AND i.item_code = 'SUP-GLOVE-M'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO purchase_orders
  (organization_id, facility_id, vendor_id, order_status_id, order_number,
   ordered_at, expected_delivery_date, currency_code, external_order_id, created_by_user_id)
SELECT o.id, f.id, v.id, st.id, 'DEMO-PO-2026-001',
       '2026-12-20 18:00:00.000', '2026-12-27', 'USD',
       'DEMO-ERP-PO-001',
       (SELECT id FROM users WHERE external_subject = 'demo:identity-provider:inventory')
FROM organizations o
JOIN facilities f ON f.organization_id = o.id AND f.facility_code = 'ASC-NORTH'
JOIN vendors v ON v.organization_id = o.id AND v.vendor_code = 'VEND-DEMO'
JOIN ref_order_statuses st ON st.code = 'submitted'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO purchase_order_lines
  (organization_id, purchase_order_id, item_id, item_vendor_id,
   quantity_ordered, quantity_received, purchase_unit_id,
   units_per_purchase_unit, unit_cost, expected_expiration_date)
SELECT o.id, po.id, i.id, iv.id, 2.0000, 0.0000, u.id,
       1.0000, 850.0000, '2027-06-30'
FROM organizations o
JOIN purchase_orders po ON po.organization_id = o.id AND po.order_number = 'DEMO-PO-2026-001'
JOIN supply_items i ON i.organization_id = o.id AND i.item_code = 'SUP-ACL-GRAFT'
JOIN item_vendors iv ON iv.organization_id = o.id AND iv.item_id = i.id
JOIN ref_unit_of_measures u ON u.code = 'each'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO preference_cards
  (organization_id, facility_id, surgeon_id, procedure_id, card_name, created_by_user_id)
SELECT o.id, f.id, sg.id, p.id, 'Chen ACL Standard',
       (SELECT id FROM users WHERE external_subject = 'demo:identity-provider:manager')
FROM organizations o
JOIN facilities f ON f.organization_id = o.id AND f.facility_code = 'ASC-NORTH'
JOIN surgeons sg ON sg.organization_id = o.id AND sg.surgeon_code = 'SUR-CHEN'
JOIN procedures p ON p.organization_id = o.id AND p.procedure_code = 'ORTH-ACL'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO preference_card_revisions
  (organization_id, preference_card_id, revision_number, revision_status_id,
   effective_from, source_type_id, change_summary, approved_by_user_id, approved_at,
   created_by_user_id)
SELECT o.id, pc.id, 1, rs.id, '2026-12-01', src.id,
       'Initial demo card for the ACL procedure.',
       (SELECT id FROM users WHERE external_subject = 'demo:identity-provider:manager'),
       '2026-12-02 18:00:00.000',
       (SELECT id FROM users WHERE external_subject = 'demo:identity-provider:manager')
FROM organizations o
JOIN preference_cards pc ON pc.organization_id = o.id AND pc.card_name = 'Chen ACL Standard'
JOIN ref_preference_revision_statuses rs ON rs.code = 'active'
JOIN ref_preference_card_source_types src ON src.code = 'manual'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO preference_card_lines
  (organization_id, revision_id, item_id, expected_quantity, unit_id,
   units_per_line_unit, required, sequence_number, notes)
SELECT o.id, r.id, i.id, 1.0000, u.id, 1.0000, TRUE, 10,
       'Primary graft for ACL reconstruction.'
FROM organizations o
JOIN preference_card_revisions r ON r.organization_id = o.id AND r.revision_number = 1
JOIN preference_cards pc ON pc.id = r.preference_card_id
JOIN supply_items i ON i.organization_id = o.id AND i.item_code = 'SUP-ACL-GRAFT'
JOIN ref_unit_of_measures u ON u.code = 'each'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO preference_card_lines
  (organization_id, revision_id, item_id, expected_quantity, unit_id,
   units_per_line_unit, required, sequence_number, notes)
SELECT o.id, r.id, i.id, 2.0000, u.id, 50.0000, TRUE, 20,
       'Demo box count: 2 boxes, converted to 100 base glove units.'
FROM organizations o
JOIN preference_card_revisions r ON r.organization_id = o.id AND r.revision_number = 1
JOIN preference_cards pc ON pc.id = r.preference_card_id
JOIN supply_items i ON i.organization_id = o.id AND i.item_code = 'SUP-GLOVE-M'
JOIN ref_unit_of_measures u ON u.code = 'box'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO case_supply_usage
  (organization_id, schedule_case_id, item_id, preference_card_line_id,
   expected_quantity, issued_quantity, used_quantity, wasted_quantity,
   returned_quantity, unit_cost)
SELECT o.id, sc.id, i.id, pcl.id, 1.0000, 1.0000, 1.0000, 0.0000, 0.0000,
       850.0000
FROM organizations o
JOIN schedule_cases sc ON sc.organization_id = o.id AND sc.external_case_id = 'DEMO-CASE-1001'
JOIN supply_items i ON i.organization_id = o.id AND i.item_code = 'SUP-ACL-GRAFT'
JOIN preference_card_revisions r ON r.organization_id = o.id AND r.revision_number = 1
JOIN preference_card_lines pcl ON pcl.revision_id = r.id AND pcl.item_id = i.id
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO case_supply_usage
  (organization_id, schedule_case_id, item_id, preference_card_line_id,
   expected_quantity, issued_quantity, used_quantity, wasted_quantity,
   returned_quantity, unit_cost)
SELECT o.id, sc.id, i.id, pcl.id, 100.0000, 100.0000, 80.0000, 10.0000, 10.0000,
       0.8500
FROM organizations o
JOIN schedule_cases sc ON sc.organization_id = o.id AND sc.external_case_id = 'DEMO-CASE-1001'
JOIN supply_items i ON i.organization_id = o.id AND i.item_code = 'SUP-GLOVE-M'
JOIN preference_card_revisions r ON r.organization_id = o.id AND r.revision_number = 1
JOIN preference_card_lines pcl ON pcl.revision_id = r.id AND pcl.item_id = i.id
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO supply_usage_events
  (organization_id, case_supply_usage_id, event_type_id, quantity,
   source_event_id, occurred_at, source_system, recorded_by_user_id)
SELECT o.id, cu.id, et.id, 1.0000, 'DEMO-USAGE-ISSUE-ACL',
       '2026-12-28 14:10:00.000', 'Demo Scanner',
       (SELECT id FROM users WHERE external_subject = 'demo:identity-provider:inventory')
FROM organizations o
JOIN case_supply_usage cu ON cu.organization_id = o.id
JOIN schedule_cases sc ON sc.id = cu.schedule_case_id
     AND sc.external_case_id = 'DEMO-CASE-1001'
JOIN supply_items i ON i.id = cu.item_id AND i.item_code = 'SUP-ACL-GRAFT'
JOIN ref_usage_event_types et ON et.code = 'issued'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO inventory_transactions
  (organization_id, facility_id, location_id, item_id, inventory_lot_id,
   transaction_type_id, schedule_case_id, quantity_delta, unit_cost,
   occurred_at, source_reference, note, created_by_user_id)
SELECT o.id, f.id, l.id, i.id, lot.id, tt.id, sc.id,
       -1.0000, 850.0000, '2026-12-28 14:10:00.000',
       'DEMO-TX-ACL-ISSUE', 'Demo case issue',
       (SELECT id FROM users WHERE external_subject = 'demo:identity-provider:inventory')
FROM organizations o
JOIN facilities f ON f.organization_id = o.id AND f.facility_code = 'ASC-NORTH'
JOIN inventory_locations l ON l.organization_id = o.id AND l.location_code = 'CENTRAL-NORTH'
JOIN supply_items i ON i.organization_id = o.id AND i.item_code = 'SUP-ACL-GRAFT'
JOIN inventory_lots lot ON lot.organization_id = o.id AND lot.lot_code = 'DEMO-LOT-ACL-001'
JOIN ref_inventory_transaction_types tt ON tt.code = 'case_issue'
JOIN schedule_cases sc ON sc.organization_id = o.id AND sc.external_case_id = 'DEMO-CASE-1001'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO ai_recommendations
  (organization_id, facility_id, recommendation_type_id, recommendation_status_id,
   schedule_case_id, created_by_user_id, model_provider, model_name, model_version,
   prompt_version, input_snapshot, summary, rationale, confidence,
   generated_at, reviewed_by_user_id, reviewed_at, review_note)
SELECT o.id, f.id, rt.id, rs.id, sc.id, NULL,
       'demo-provider', 'demo-forecast', '1.0', 'demo-prompt-1',
       JSON_OBJECT('demo', TRUE, 'patient_identifiers', FALSE),
       'Review an ACL graft reorder for the north facility.',
       'Current lot quantity is below the projected case demand.',
       0.9100, '2026-12-26 19:00:00.000',
       (SELECT id FROM users WHERE external_subject = 'demo:identity-provider:manager'),
       '2026-12-26 19:15:00.000', 'Demo approval for training purposes.'
FROM organizations o
JOIN facilities f ON f.organization_id = o.id AND f.facility_code = 'ASC-NORTH'
JOIN schedule_cases sc ON sc.organization_id = o.id AND sc.external_case_id = 'DEMO-CASE-1001'
JOIN ref_recommendation_types rt ON rt.code = 'reorder'
JOIN ref_recommendation_statuses rs ON rs.code = 'pending_review'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO ai_recommendation_items
  (organization_id, recommendation_id, item_id, item_vendor_id,
   current_quantity, proposed_quantity, proposed_order_quantity,
   estimated_unit_cost, reason)
SELECT o.id, ar.id, i.id, iv.id, 7.0000, 5.0000, 2.0000,
       850.0000, 'Maintain a two-graft safety buffer for upcoming demand.'
FROM organizations o
JOIN ai_recommendations ar ON ar.organization_id = o.id
JOIN supply_items i ON i.organization_id = o.id AND i.item_code = 'SUP-ACL-GRAFT'
JOIN item_vendors iv ON iv.organization_id = o.id AND iv.item_id = i.id
WHERE o.external_id = 'DEMO-RIVERSIDE'
LIMIT 1;

INSERT IGNORE INTO assistant_conversations
  (organization_id, facility_id, user_id, title, context_case_id, context_type_id,
   started_at, last_message_at)
SELECT o.id, f.id,
       (SELECT id FROM users WHERE external_subject = 'demo:identity-provider:manager'),
       'Demo schedule inventory review', sc.id, ct.id,
       '2026-12-26 20:00:00.000', '2026-12-26 20:01:30.000'
FROM organizations o
JOIN facilities f ON f.organization_id = o.id AND f.facility_code = 'ASC-NORTH'
JOIN schedule_cases sc ON sc.organization_id = o.id AND sc.external_case_id = 'DEMO-CASE-1001'
JOIN ref_assistant_context_types ct ON ct.code = 'schedule'
WHERE o.external_id = 'DEMO-RIVERSIDE';

INSERT IGNORE INTO assistant_messages
  (organization_id, conversation_id, message_role_id, content, model_provider,
   model_name, prompt_version, tool_metadata, token_input_count, token_output_count)
SELECT o.id, ac.id, mr.id,
       'Which supplies are expected for the demo ACL case?',
       NULL, NULL, 'demo-prompt-1', JSON_OBJECT('demo', TRUE), 18, NULL
FROM organizations o
JOIN assistant_conversations ac ON ac.organization_id = o.id
JOIN ref_message_roles mr ON mr.code = 'user'
WHERE o.external_id = 'DEMO-RIVERSIDE'
LIMIT 1;

INSERT IGNORE INTO assistant_messages
  (organization_id, conversation_id, message_role_id, content, model_provider,
   model_name, prompt_version, tool_metadata, token_input_count, token_output_count)
SELECT o.id, ac.id, mr.id,
       'The demo card expects one ACL graft and two medium-glove boxes.',
       'demo-provider', 'demo-assistant', 'demo-prompt-1',
       JSON_OBJECT('tools', JSON_ARRAY('demo_schedule_lookup')),
       42, 19
FROM organizations o
JOIN assistant_conversations ac ON ac.organization_id = o.id
JOIN ref_message_roles mr ON mr.code = 'assistant'
WHERE o.external_id = 'DEMO-RIVERSIDE'
LIMIT 1;

INSERT IGNORE INTO audit_events
  (organization_id, facility_id, user_id, action_code, entity_type, entity_id,
   occurred_at, source_system, details)
SELECT o.id, f.id,
       (SELECT id FROM users WHERE external_subject = 'demo:identity-provider:manager'),
       'demo.preference_card.reviewed', 'preference_card', pc.id,
       '2026-12-26 19:15:00.000', 'Demo App',
       JSON_OBJECT('record_type', 'demo', 'decision', 'approved')
FROM organizations o
JOIN facilities f ON f.organization_id = o.id AND f.facility_code = 'ASC-NORTH'
JOIN preference_cards pc ON pc.organization_id = o.id AND pc.card_name = 'Chen ACL Standard'
WHERE o.external_id = 'DEMO-RIVERSIDE';
