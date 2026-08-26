# frozen_string_literal: true

require_relative '../../../../integration_spec_helper'
require_relative '../placeholder_test_helper'

::RSpec.describe 'Workflow Service Item Field Placeholders', type: :request do
  include ::Catalog::ItemHelper
  include ::TicketHelper
  include ::WorkflowsHelper
  include ::PlaceholderTestHelper

  before_all do
    @account = make_account_current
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

  # Admin headers for service item creation/update (requires admin privileges)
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
  # FIELD CONFIGURATIONS - Service item field specific configs
  # ============================================================================

  def service_item_field_configs
    build_field_configs(timestamp: timestamp, prefix: 'SI')
  end

  # ============================================================================
  # TEST CASES
  # ============================================================================

  describe 'Service Item Field Placeholder Resolution in Workflow' do
    before do
      setup_placeholder_test_environment
    end

    after do
      teardown_placeholder_test_environment
    end

    it 'resolves all service item field types (text, url, number, decimal, checkbox, content, date-only, date-time, paragraph, dropdown, multi-select) with ISO date variants in workflow add_note action',
       testID: %w[TC-61797920 TC-61797921 TC-61797922 TC-61797924 TC-61797925 TC-61797926 TC-61797927 TC-61797960 TC-61797961] do
      make_account_current
      workspace.make_current

      # Step 1: Build custom field constructs for service item with unique labels
      field_configs = service_item_field_configs
      custom_field_constructs = []
      created_item_fields = [] # Track { label:, config: } for each field

      field_configs.each do |config|
        label = "#{config[:label_prefix]} #{timestamp}"
        construct = build_custom_field_construct(
          field_type: config[:field_type],
          label: label,
          field_options: config[:field_options] || {},
          choices: config[:choices]
        )
        custom_field_constructs << construct
        created_item_fields << { label: label, config: config }
      end

      # Step 2: Create a service item with all custom fields
      service_item = create_service_item_with_fields(custom_field_constructs: custom_field_constructs)

      # Step 3: Find the created fields in service item (returns id => field map)
      field_labels = created_item_fields.map { |f| f[:label] }
      item_fields = find_item_fields_by_label(service_item: service_item, field_labels: field_labels)

      # Step 4: Map each tracked field to its created field by label, store field id and capture content_name
      created_item_fields.each do |item|
        field = service_item.fields.find { |f| f.label == item[:label] }
        item[:id] = field.id
        item[:name] = field.name
        item[:field] = field
      end

      # Step 5: Build placeholder names (regular + ISO variants for date fields)
      placeholders = created_item_fields.map do |item|
        build_item_field_placeholder(service_item: service_item, field_name: item[:name])
      end

      # Also build _iso placeholders for date fields (date-only and date-time)
      created_item_fields.each do |item|
        next unless item[:config][:iso_variant]
        placeholders << build_item_field_placeholder(service_item: service_item, field_name: item[:name], suffix: '_iso')
      end

      # Step 6: Create workflow with all item-level placeholders
      note_prefix = 'RI Values: '
      create_workflow_with_placeholders(placeholders: placeholders, note_prefix: note_prefix)

      # Step 7: Build custom_fields for request using field IDs
      custom_fields, expected_values = build_request_data(field_configs: created_item_fields, fields: item_fields)

      # Add static ISO expected values (date-only ISO: deterministic YYYY-MM-DD)
      created_item_fields.each do |item|
        next unless item[:config][:iso_variant] && item[:config][:iso_expected_value]
        expected_values << item[:config][:iso_expected_value]
      end

      # Step 8: Place service request with all field values
      service_request = place_service_request(service_item: service_item, custom_fields: custom_fields)

      # Compute dynamic ISO expected values (date-time ISO: from stored Time → UTC ISO 8601)
      requested_item = service_request.requested_catalog_items.first
      created_item_fields.each do |item|
        next unless item[:config][:iso_variant] && item[:config][:iso_expected_value].nil?
        stored_time = requested_item.requested_item_value.read_attribute(item[:field].column_name)
        expect(stored_time).to be_a(Time), "Date-time field '#{item[:name]}' not stored as Time"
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
       testID: 'TC-61797930' do
      make_account_current
      workspace.make_current

      # Step 1: Create service item with nested/dependent field (3 levels)
      nested_field_construct = [{
        'field_type' => 'nested_field',
        'field_options' => { 'level0_field_name' => "SI Category #{timestamp}" }
      }]
      service_item = create_service_item_with_fields(custom_field_constructs: nested_field_construct)

      # Step 2: Find the nested field and its children
      service_item.reload
      dependent_field = service_item.fields.find { |f| f.label == "SI Category #{timestamp}" }
      expect(dependent_field).to be_present, 'Dependent field not found'

      level2_nested_field = dependent_field.fields.first
      expect(level2_nested_field).to be_present, 'Level 2 nested field not found'

      level3_nested_field = level2_nested_field.fields.first
      expect(level3_nested_field).to be_present, 'Level 3 nested field not found'

      # Step 3: Build placeholders for all levels (item-level placeholders)
      level1_placeholder = build_item_field_placeholder(service_item: service_item, field_name: dependent_field.name)
      level2_placeholder = build_item_field_placeholder(service_item: service_item, field_name: level2_nested_field.name)
      level3_placeholder = build_item_field_placeholder(service_item: service_item, field_name: level3_nested_field.name)

      # Test values for dependent fields (matching nested_field_three_level choices)
      test_values = {
        level1: 'category 1',
        level2: 'subcategory 1',
        level3: 'item 1'
      }

      # ============================================================================
      # TEST LEVEL 1: Category placeholder resolution
      # ============================================================================
      note_prefix_l1 = 'SI Dependent L1: '
      create_workflow_with_placeholders(placeholders: [level1_placeholder], note_prefix: note_prefix_l1)

      custom_fields_l1 = {
        dependent_field.api_name.to_sym => test_values[:level1]
      }

      service_request_l1 = place_service_request(service_item: service_item, custom_fields: custom_fields_l1)

      verify_workflow_note_contains_values(
        service_request: service_request_l1,
        expected_values: [test_values[:level1]],
        note_prefix: note_prefix_l1
      )

      # ============================================================================
      # TEST LEVEL 2: Subcategory placeholder resolution
      # ============================================================================
      note_prefix_l2 = 'SI Dependent L2: '
      create_workflow_with_placeholders(placeholders: [level1_placeholder, level2_placeholder], note_prefix: note_prefix_l2)

      custom_fields_l2 = {
        dependent_field.api_name.to_sym => test_values[:level1],
        nested_field_api_name(level2_nested_field.name).to_sym => test_values[:level2]
      }

      service_request_l2 = place_service_request(service_item: service_item, custom_fields: custom_fields_l2)

      verify_workflow_note_contains_values(
        service_request: service_request_l2,
        expected_values: [test_values[:level1], test_values[:level2]],
        note_prefix: note_prefix_l2
      )

      # ============================================================================
      # TEST LEVEL 3: Item placeholder resolution
      # ============================================================================
      note_prefix_l3 = 'SI Dependent L3: '
      create_workflow_with_placeholders(
        placeholders: [level1_placeholder, level2_placeholder, level3_placeholder],
        note_prefix: note_prefix_l3
      )

      custom_fields_l3 = {
        dependent_field.api_name.to_sym => test_values[:level1],
        nested_field_api_name(level2_nested_field.name).to_sym => test_values[:level2],
        nested_field_api_name(level3_nested_field.name).to_sym => test_values[:level3]
      }

      service_request_l3 = place_service_request(service_item: service_item, custom_fields: custom_fields_l3)

      verify_workflow_note_contains_values(
        service_request: service_request_l3,
        expected_values: [
          test_values[:level1],
          test_values[:level2],
          test_values[:level3]
        ],
        note_prefix: note_prefix_l3
      )
    end

    # ============================================================================
    # LOOKUP FIELD TESTS
    # ============================================================================

    it 'resolves single and multi-select agent lookup field placeholders in workflow add_note action',
       testID: %w[TC-61797940 TC-61797941] do
      make_account_current
      workspace.make_current

      # Step 1: Create service item with both lookup fields using helper
      lookup_constructs = [
        {
          'field_type' => 'custom_lookup_bigint',
          'label' => "SI Agent Lookup #{timestamp}",
          'field_options' => { 'data_source' => '3' } # Agent lookup
        },
        {
          'field_type' => 'custom_multi_lookup',
          'label' => "SI Multi Agent Lookup #{timestamp}",
          'field_options' => { 'data_source' => '3' } # Agent lookup
        }
      ]
      service_item = create_service_item_with_fields(custom_field_constructs: lookup_constructs)

      # Step 2: Find the lookup fields by label
      service_item.reload
      single_lookup_field = service_item.fields.find { |f| f.label == "SI Agent Lookup #{timestamp}" }
      expect(single_lookup_field).to be_present, 'Single lookup field not found'

      multi_lookup_field = service_item.fields.find { |f| f.label == "SI Multi Agent Lookup #{timestamp}" }
      expect(multi_lookup_field).to be_present, 'Multi lookup field not found'

      # Step 3: Build placeholders for both fields (name, id, email variants)
      # Single lookup placeholders
      single_name_placeholder = build_item_field_placeholder(service_item: service_item, field_name: single_lookup_field.name)
      single_id_placeholder = build_item_field_placeholder(service_item: service_item, field_name: single_lookup_field.name, suffix: '_id')
      single_email_placeholder = build_item_field_placeholder(service_item: service_item, field_name: single_lookup_field.name, suffix: '_email')

      # Multi lookup placeholders
      multi_name_placeholder = build_item_field_placeholder(service_item: service_item, field_name: multi_lookup_field.name)
      multi_id_placeholder = build_item_field_placeholder(service_item: service_item, field_name: multi_lookup_field.name, suffix: '_id')
      multi_email_placeholder = build_item_field_placeholder(service_item: service_item, field_name: multi_lookup_field.name, suffix: '_email')

      # Step 4: Create workflow with all placeholders
      note_prefix = 'SI Lookup Values: '
      create_workflow_with_placeholders(
        placeholders: [
          single_name_placeholder, single_id_placeholder, single_email_placeholder,
          multi_name_placeholder, multi_id_placeholder, multi_email_placeholder
        ],
        note_prefix: note_prefix
      )

      # Step 5: Place service request with both lookup field values
      # Single lookup: admin_user
      # Multi lookup: admin_user and agent_user
      custom_fields = {
        single_lookup_field.api_name.to_sym => admin_user.id,
        multi_lookup_field.api_name.to_sym => [admin_user.id, agent_user.id]
      }

      service_request = place_service_request(service_item: service_item, custom_fields: custom_fields)

      # Step 6: Verify all placeholder variants resolve correctly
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
       testID: %w[TC-61797950 TC-61797951] do
      make_account_current
      workspace.make_current

      # Step 1: Create Business Object with Lego entity and records
      co_data = create_co_test_data(identity_values: ['CO Record One', 'CO Record Two'])
      bo = co_data[:bo]

      # Step 2: Setup Lego mocks BEFORE creating the service item — needed for:
      # 1. Central publishing during item creation (get_bo_analytics_module_name REST call)
      # 2. Place-request validation (CO lookup value validation)
      # 3. Workflow execution (CO lookup placeholder resolution)
      setup_co_lego_mocks(co_data: co_data)

      # Step 3: Create service item with both CO lookup fields
      co_lookup_constructs = [
        {
          'field_type' => 'custom_lookup_bigint',
          'label' => "SI CO Lookup #{timestamp}",
          'field_options' => { 'data_source' => "bo_#{bo.id}" }
        },
        {
          'field_type' => 'custom_multi_lookup',
          'label' => "SI Multi CO Lookup #{timestamp}",
          'field_options' => { 'data_source' => "bo_#{bo.id}" }
        }
      ]
      service_item = create_service_item_with_fields(custom_field_constructs: co_lookup_constructs)

      # Step 4: Find the CO lookup fields by label
      service_item.reload
      single_co_field = service_item.fields.find { |f| f.label == "SI CO Lookup #{timestamp}" }
      expect(single_co_field).to be_present, 'Single CO lookup field not found'

      multi_co_field = service_item.fields.find { |f| f.label == "SI Multi CO Lookup #{timestamp}" }
      expect(multi_co_field).to be_present, 'Multi CO lookup field not found'

      # Step 5: Build placeholders for both fields (name and id variants only — no email for CO)
      single_name_placeholder = build_item_field_placeholder(service_item: service_item, field_name: single_co_field.name)
      single_id_placeholder = build_item_field_placeholder(service_item: service_item, field_name: single_co_field.name, suffix: '_id')

      multi_name_placeholder = build_item_field_placeholder(service_item: service_item, field_name: multi_co_field.name)
      multi_id_placeholder = build_item_field_placeholder(service_item: service_item, field_name: multi_co_field.name, suffix: '_id')

      # Step 6: Create workflow with all CO lookup placeholders
      note_prefix = 'SI CO Lookup Values: '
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
        single_co_field.api_name.to_sym => 1,
        multi_co_field.api_name.to_sym => [1, 2]
      }

      service_request = place_service_request(service_item: service_item, custom_fields: custom_fields)

      # Step 8: Verify CO lookup placeholder resolution
      # Name placeholders resolve to CO record identity values
      # ID placeholders resolve to bo_display_ids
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
  end
end
