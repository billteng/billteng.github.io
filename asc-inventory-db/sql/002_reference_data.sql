USE asc_inventory;

INSERT INTO ref_case_statuses (code, label, sort_order) VALUES
  ('scheduled', 'Scheduled', 10),
  ('confirmed', 'Confirmed', 20),
  ('in_progress', 'In progress', 30),
  ('completed', 'Completed', 40),
  ('cancelled', 'Cancelled', 50),
  ('no_show', 'No show', 60);

INSERT INTO ref_membership_roles (code, label) VALUES
  ('admin', 'Administrator'),
  ('manager', 'Manager'),
  ('inventory', 'Inventory manager'),
  ('clinician', 'Clinician'),
  ('analyst', 'Analyst');

INSERT INTO ref_age_bands (code, label, minimum_years, maximum_years) VALUES
  ('under_18', 'Under 18', NULL, 17),
  ('18_34', '18-34', 18, 34),
  ('35_49', '35-49', 35, 49),
  ('50_64', '50-64', 50, 64),
  ('65_plus', '65+', 65, NULL),
  ('unknown', 'Unknown / not provided', NULL, NULL);

INSERT INTO ref_unit_of_measures (code, label, dimension) VALUES
  ('each', 'Each', 'count'),
  ('box', 'Box', 'count'),
  ('pack', 'Pack', 'count'),
  ('mL', 'Milliliter', 'volume'),
  ('L', 'Liter', 'volume'),
  ('g', 'Gram', 'mass'),
  ('kg', 'Kilogram', 'mass'),
  ('cm', 'Centimeter', 'length'),
  ('m', 'Meter', 'length');

INSERT INTO ref_item_categories (code, label) VALUES
  ('consumable', 'Consumable'),
  ('implant', 'Implant'),
  ('instrument', 'Instrument'),
  ('pharmaceutical', 'Pharmaceutical'),
  ('protective_equipment', 'Protective equipment'),
  ('other', 'Other');

INSERT INTO ref_inventory_location_types (code, label) VALUES
  ('central_store', 'Central store'),
  ('operating_room', 'Operating room'),
  ('sterile_core', 'Sterile core'),
  ('consignment', 'Consignment'),
  ('other', 'Other');

INSERT INTO ref_inventory_transaction_types (code, label, quantity_sign) VALUES
  ('receipt', 'Purchase receipt', 1),
  ('case_issue', 'Issued to case', -1),
  ('case_return', 'Returned from case', 1),
  ('waste', 'Wasted / expired', -1),
  ('transfer_in', 'Transfer in', 1),
  ('transfer_out', 'Transfer out', -1),
  ('adjustment_in', 'Positive stock adjustment', 1),
  ('adjustment_out', 'Negative stock adjustment', -1);

INSERT INTO ref_order_statuses (code, label, sort_order) VALUES
  ('draft', 'Draft', 10),
  ('submitted', 'Submitted', 20),
  ('acknowledged', 'Acknowledged', 30),
  ('partially_received', 'Partially received', 40),
  ('received', 'Received', 50),
  ('cancelled', 'Cancelled', 60);

INSERT INTO ref_usage_event_types (code, label) VALUES
  ('scanned', 'Scanned'),
  ('issued', 'Issued'),
  ('used', 'Used'),
  ('wasted', 'Wasted'),
  ('returned', 'Returned'),
  ('correction', 'Correction');

INSERT INTO ref_recommendation_types (code, label) VALUES
  ('reorder', 'Reorder quantity'),
  ('expiration_risk', 'Expiration risk'),
  ('preference_card', 'Preference-card optimization'),
  ('schedule_demand', 'Schedule demand forecast');

INSERT INTO ref_recommendation_statuses (code, label) VALUES
  ('pending_review', 'Pending review'),
  ('accepted', 'Accepted'),
  ('rejected', 'Rejected'),
  ('applied', 'Applied'),
  ('expired', 'Expired');

INSERT INTO ref_message_roles (code, label) VALUES
  ('system', 'System'),
  ('user', 'User'),
  ('assistant', 'Assistant'),
  ('tool', 'Tool');

INSERT INTO ref_preference_revision_statuses (code, label) VALUES
  ('draft', 'Draft'),
  ('active', 'Active'),
  ('retired', 'Retired');

INSERT INTO ref_preference_card_source_types (code, label) VALUES
  ('manual', 'Manual'),
  ('imported', 'Imported'),
  ('ai_proposed', 'AI proposed');

INSERT INTO ref_assistant_context_types (code, label) VALUES
  ('general', 'General'),
  ('schedule', 'Schedule'),
  ('preference_card', 'Preference card'),
  ('inventory', 'Inventory');
