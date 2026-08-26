# frozen_string_literal: true

require_relative '../../../../integration_spec_helper'
require_relative '../placeholder_test_helper'

::RSpec.describe 'Workflow Shared Field Placeholders', type: :request do
  include ::Catalog::ItemHelper
  include ::TicketHelper
  include ::WorkflowsHelper
  include ::PlaceholderTestHelper

  before_all do
    @account = make_account_current

    # Cleanup existing shared fields to prevent limit_reached errors
    begin
      reference_form = @account.workspaces.first.service_catalog_reference_form
      if reference_form
        begin
          fields = reference_form.fields
          fields.each { |field| reference_form.delete_field(field.id) rescue nil }
        rescue
          # Ignore cleanup errors
        end
      end
    rescue
    # Ignore cleanup errors
    end
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:agent_user) { create(:user_agent) }
  let(:workspace) { Account.current.workspaces.first }
  let(:workspace_id) { workspace.display_id }
  let(:category) { create_service_category }
  let(:timestamp) { Time.now.to_i }

  # Base headers required by integration_spec_helper
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json'
    }
  end

  # Admin headers for shared field creation/linking (requires admin privileges)
  let(:admin_headers) do
    headers.merge(
      'Authorization' => generate_authorization_header(admin_user),
      'HTTP_COOKIE' => generate_cookie(admin_user)
    )
  end

  # Agent headers for placing service request
  let(:agent_headers) do
    headers.merge(
      'Authorization' => generate_authorization_header(agent_user),
      'HTTP_COOKIE' => generate_cookie(agent_user)
    )
  end

  # ============================================================================
  # FIELD CONFIGURATIONS - Shared field specific configs
  # ============================================================================

  def shared_field_configs
    build_field_configs(timestamp: timestamp, prefix: 'SF')
  end

  # ============================================================================
  # TEST CASES
  # ============================================================================

  describe 'Shared Field Placeholder Resolution in Workflow' do
    before do
      setup_placeholder_test_environment
      enable_flag(:itsm_wf_sf_placeholders)
    end

    after do
      teardown_placeholder_test_environment
      clear_flag(:itsm_wf_sf_placeholders)
    end

    it 'resolves all shared field types (text, url, number, decimal, checkbox, content, date-only, date-time, paragraph, dropdown, multi-select) with ISO date variants in workflow add_note action',
       testID: %w[TC-61797850 TC-61797851 TC-61797852 TC-61797853 TC-61797856 TC-61797854 TC-61797855 TC-61797865 TC-61797864 TC-61797857 TC-61797859 TC-61797890 TC-61797891] do
      make_account_current
      workspace.make_current

      # Step 1: Create all shared fields
      field_configs = shared_field_configs
      created_shared_fields = []

      field_configs.each_with_index do |config, index|
        label = "#{config[:label_prefix]} #{timestamp}"
        shared_field = create_shared_field(
          field_type: config[:field_type],
          label: label,
          field_options: config[:field_options] || {},
          choices: config[:choices],
          position: index + 1
        )
        created_shared_fields << shared_field.merge(config: config)
      end

      # Step 2: Create a service item
      make_account_current
      service_item = create_test_service_item

      # Step 3: Link all shared fields to the service item
      shared_field_ids = created_shared_fields.map { |sf| sf[:id] }
      link_shared_fields_to_service_item(shared_field_ids: shared_field_ids, service_item: service_item)

      # Step 4: Build placeholder names (regular + ISO variants for date fields)
      placeholders = created_shared_fields.map { |sf| build_shared_field_placeholder(shared_field_name: sf[:name]) }

      # Also build _iso placeholders for date fields (date-only and date-time)
      created_shared_fields.each do |sf|
        next unless sf[:config][:iso_variant]
        placeholders << build_shared_field_placeholder(shared_field_name: sf[:name], suffix: '_iso')
      end

      # Step 5: Create workflow with all placeholders
      note_prefix = 'SF Values: '
      create_workflow_with_placeholders(placeholders: placeholders, note_prefix: note_prefix)

      # Step 6: Find derived fields and build custom_fields for request
      derived_fields = find_derived_fields(service_item: service_item, shared_fields: created_shared_fields)

      # Step 7: Build custom_fields for request
      custom_fields, expected_values = build_request_data(field_configs: created_shared_fields, fields: derived_fields)

      # Add static ISO expected values (date-only ISO: deterministic YYYY-MM-DD)
      created_shared_fields.each do |sf|
        next unless sf[:config][:iso_variant] && sf[:config][:iso_expected_value]
        expected_values << sf[:config][:iso_expected_value]
      end

      # Step 8: Place service request with all field values
      service_request = place_service_request(service_item: service_item, custom_fields: custom_fields)

      # Compute dynamic ISO expected values (date-time ISO: from stored Time → UTC ISO 8601)
      requested_item = service_request.requested_catalog_items.first
      created_shared_fields.each do |sf|
        next unless sf[:config][:iso_variant] && sf[:config][:iso_expected_value].nil?
        derived_field = derived_fields[sf[:id]]
        stored_time = requested_item.requested_item_value.read_attribute(derived_field.column_name)
        expect(stored_time).to be_a(Time), "Date-time field '#{sf[:name]}' not stored as Time"
        expected_values << stored_time.utc.iso8601(3)
      end

      # Step 9: Verify all placeholder values are resolved in workflow note
      # Regular placeholders: field value formatted per type
      # Date-only ISO: YYYY-MM-DD (e.g., "2026-06-15")
      # Date-time ISO: ISO 8601 with time (e.g., "2026-06-14T18:30:00.000Z")
      verify_workflow_note_contains_values(
        service_request: service_request,
        expected_values: expected_values,
        note_prefix: note_prefix
      )
    end

    # ============================================================================
    # DEPENDENT FIELD TESTS
    # ============================================================================

    it 'resolves dependent field placeholders for all levels (level 1, 2, 3) in workflow add_note action',
       testID: %w[TC-61797858 TC-61797868 TC-61797869] do
      make_account_current
      workspace.make_current

      # Step 1: Create nested shared field (always creates full 3-level structure)
      nested_field = create_nested_shared_field

      # Step 2: Create service item and link shared field
      make_account_current
      service_item = create_test_service_item

      link_shared_fields_to_service_item(shared_field_ids: [nested_field[:id]], service_item: service_item)

      # Step 3: Find derived field and nested fields
      service_item.reload
      derived_field = service_item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == nested_field[:id].to_s
      end
      expect(derived_field).to be_present, 'Derived field not found'

      level2_nested_field = derived_field.fields.first
      expect(level2_nested_field).to be_present, 'Level 2 nested field not found'

      level3_nested_field = level2_nested_field.fields.first
      expect(level3_nested_field).to be_present, 'Level 3 nested field not found'

      # Step 4: Build placeholders for all levels using SHARED field names (not derived).
      # Placeholders are configured with shared field names (e.g., sf_cf_dep_2),
      # not derived field names (e.g., sf_cf_02_dep_2 which includes incrementing identifier).
      level1_shared_name = nested_field[:name]
      level2_shared_name = nested_field[:nested_fields].find { |f| f[:level] == 2 }[:name]
      level3_shared_name = nested_field[:nested_fields].find { |f| f[:level] == 3 }[:name]

      level1_placeholder = build_shared_field_placeholder(shared_field_name: level1_shared_name)
      level2_placeholder = build_shared_field_placeholder(shared_field_name: level2_shared_name)
      level3_placeholder = build_shared_field_placeholder(shared_field_name: level3_shared_name)

      # ============================================================================
      # TEST LEVEL 1: Category placeholder resolution
      # ============================================================================
      note_prefix_l1 = 'Dependent L1: '
      create_workflow_with_placeholders(placeholders: [level1_placeholder], note_prefix: note_prefix_l1)

      custom_fields_l1 = {
        derived_field.api_name.to_sym => nested_field[:test_values][:level1]
      }

      service_request_l1 = place_service_request(service_item: service_item, custom_fields: custom_fields_l1)

      verify_workflow_note_contains_values(
        service_request: service_request_l1,
        expected_values: [nested_field[:test_values][:level1]],
        note_prefix: note_prefix_l1
      )

      # ============================================================================
      # TEST LEVEL 2: Subcategory placeholder resolution
      # ============================================================================
      note_prefix_l2 = 'Dependent L2: '
      create_workflow_with_placeholders(placeholders: [level1_placeholder, level2_placeholder], note_prefix: note_prefix_l2)

      custom_fields_l2 = {
        derived_field.api_name.to_sym => nested_field[:test_values][:level1],
        nested_field_api_name(level2_nested_field.name).to_sym => nested_field[:test_values][:level2]
      }

      service_request_l2 = place_service_request(service_item: service_item, custom_fields: custom_fields_l2)

      verify_workflow_note_contains_values(
        service_request: service_request_l2,
        expected_values: [nested_field[:test_values][:level1], nested_field[:test_values][:level2]],
        note_prefix: note_prefix_l2
      )

      # ============================================================================
      # TEST LEVEL 3: Item placeholder resolution
      # ============================================================================
      note_prefix_l3 = 'Dependent L3: '
      create_workflow_with_placeholders(
        placeholders: [level1_placeholder, level2_placeholder, level3_placeholder],
        note_prefix: note_prefix_l3
      )

      custom_fields_l3 = {
        derived_field.api_name.to_sym => nested_field[:test_values][:level1],
        nested_field_api_name(level2_nested_field.name).to_sym => nested_field[:test_values][:level2],
        nested_field_api_name(level3_nested_field.name).to_sym => nested_field[:test_values][:level3]
      }

      service_request_l3 = place_service_request(service_item: service_item, custom_fields: custom_fields_l3)

      verify_workflow_note_contains_values(
        service_request: service_request_l3,
        expected_values: [
          nested_field[:test_values][:level1],
          nested_field[:test_values][:level2],
          nested_field[:test_values][:level3]
        ],
        note_prefix: note_prefix_l3
      )
    end

    # ============================================================================
    # LOOKUP FIELD TESTS
    # ============================================================================

    it 'resolves single and multi-select agent lookup field placeholders in workflow add_note action',
       testID: %w[TC-61797880 TC-61797881] do
      make_account_current
      workspace.make_current

      # Step 1: Create both lookup shared fields
      single_lookup_field = create_lookup_shared_field(
        field_type: 'custom_lookup_bigint',
        label: "SF Agent Lookup #{timestamp}",
        data_source: '3' # Agent lookup
      )

      multi_lookup_field = create_lookup_shared_field(
        field_type: 'custom_multi_lookup',
        label: "SF Multi Agent Lookup #{timestamp}",
        data_source: '3' # Agent lookup
      )

      # Step 2: Create service item and link both shared fields
      service_item = create_test_service_item
      link_shared_fields_to_service_item(
        shared_field_ids: [single_lookup_field[:id], multi_lookup_field[:id]],
        service_item: service_item
      )

      # Step 3: Find derived fields for both lookup fields
      service_item.reload

      single_derived_field = service_item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == single_lookup_field[:id].to_s
      end
      expect(single_derived_field).to be_present, 'Derived single lookup field not found'

      multi_derived_field = service_item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == multi_lookup_field[:id].to_s
      end
      expect(multi_derived_field).to be_present, 'Derived multi-lookup field not found'

      # Step 4: Build placeholders for both fields (name, id, email variants)
      # Single lookup placeholders
      single_name_placeholder = build_shared_field_placeholder(shared_field_name: single_derived_field.name)
      single_id_placeholder = build_shared_field_placeholder(shared_field_name: "#{single_derived_field.name}", suffix: '_id')
      single_email_placeholder = build_shared_field_placeholder(shared_field_name: "#{single_derived_field.name}", suffix: '_email')

      # Multi lookup placeholders
      multi_name_placeholder = build_shared_field_placeholder(shared_field_name: multi_derived_field.name)
      multi_id_placeholder = build_shared_field_placeholder(shared_field_name: "#{multi_derived_field.name}", suffix: '_id')
      multi_email_placeholder = build_shared_field_placeholder(shared_field_name: "#{multi_derived_field.name}", suffix: '_email')

      # Step 5: Create workflow with all placeholders
      note_prefix = 'Lookup Values: '
      create_workflow_with_placeholders(
        placeholders: [
          single_name_placeholder, single_id_placeholder, single_email_placeholder,
          multi_name_placeholder, multi_id_placeholder, multi_email_placeholder
        ],
        note_prefix: note_prefix
      )

      # Step 6: Place service request with both lookup field values
      # Single lookup: admin_user
      # Multi lookup: admin_user and agent_user
      custom_fields = {
        single_derived_field.api_name.to_sym => admin_user.id,
        multi_derived_field.api_name.to_sym => [admin_user.id, agent_user.id]
      }

      service_request = place_service_request(service_item: service_item, custom_fields: custom_fields)

      # Step 7: Verify all placeholder variants resolve correctly
      # Name placeholders resolve to agent names
      # ID placeholders resolve to agent IDs
      # Email placeholders resolve to agent emails
      verify_workflow_note_contains_values(
        service_request: service_request,
        expected_values: [
          admin_user.name, agent_user.name,           # name values
          admin_user.id.to_s, agent_user.id.to_s,     # id values
          admin_user.email, agent_user.email          # email values
        ],
        note_prefix: note_prefix
      )
    end

    # ============================================================================
    # CUSTOM OBJECT LOOKUP FIELD TESTS
    # ============================================================================

    it 'resolves single and multi-select CO lookup field placeholders in workflow add_note action',
       testID: %w[TC-61797882 TC-61797883] do
      make_account_current
      workspace.make_current

      # Step 1: Create Business Object with Lego entity and records
      co_data = create_co_test_data(identity_values: ['CO Record One', 'CO Record Two'])
      bo = co_data[:bo]

      # Step 2: Create CO lookup shared fields
      single_co_lookup = create_lookup_shared_field(
        field_type: 'custom_lookup_bigint',
        label: "SF CO Lookup #{timestamp}",
        data_source: "bo_#{bo.id}",
        bo_id: bo.id
      )

      multi_co_lookup = create_lookup_shared_field(
        field_type: 'custom_multi_lookup',
        label: "SF Multi CO Lookup #{timestamp}",
        data_source: "bo_#{bo.id}",
        bo_id: bo.id
      )

      # Setup Lego mocks BEFORE linking - needed for:
      # 1. Central publishing during link (get_bo_analytics_module_name REST call)
      # 2. Place-request validation (CO lookup value validation)
      # 3. Workflow execution (CO lookup placeholder resolution)
      setup_co_lego_mocks(co_data: co_data)

      # Step 3: Create service item and link both CO lookup shared fields
      service_item = create_test_service_item
      link_shared_fields_to_service_item(
        shared_field_ids: [single_co_lookup[:id], multi_co_lookup[:id]],
        service_item: service_item
      )

      # Step 4: Find derived fields for both CO lookup fields
      service_item.reload

      single_derived_field = service_item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == single_co_lookup[:id].to_s
      end
      expect(single_derived_field).to be_present, 'Derived CO single lookup field not found'

      multi_derived_field = service_item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == multi_co_lookup[:id].to_s
      end
      expect(multi_derived_field).to be_present, 'Derived CO multi-lookup field not found'

      # Step 5: Build placeholders for both fields (name and id variants only - no email for CO)
      # Single CO lookup placeholders
      single_name_placeholder = build_shared_field_placeholder(shared_field_name: single_derived_field.name)
      single_id_placeholder = build_shared_field_placeholder(shared_field_name: "#{single_derived_field.name}", suffix: '_id')

      # Multi CO lookup placeholders
      multi_name_placeholder = build_shared_field_placeholder(shared_field_name: multi_derived_field.name)
      multi_id_placeholder = build_shared_field_placeholder(shared_field_name: "#{multi_derived_field.name}", suffix: '_id')

      # Step 6: Create workflow with all CO lookup placeholders
      note_prefix = 'CO Lookup Values: '
      create_workflow_with_placeholders(
        placeholders: [
          single_name_placeholder, single_id_placeholder,
          multi_name_placeholder, multi_id_placeholder
        ],
        note_prefix: note_prefix
      )

      # Step 7: Place service request with CO record display IDs
      # Single lookup: bo_display_id = 1
      # Multi lookup: bo_display_id = [1, 2]
      custom_fields = {
        single_derived_field.api_name.to_sym => 1,
        multi_derived_field.api_name.to_sym => [1, 2]
      }

      service_request = place_service_request(service_item: service_item, custom_fields: custom_fields)

      # Step 8: Verify CO lookup placeholder resolution
      # Name placeholders resolve to CO record identity values
      # ID placeholders resolve to bo_display_ids
      # No email variant for CO lookups (email is only for user-based lookups)
      verify_workflow_note_contains_values(
        service_request: service_request,
        expected_values: [
          'CO Record One',                   # single name → identity value
          '1',                               # single id → bo_display_id
          'CO Record One, CO Record Two',    # multi name → comma-separated identity values
          '1, 2'                             # multi id → comma-separated bo_display_ids
        ],
        note_prefix: note_prefix
      )
    end

    # ============================================================================
    # DELETED / ARCHIVED / RENAMED SHARED FIELD TESTS
    # ============================================================================

    it 'does not resolve shared field placeholder after the shared field is deleted',
       testID: %w[TC-61797910] do
      make_account_current
      workspace.make_current

      # Step 1: Create a text shared field
      shared_field = create_shared_field(
        field_type: 'custom_text',
        label: "SF Deletable Text #{timestamp}"
      )

      # Step 2: Create service item and link the shared field
      service_item = create_test_service_item
      link_shared_fields_to_service_item(
        shared_field_ids: [shared_field[:id]],
        service_item: service_item
      )
      
      # Step 3: Find derived field and build placeholder
      service_item.reload
      derived_field = service_item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == shared_field[:id].to_s
      end
      expect(derived_field).to be_present, 'Derived field not found after linking'

      sf_placeholder = build_shared_field_placeholder(shared_field_name: derived_field.name)

      # Step 4: Create workflow (fires on both create and update events)
      note_prefix = 'Deleted SF: '
      create_workflow_with_placeholders(placeholders: [sf_placeholder], note_prefix: note_prefix)

      # Step 5: Place service request BEFORE deletion — create event triggers, placeholder should resolve
      text_value_before = "BeforeDelete_#{timestamp}"
      custom_fields_before = { derived_field.api_name.to_sym => text_value_before }

      service_request_before = place_service_request(service_item: service_item, custom_fields: custom_fields_before)

      verify_workflow_note_contains_values(
        service_request: service_request_before,
        expected_values: [text_value_before],
        note_prefix: note_prefix
      )

      # Step 6: Delete the shared field and hard-delete derived field on the service item
      # (formserv's field_associations_count_get HTTP call is unavailable in tests,
      #  so we pass linked_service_items for explicit derived-field cleanup)
      delete_shared_field(shared_field_id: shared_field[:id], linked_service_items: [service_item])

      # Step 7: Verify derived field is hard-deleted (completely removed) from the service item
      service_item.reload
      deleted_derived = service_item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == shared_field[:id].to_s
      end
      expect(deleted_derived).to be_nil,
        'Derived field should be completely removed after shared field hard-delete'

      # Step 8: Update the existing service request to trigger the update event
      # The ticket already has the field value stored in the DB, but the derived field
      # is hard-deleted → load_item_shared_fields (via derived_fields) won't find it.
      make_account_current
      Sidekiq::Testing.inline! do
        service_request_before.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        service_request_before.save!
        trigger_workflow(service_request: service_request_before, event: { 'service_request' => 'update' })
      end

      # Step 9: Verify the placeholder is NOT resolved in the update-triggered note
      notes_after = service_request_before.notes.reload
      # Find the LATEST note with our prefix (update-triggered, not the original create-triggered one)
      workflow_notes = notes_after.select { |note| note.body_html&.include?(note_prefix) }
      expect(workflow_notes.size).to be >= 2,
        'Expected at least 2 workflow notes (create + update trigger)'

      latest_note = workflow_notes.max_by(&:created_at)
      expect(latest_note.body_html).not_to include(text_value_before),
        'Deleted shared field placeholder should NOT resolve to the stored value on SR update'
    end

    it 'resolves archived shared field placeholder — archived at shared field and service item level',
       testID: %w[TC-61797911] do
      make_account_current
      workspace.make_current

      # Step 1: Create a text shared field
      shared_field = create_shared_field(
        field_type: 'custom_text',
        label: "SF Archivable Text #{timestamp}"
      )

      # Step 2: Create service item and link the shared field
      service_item = create_test_service_item
      link_shared_fields_to_service_item(
        shared_field_ids: [shared_field[:id]],
        service_item: service_item
      )

      # Step 3: Find derived field and build placeholder
      service_item.reload
      derived_field = service_item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == shared_field[:id].to_s
      end
      expect(derived_field).to be_present, 'Derived field not found after linking'

      sf_placeholder = build_shared_field_placeholder(shared_field_name: derived_field.name)

      # Step 4: Create workflow with the placeholder (fires on both create and update events)
      note_prefix = 'Archived SF: '
      create_workflow_with_placeholders(placeholders: [sf_placeholder], note_prefix: note_prefix)

      # ============================================================================
      # PHASE 1: Archive at SHARED FIELD level (reference form)
      # ============================================================================

      # Step 5: Archive the shared field on the reference form
      archive_shared_field(shared_field_id: shared_field[:id])

      # Step 6: Verify derived field is NOT deleted (archiving does not delete derived fields)
      service_item.reload
      archived_derived = service_item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == shared_field[:id].to_s && !f.deleted
      end
      expect(archived_derived).to be_present,
        'Derived field should still exist (not deleted) after archiving shared field'

      # Step 7: Place service request with a value — placeholder should resolve
      # Archiving a shared field does NOT remove the derived field from the item.
      text_value = "ArchivedFieldValue_#{timestamp}"
      custom_fields = { archived_derived.api_name.to_sym => text_value }

      service_request = place_service_request(service_item: service_item, custom_fields: custom_fields)

      verify_workflow_note_contains_values(
        service_request: service_request,
        expected_values: [text_value],
        note_prefix: note_prefix
      )

      # ============================================================================
      # PHASE 2: Archive at SERVICE ITEM level (derived field on the item)
      # ============================================================================

      # Step 8: Archive the derived field directly on the service item
      # (sets field_options.archived = 'true' on the item's field)
      archive_service_item_field(service_item: service_item, field: archived_derived)

      # Step 9: Verify the derived field is archived but still present
      service_item.reload
      si_archived_field = service_item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == shared_field[:id].to_s
      end
      expect(si_archived_field).to be_present,
        'Derived field should still exist after SI-level archive'
      expect(si_archived_field.archived?).to be(true),
        'Derived field should be marked as archived on the service item'

      # Step 10: Update the existing service request to trigger the update event
      # The field value is already stored in the DB from the previous request.
      # However, load_item_shared_fields has `next if derived_field.archived?`
      # so archived derived fields are excluded from the sf_ mapping.
      make_account_current
      Sidekiq::Testing.inline! do
        service_request.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        service_request.save!
        trigger_workflow(service_request: service_request, event: { 'service_request' => 'update' })
      end

      # Step 11: Verify the placeholder does NOT resolve after SI-level archive
      # Unlike shared-field-level archive (Phase 1), archiving the derived field
      # on the service item itself causes load_item_shared_fields to skip it,
      # so the sf_ placeholder won't resolve.
      notes = service_request.notes.reload
      workflow_notes = notes.select { |note| note.body_html&.include?(note_prefix) }
      expect(workflow_notes.size).to be >= 2,
        'Expected at least 2 workflow notes (create + update trigger)'

      latest_note = workflow_notes.max_by(&:created_at)
      expect(latest_note.body_html).not_to include(text_value),
        'Placeholder should NOT resolve after field is archived at service item level'
    end

    it 'resolves shared field placeholder correctly after the source shared field label is renamed',
       testID: %w[TC-61797912] do
      make_account_current
      workspace.make_current

      # Step 1: Create a text shared field with the original label
      original_label = "SF Original Label #{timestamp}"
      shared_field = create_shared_field(
        field_type: 'custom_text',
        label: original_label
      )

      # Step 2: Create service item and link the shared field
      service_item = create_test_service_item
      link_shared_fields_to_service_item(
        shared_field_ids: [shared_field[:id]],
        service_item: service_item
      )

      # Step 3: Find derived field BEFORE rename
      service_item.reload
      derived_field_before = service_item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == shared_field[:id].to_s
      end
      expect(derived_field_before).to be_present, 'Derived field not found after linking'

      original_derived_name = derived_field_before.name
      sf_placeholder = build_shared_field_placeholder(shared_field_name: original_derived_name)

      # Step 4: Create workflow with the placeholder
      note_prefix = 'Renamed SF: '
      create_workflow_with_placeholders(placeholders: [sf_placeholder], note_prefix: note_prefix)

      # Step 5: Place service request BEFORE rename — placeholder should resolve
      text_value_before = "BeforeRename_#{timestamp}"
      custom_fields_before = { derived_field_before.api_name.to_sym => text_value_before }

      service_request_before = place_service_request(service_item: service_item, custom_fields: custom_fields_before)

      verify_workflow_note_contains_values(
        service_request: service_request_before,
        expected_values: [text_value_before],
        note_prefix: note_prefix
      )

      # Step 6: Rename the shared field label (updates reference form + derived field on SI)
      new_label = "SF Renamed Label #{timestamp}"
      update_shared_field_label(shared_field_id: shared_field[:id], new_label: new_label, linked_service_items: [service_item])

      # Step 7: Verify derived field reflects the label change but name stays the same
      # Field name is immutable — set at creation time and never changes on label update.
      service_item.reload
      derived_field_after = service_item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == shared_field[:id].to_s
      end
      expect(derived_field_after).to be_present, 'Derived field not found after rename'
      expect(derived_field_after.label).to eq(new_label),
        "Derived field label should be updated to '#{new_label}', got '#{derived_field_after.label}'"
      expect(derived_field_after.name).to eq(original_derived_name),
        'Field name should remain unchanged after label rename'

      # Step 8: Place service request AFTER rename — placeholder should still resolve
      # Since the name is immutable, the same placeholder continues to work.
      text_value_after = "AfterRename_#{timestamp}"
      custom_fields_after = { derived_field_after.api_name.to_sym => text_value_after }

      service_request_after = place_service_request(service_item: service_item, custom_fields: custom_fields_after)

      verify_workflow_note_contains_values(
        service_request: service_request_after,
        expected_values: [text_value_after],
        note_prefix: note_prefix
      )
    end

    # ============================================================================
    # MULTI-ITEM SHARED FIELD RESOLUTION — LAST MATCH WINS
    # ============================================================================

    it 'resolves shared field placeholder to the last matched service item value when multiple items share the same field, with fallback to previous item',
       testID: %w[TC-61797920 TC-61797921 TC-61797922] do
      make_account_current
      workspace.make_current

      # ===================================================================
      # SETUP: 2 categories, 3 service items, 1 shared field linked to all 3
      # ===================================================================

      # Step 1: Create 2 categories
      category_a = create_service_category(name: "Category A #{timestamp}", workspace_id: workspace_id)
      category_b = create_service_category(name: "Category B #{timestamp}", workspace_id: workspace_id)

      # Step 2: Create 3 service items (2 in category_a, 1 in category_b)
      si_1 = create_service_item(
        category_a.id,
        visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
        workspace_id: workspace_id,
        applicable_to_workspace_ids: [workspace_id],
        name: "SI 1 CatA #{timestamp}"
      )
      si_2 = create_service_item(
        category_a.id,
        visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
        workspace_id: workspace_id,
        applicable_to_workspace_ids: [workspace_id],
        name: "SI 2 CatA #{timestamp}"
      )
      si_3 = create_service_item(
        category_b.id,
        visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
        workspace_id: workspace_id,
        applicable_to_workspace_ids: [workspace_id],
        name: "SI 3 CatB #{timestamp}"
      )

      # Step 3: Create a shared text field
      shared_field = create_shared_field(
        field_type: 'custom_text',
        label: "Multi SI Shared Field #{timestamp}"
      )

      # Step 4: Link shared field to all 3 service items
      link_shared_fields_to_service_item(shared_field_ids: [shared_field[:id]], service_item: si_1)
      link_shared_fields_to_service_item(shared_field_ids: [shared_field[:id]], service_item: si_2)
      link_shared_fields_to_service_item(shared_field_ids: [shared_field[:id]], service_item: si_3)

      # Step 5: Find derived fields on each service item
      si_1.reload
      si_2.reload
      si_3.reload

      derived_si1 = si_1.fields.find { |f| f.reference&.dig('field_id')&.to_s == shared_field[:id].to_s }
      derived_si2 = si_2.fields.find { |f| f.reference&.dig('field_id')&.to_s == shared_field[:id].to_s }
      derived_si3 = si_3.fields.find { |f| f.reference&.dig('field_id')&.to_s == shared_field[:id].to_s }

      expect(derived_si1).to be_present, 'Derived field not found on SI 1 (Category A)'
      expect(derived_si2).to be_present, 'Derived field not found on SI 2 (Category A)'
      expect(derived_si3).to be_present, 'Derived field not found on SI 3 (Category B)'

      # Step 6: Build shared field placeholder and create workflow
      sf_placeholder = build_shared_field_placeholder(shared_field_name: derived_si1.name)
      note_prefix = 'Multi SI: '
      create_workflow_with_placeholders(placeholders: [sf_placeholder], note_prefix: note_prefix)

      # ===================================================================
      # PHASE 1: All items have values → last requested item's value wins
      #
      # Covers:
      # TC-61797920: Last item resolves when multiple requester items present
      # TC-61797921: Last item across same category resolves (SI 2 over SI 1, both in Category A)
      # TC-61797922: Last item across categories resolves (SI 3 in Cat B over SI 1/2 in Cat A)
      #
      # Resolution order: requested_catalog_items by creation order (id ASC).
      # resolve_shared_field iterates the mapping and returns the last present value.
      # ===================================================================

      value_si1 = "SI1_CatA_#{timestamp}"
      value_si2 = "SI2_CatA_#{timestamp}"
      value_si3 = "SI3_CatB_#{timestamp}"

      # Step 7: Place service request for SI 1 (creates ticket, triggers create event)
      service_request = place_service_request(
        service_item: si_1,
        custom_fields: { derived_si1.api_name.to_sym => value_si1 }
      )

      # Step 8: Add SI 2 (same category A) as an additional requested item with its own value
      add_requested_item_to_service_request(
        service_request: service_request,
        service_item: si_2,
        custom_fields: { derived_si2.name => value_si2 }
      )

      # Step 9: Add SI 3 (different category B) as an additional requested item with its own value
      add_requested_item_to_service_request(
        service_request: service_request,
        service_item: si_3,
        custom_fields: { derived_si3.name => value_si3 }
      )

      # Step 10: Trigger workflow update to re-evaluate placeholders with all 3 items attached
      make_account_current
      Sidekiq::Testing.inline! do
        service_request.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:high]
        service_request.save!
        trigger_workflow(service_request: service_request, event: { 'service_request' => 'update' })
      end

      # Step 11: Verify placeholder resolves to SI 3's value (last requested item by creation order)
      notes = service_request.notes.reload
      workflow_notes = notes.select { |n| n.body_html&.include?(note_prefix) }
      latest_note = workflow_notes.max_by(&:created_at)

      expect(latest_note).to be_present, 'Expected workflow note after update with all 3 items'
      expect(latest_note.body_html).to include(value_si3),
        "Placeholder should resolve to last item (SI 3, Category B) value '#{value_si3}', got: #{latest_note.body_html}"
      expect(latest_note.body_html).not_to include(value_si1),
        "Placeholder should NOT resolve to SI 1 (first item, Category A) value '#{value_si1}'"
      expect(latest_note.body_html).not_to include(value_si2),
        "Placeholder should NOT resolve to SI 2 (same category) value '#{value_si2}'"

      # ===================================================================
      # PHASE 2: Last item has the value — resolves to last item
      #
      # SI 1 (first, no value) + SI 2 (last, has value) → resolves to SI 2's value.
      # ===================================================================

      # Step 12: Place a new service request for SI 1 WITHOUT setting a value
      service_request_phase2 = place_service_request(
        service_item: si_1,
        custom_fields: {}
      )

      last_item_value = "LastItem_SI2_#{timestamp}"

      # Step 13: Add SI 2 with a value to the same ticket (SI 2 is now the last item)
      add_requested_item_to_service_request(
        service_request: service_request_phase2,
        service_item: si_2,
        custom_fields: { derived_si2.name => last_item_value }
      )

      # Step 14: Trigger workflow update so placeholders are re-evaluated with both items
      make_account_current
      Sidekiq::Testing.inline! do
        service_request_phase2.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]
        service_request_phase2.save!
        trigger_workflow(service_request: service_request_phase2, event: { 'service_request' => 'update' })
      end

      # Step 15: Verify placeholder resolves to SI 2's value (last item)
      notes_p2 = service_request_phase2.notes.reload
      workflow_notes_p2 = notes_p2.select { |n| n.body_html&.include?(note_prefix) }
      latest_note_p2 = workflow_notes_p2.max_by(&:created_at)

      expect(latest_note_p2).to be_present, 'Expected workflow note after Phase 2 update'
      expect(latest_note_p2.body_html).to include(last_item_value),
        "Placeholder should resolve to last item (SI 2) value '#{last_item_value}', got: #{latest_note_p2.body_html}"

      # ===================================================================
      # PHASE 3: Last item has the field but no value — resolves to nil
      #
      # SI 1 (first, has value) + SI 3 (last, no value) → placeholder does not resolve.
      # ===================================================================

      # Step 16: Place a new service request for SI 1 WITH a value
      first_item_value = "FirstItem_SI1_#{timestamp}"
      service_request_phase3 = place_service_request(
        service_item: si_1,
        custom_fields: { derived_si1.api_name.to_sym => first_item_value }
      )

      # Step 17: Add SI 3 WITHOUT a value (SI 3 is now the last item)
      add_requested_item_to_service_request(
        service_request: service_request_phase3,
        service_item: si_3,
        custom_fields: {}
      )

      # Step 18: Trigger workflow update
      make_account_current
      Sidekiq::Testing.inline! do
        service_request_phase3.priority = TicketConstants::PRIORITY_KEYS_BY_TOKEN[:medium]
        service_request_phase3.save!
        trigger_workflow(service_request: service_request_phase3, event: { 'service_request' => 'update' })
      end

      # Step 19: Verify placeholder does NOT resolve (last item has field but no value)
      notes_p3 = service_request_phase3.notes.reload
      workflow_notes_p3 = notes_p3.select { |n| n.body_html&.include?(note_prefix) }
      latest_note_p3 = workflow_notes_p3.max_by(&:created_at)

      expect(latest_note_p3).to be_present, 'Expected workflow note after Phase 3 update'
      expect(latest_note_p3.body_html).not_to include(first_item_value),
        "Placeholder should NOT resolve to SI 1's value when last item (SI 3) has no value, got: #{latest_note_p3.body_html}"
    end

    # ============================================================================
    # EDGE CASE: sf_ AND ri_ PLACEHOLDERS COEXIST IN SAME WORKFLOW
    # ============================================================================

    it 'resolves sf_ and ri_ placeholders in the same workflow note, including same field via both formats',
       testID: %w[TC-61797900 TC-61797901] do
      make_account_current
      workspace.make_current

      # Step 1: Create two shared fields (text and number)
      text_shared_field = create_shared_field(
        field_type: 'custom_text',
        label: "SF Edge Text #{timestamp}"
      )

      number_shared_field = create_shared_field(
        field_type: 'custom_big_number',
        label: "SF Edge Number #{timestamp}"
      )

      # Step 2: Create service item and link both shared fields
      service_item = create_test_service_item
      link_shared_fields_to_service_item(
        shared_field_ids: [text_shared_field[:id], number_shared_field[:id]],
        service_item: service_item
      )

      # Step 3: Find both derived fields
      service_item.reload

      text_derived = service_item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == text_shared_field[:id].to_s
      end
      expect(text_derived).to be_present, 'Derived text field not found'

      number_derived = service_item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == number_shared_field[:id].to_s
      end
      expect(number_derived).to be_present, 'Derived number field not found'

      # Step 4: Build placeholders
      # Text field: sf_ placeholder (shared field path)
      # Number field: ri_ placeholder (item-level path)
      # Text field again: ri_ placeholder (same field via item-level path — dual reference)
      sf_text_placeholder = build_shared_field_placeholder(shared_field_name: text_derived.name)
      ri_number_placeholder = build_item_field_placeholder(service_item: service_item, field_name: number_derived.name)
      ri_text_placeholder = build_item_field_placeholder(service_item: service_item, field_name: text_derived.name)

      # Step 5: Create workflow with all three placeholders
      note_prefix = 'Edge Case: '
      create_workflow_with_placeholders(
        placeholders: [sf_text_placeholder, ri_number_placeholder, ri_text_placeholder],
        note_prefix: note_prefix
      )

      # Step 6: Place service request with values for both fields
      text_value = "EdgeText_#{timestamp}"
      number_value = 98765
      custom_fields = {
        text_derived.api_name.to_sym => text_value,
        number_derived.api_name.to_sym => number_value
      }

      service_request = place_service_request(service_item: service_item, custom_fields: custom_fields)

      # Step 7: Verify all placeholders resolve correctly
      # sf_text and ri_text should both resolve to the same text_value (dual reference)
      # ri_number should resolve to the number value
      verify_workflow_note_contains_values(
        service_request: service_request,
        expected_values: [text_value, number_value.to_s, text_value],
        note_prefix: note_prefix
      )
    end
  end
end
