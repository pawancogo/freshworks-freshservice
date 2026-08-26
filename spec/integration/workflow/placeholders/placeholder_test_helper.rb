# frozen_string_literal: true

# Helper module for workflow placeholder integration tests
# Provides common methods for shared field and service item field placeholder testing
module PlaceholderTestHelper
  # ============================================================================
  # FIELD CONFIGURATIONS
  # ============================================================================

  # Common field type configurations with test values
  # @param timestamp [Integer] Timestamp for unique values
  # @param prefix [String] Prefix for field labels (e.g., 'SF' or 'SI')
  # @return [Array<Hash>] Array of field configurations
  def build_field_configs(timestamp:, prefix: '')
    label_prefix = prefix.present? ? "#{prefix} " : ''
    [
      {
        field_type: 'custom_text',
        label_prefix: "#{label_prefix}Text Field",
        test_value: "#{prefix} Text Value #{timestamp}"
      },
      {
        field_type: 'custom_url',
        label_prefix: "#{label_prefix}URL Field",
        test_value: "https://example.com/#{prefix.downcase}/#{timestamp}"
      },
      {
        field_type: 'custom_big_number',
        label_prefix: "#{label_prefix}Number Field",
        test_value: 12345
      },
      {
        field_type: 'custom_decimal',
        label_prefix: "#{label_prefix}Decimal Field",
        test_value: 123.45
      },
      {
        field_type: 'custom_checkbox',
        label_prefix: "#{label_prefix}Checkbox Field",
        test_value: true
      },
      {
        field_type: 'custom_paragraph',
        label_prefix: "#{label_prefix}Paragraph Field",
        # Max length is 65535 chars - testing with max length content
        test_value: "#{prefix}_Paragraph_#{timestamp}_" + ('X' * 65500),
        # Use partial match for verification since value is large
        expected_resolved_value: "#{prefix}_Paragraph_#{timestamp}_"
      },
      {
        field_type: 'custom_static_rich_text',
        label_prefix: "#{label_prefix}Content Field",
        expected_resolved_value: "#{label_prefix}Content Field #{timestamp}",
        field_options: { content_name: "#{label_prefix}Content Field #{timestamp}" }
      },
      {
        field_type: 'custom_date_time',
        label_prefix: "#{label_prefix}Date Only Field",
        field_options: { 'date_only' => true },
        test_value: '2026-06-15',
        expected_resolved_value: '15 Jun, 2026',
        # ISO variant: date-only ISO resolves to deterministic YYYY-MM-DD
        iso_variant: true,
        iso_expected_value: '2026-06-15'
      },
      {
        field_type: 'custom_date_time',
        label_prefix: "#{label_prefix}DateTime Field",
        test_value: '2026-06-15T14:30:00',
        # Date-time regular is formatted as "Mon, 15 Jun, 2026 02:30 PM GMT +0530"
        # Exact time rendering depends on account timezone; date portion is stable.
        # Full time precision is verified via the ISO variant.
        expected_resolved_value: '15 Jun, 2026',
        # ISO variant: date-time ISO is computed dynamically from stored Time (timezone-dependent)
        iso_variant: true
      },
      {
        field_type: 'custom_dropdown',
        label_prefix: "#{label_prefix}Dropdown Field",
        choices: [
          { value: "#{prefix}_Choice_One_#{timestamp}", position: 1 },
          { value: "#{prefix}_Choice_Two_#{timestamp}", position: 2 },
          { value: "#{prefix}_Choice_Three_#{timestamp}", position: 3 }
        ],
        # Test with first choice value
        test_value: "#{prefix}_Choice_One_#{timestamp}"
      },
      {
        field_type: 'custom_multi_select_dropdown',
        label_prefix: "#{label_prefix}MultiSelect Field",
        choices: [
          { value: "#{prefix}_Multi_One_#{timestamp}", position: 1 },
          { value: "#{prefix}_Multi_Two_#{timestamp}", position: 2 },
          { value: "#{prefix}_Multi_Three_#{timestamp}", position: 3 }
        ],
        # Test with multiple choices - pass as array
        test_value: ["#{prefix}_Multi_One_#{timestamp}", "#{prefix}_Multi_Two_#{timestamp}"],
        # Multi-select resolves as comma-separated string
        expected_resolved_value: "#{prefix}_Multi_One_#{timestamp}, #{prefix}_Multi_Two_#{timestamp}"
      }
    ]
  end

  # Build lookup field configurations for testing
  # These are separate from regular field configs because they need special handling
  # @param timestamp [Integer] Unique timestamp for field labels
  # @param prefix [String] Prefix for labels (e.g., 'SF' for shared fields, 'SI' for service items)
  # @return [Array<Hash>] Array of lookup field configurations
  def build_lookup_field_configs(timestamp:, prefix: 'SF')
    label_prefix = prefix == 'SF' ? 'SF ' : 'SI '

    [
      {
        field_type: 'custom_lookup_bigint',
        label_prefix: "#{label_prefix}Agent Lookup",
        data_source: '3', # Agent lookup
        # test_value and expected_resolved_value are set dynamically based on agent user
        is_lookup: true,
        is_multi: false
      },
      {
        field_type: 'custom_multi_lookup',
        label_prefix: "#{label_prefix}Multi Agent Lookup",
        data_source: '3', # Agent lookup
        # test_value and expected_resolved_value are set dynamically based on agent users
        is_lookup: true,
        is_multi: true
      }
    ]
  end

  # ============================================================================
  # SERVICE ITEM HELPERS
  # ============================================================================

  # Create a service item using the helper
  # @return [Catalog::Item] The created service item
  def create_test_service_item
    make_account_current
    service_item = create_service_item(
      category.id,
      visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published],
      workspace_id: workspace_id,
      applicable_to_workspace_ids: [workspace_id],
      # name: "Test Service Item #{timestamp}",
      # description: 'Service item for testing field placeholders',
      # short_description: 'Test SI'
    )
    expect(service_item).to be_present
    service_item
  end

  # Build custom field construct for service item creation
  # @param field_type [String] The type of field
  # @param label [String] The label for the field
  # @param field_options [Hash] Additional field options
  # @return [Hash] Custom field construct for API
  def build_custom_field_construct(field_type:, label:, field_options: {}, choices: nil)
    base_options = {
      'visible_in_portal' => true,
      'visible_in_agent_portal' => true,
      'required_for_closure' => false,
      'required_for_create' => false
    }.merge(field_options)

    construct = {
      'field_type' => field_type,
      'label' => label,
      'field_options' => base_options
    }

    # Add choices for dropdown and multi-select dropdown fields
    construct['choices'] = choices if choices.present?

    construct
  end

  # Create a service item with custom fields via internal API
  # Uses /catalog/items endpoint with jsonData for fields (same pattern as catalog_item_spec.rb)
  # @param custom_field_constructs [Array<Hash>] Array of custom field constructs
  # @return [Catalog::Item] The created service item
  def create_service_item_with_fields(custom_field_constructs:)
    make_account_current

    # Build field templates using get_field helper pattern
    json_fields = custom_field_constructs.map do |construct|
      field_type = construct['field_type'].to_sym
      field_opts = {
        type: field_type,
        label: construct['label'],
        required: false,
        visible_in_portal: true,
        displayed_to_approver: true
      }

      # Merge any additional field_options (like content_name for static rich text)
      if construct['field_options'].present?
        construct['field_options'].each do |key, value|
          field_opts[key.to_sym] = value
        end
      end

      # Add choices for dropdown and multi-select dropdown fields
      if construct['choices'].present?
        field_opts[:choices] = construct['choices']
      end

      field = get_field(field_opts)

      # Handle lookup fields - set data_source, link, conditions
      if %w[custom_lookup_bigint custom_multi_lookup].include?(construct['field_type'])
        field[:field_options]['data_source'] = construct.dig('field_options', 'data_source') || '3' # Default to agents
        field[:field_options]['link'] = '/lookup'
        field[:field_options]['conditions'] = construct.dig('field_options', 'conditions') || '[]'
      end

      field
    end

    headers = {}
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers['Content-Type'] = 'application/x-www-form-urlencoded'

    post '/catalog/items', params: {
      catalog_item: {
        name: "Test Service Item #{timestamp}",
        description: 'Service item for testing field placeholders',
        short_description: 'Test SI',
        category_id: category.id,
        visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published]
      },
      jsonData: json_fields.to_json
    }, headers: headers

    created_item = assigns[:item]
    expect(created_item).to be_present, "Failed to create service item"
    expect(created_item.new_record?).to be_falsey, "Service item was not saved"

    make_account_current
    created_item.reload
    created_item
  end

  # Find fields in service item by labels and return map of id => field
  # @param service_item [Catalog::Item] The service item
  # @param field_labels [Array<String>] Array of field labels to find
  # @return [Hash] Map of field_id => field
  def find_item_fields_by_label(service_item:, field_labels:)
    service_item.reload
    item_fields = {}

    field_labels.each do |label|
      field = service_item.fields.find { |f| f.label == label }

      expect(field).to be_present,
        "Field with label '#{label}' not found in service item"

      item_fields[field.id] = field
    end

    item_fields
  end

  # ============================================================================
  # SHARED FIELD HELPERS
  # ============================================================================

  # Create a shared field via API
  # @param field_type [String] The type of field (e.g., 'custom_text', 'custom_number')
  # @param label [String] The label for the field
  # @param field_options [Hash] Additional field options
  # @param choices [Array<Hash>] Choices for dropdown/multi-select fields (e.g., [{ value: 'Choice1', position: 1 }])
  # @param position [Integer] Field position
  # @return [Hash] { id: String, name: String, field_type: String, choices: Array }
  def create_shared_field(field_type:, label:, field_options: {}, choices: nil, position: 1)
    make_account_current
    payload = {
      'shared_field' => {
        'field_type' => field_type,
        'label' => label,
        'field_options' => {
          'visible_in_portal' => true,
          'visible_in_agent_portal' => true,
          'required_for_closure' => false,
          'required_for_create' => false
        }.merge(field_options),
        'position' => position
      }
    }

    # Add choices for dropdown and multi-select dropdown fields
    if choices.present?
      payload['shared_field']['choices'] = choices
    end

    post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields",
         params: payload.to_json,
         headers: admin_headers

    expect(response).to have_http_status(:created), "Failed to create shared field '#{label}': #{response.body}"

    shared_field_response = JSON.parse(response.body)
    {
      id: shared_field_response.dig('shared_field', 'id'),
      name: shared_field_response.dig('shared_field', 'name'),
      field_type: shared_field_response.dig('shared_field', 'field_type'),
      choices: shared_field_response.dig('shared_field', 'choices')
    }
  end

  # Create a lookup shared field via API
  # @param field_type [String] The type of lookup field ('custom_lookup_bigint' or 'custom_multi_lookup')
  # @param label [String] The label for the field
  # @param data_source [String] The data source ID (e.g., '3' for agents, 'bo_123' for custom objects)
  # @param bo_id [Integer, nil] Business object ID for CO lookup fields
  # @return [Hash] { id:, name:, field_type: }
  def create_lookup_shared_field(field_type:, label:, data_source: '3', bo_id: nil)
    make_account_current

    field_options = {
      'displayed_to_requester' => true,
      'requester_can_edit' => true,
      'displayed_to_approver' => false,
      'visible_in_agent_portal' => true,
      'visible_in_portal' => true,
      'conditions' => {
        'agent' => [],
        'requester' => []
      },
      'data_source' => data_source,
      'same_as_agent' => true
    }
    payload = {
      'label' => label,
      'required' => false,
      'field_options' => field_options,
      'field_type' => field_type
    }

    post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields",
         params: payload.to_json,
         headers: admin_headers

    expect(response).to have_http_status(:created), "Failed to create lookup shared field '#{label}': #{response.body}"

    shared_field_response = JSON.parse(response.body)
    {
      id: shared_field_response.dig('shared_field', 'id'),
      name: shared_field_response.dig('shared_field', 'name'),
      field_type: shared_field_response.dig('shared_field', 'field_type')
    }
  end

  # ============================================================================
  # CUSTOM OBJECT (CO) LOOKUP HELPERS
  # ============================================================================

  # Create a Business Object with Lego entity and records for CO lookup testing
  # @param identity_values [Array<String>] Identity values for records (default: 2 records)
  # @return [Hash] { bo:, local_entity:, lego_records:, identity_values: }
  def create_co_test_data(identity_values: ['CO Record One', 'CO Record Two'])
    make_account_current

    # Create Lego entity data with identity field configuration
    entity_id = Faker::Number.number(digits: 6)
    prefix = Faker::Number.number(digits: 5)
    identity_field = {
      'id' => SecureRandom.uuid, 'name' => 'identity', 'label' => 'Identity',
      'type' => 'TEXT', 'position' => 2, 'required' => false, 'editable' => true,
      'visible' => true, 'deleted' => false, 'field_options' => {},
      'filterable' => true, 'searchable' => false, 'choices' => [],
      'parent_id' => nil, 'link' => nil, 'placeholder' => nil, 'hint' => nil, 'fields' => []
    }
    number_field = {
      'id' => SecureRandom.uuid, 'name' => 'bo_display_id', 'label' => 'Record ID',
      'type' => 'NUMBER', 'position' => 1, 'required' => false, 'editable' => true,
      'visible' => true, 'deleted' => false, 'field_options' => {},
      'filterable' => true, 'searchable' => false, 'choices' => [],
      'parent_id' => nil, 'link' => nil, 'placeholder' => nil, 'hint' => nil, 'fields' => []
    }
    local_ent_data = {
      'name' => "co_test_#{prefix}",
      'prefix' => prefix.to_s,
      'title' => "Test Custom Object #{prefix}",
      'description' => nil,
      'deleted' => false,
      'id' => entity_id,
      'form_options' => {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      },
      'fields' => [identity_field, number_field]
    }
    local_entity = Lego::LegoEntity.new(local_ent_data)

    # Stub before save! so the after_commit callback (populate_lego_field_api_names)
    # resolves via the stub instead of hitting FakeLegoServ for a missing fixture file.
    allow(Lego::LegoEntity).to receive(:find).with(entity_id).and_return(local_entity)

    # Create Business Object in DB
    bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = entity_id
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save!
    end

    # Create Lego records with identity values
    records_data = identity_values.each_with_index.map do |identity_val, index|
      {
        'id' => "#{entity_id}_#{index + 1}",
        'entity_id' => entity_id,
        'data' => {
          bo_display_id: index + 1,
          identity: identity_val,
          bo_created_by: '20',
          bo_updated_by: '20',
          bo_created_at: '2023-01-31T11:20:13.962Z',
          bo_updated_at: '2023-01-31T11:20:13.962Z'
        }
      }
    end

    lego_records = LegoRecords.new(
      { records: records_data },
      Lego::LegoRecord,
      entity_id
    )

    {
      bo: bo,
      local_entity: local_entity,
      lego_records: lego_records,
      records_data: records_data,
      entity_id: entity_id,
      identity_values: identity_values
    }
  end

  # Setup Lego mocks for CO lookup resolution
  # Stubs Lego entity/record lookups AND the Lego REST API call
  # that happens during central publishing (push_to_central_v2 → blueprint → get_bo_analytics_module_name)
  # @param co_data [Hash] The CO test data returned by create_co_test_data
  def setup_co_lego_mocks(co_data:)
    entity_id = co_data[:entity_id]
    records_data = co_data[:records_data]

    allow(Lego::LegoEntity).to receive(:find).and_return(co_data[:local_entity])

    # Filter-aware mock: filter_query builds keys as strings ('bo_display_id'),
    # with_indifferent_access lets us read with either string or symbol key.
    allow(Lego::LegoRecord).to receive(:where) do |_ent_id, filter, *_rest|
      filter = filter.with_indifferent_access
      matching = if filter[:bo_display_id].present?
                   requested_ids = Array(filter[:bo_display_id]).map(&:to_i)
                   records_data.select { |r| requested_ids.include?(r['data'][:bo_display_id]) }
                 else
                   records_data
                 end
      LegoRecords.new({ records: matching }, Lego::LegoRecord, entity_id)
    end

    # Stub Lego REST API call during central publishing (get_bo_analytics_module_name)
    stub_request(:get, /lego.*freshworksapi\.com.*integrations/)
      .to_return(status: 200, body: { analytics_module_name: 'test_co_module' }.to_json, headers: { 'Content-Type' => 'application/json' })
  end

  # Link shared fields to a service item
  # @param shared_field_ids [Array<String>] Array of shared field IDs to link
  # @param service_item [Catalog::Item] The service item to link to
  def link_shared_fields_to_service_item(shared_field_ids:, service_item:)
    make_account_current
    shared_field_ids.each do |field_id|
      Sidekiq::Testing.inline! do
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{field_id}/link",
          params: { shared_field: { form_ids: [service_item.id] } }.to_json,
          headers: admin_headers
        expect(response).to have_http_status(:accepted), "Failed to link shared field #{field_id}: #{response.body}"
      end
    end
    service_item.reload
  end

  # Find derived fields for shared fields in service item
  # @param service_item [Catalog::Item] The service item
  # @param shared_fields [Array<Hash>] Array of shared field info { id:, name:, field_type: }
  # @return [Hash] Map of shared_field_id => derived_field
  def find_derived_fields(service_item:, shared_fields:)
    service_item.reload
    derived_fields = {}

    shared_fields.each do |sf|
      derived_field = service_item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == sf[:id].to_s
      end

      expect(derived_field).to be_present,
        "Shared field '#{sf[:name]}' (#{sf[:id]}) was not linked to service item"

      derived_fields[sf[:id]] = derived_field
    end

    derived_fields
  end

  # ============================================================================
  # DEPENDENT/NESTED FIELD HELPERS
  # ============================================================================

  # Create a dependent/nested shared field via API
  # Uses the exact payload structure from the production UI API
  # ALWAYS creates full 3-level structure with fixed labels and choice values
  # @return [Hash] { id:, name:, field_type:, nested_fields:, test_values: }
  def create_nested_shared_field
    make_account_current

    # Build the nested field payload following the exact production UI structure
    payload = build_nested_field_payload

    post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields",
         params: payload.to_json,
         headers: admin_headers

    expect(response).to have_http_status(:created), "Failed to create nested shared field: #{response.body}"

    shared_field_response = JSON.parse(response.body)
    sf_data = shared_field_response['shared_field']

    # Extract nested field names from response
    nested_fields = []
    if sf_data['fields'].present?
      sf_data['fields'].each do |level2|
        nested_fields << { name: level2['name'], label: level2['label'], level: 2 }
        if level2['fields'].present?
          level2['fields'].each do |level3|
            nested_fields << { name: level3['name'], label: level3['label'], level: 3 }
          end
        end
      end
    end

    {
      id: sf_data['id'],
      name: sf_data['name'],
      field_type: sf_data['field_type'],
      nested_fields: nested_fields,
      # Test values match the exact choice values from the production payload
      test_values: {
        level1: 'category 1',
        level2: 'subcategory 1',
        level3: 'item 1'
      }
    }
  end

  # Build nested field payload following exact UI structure from production
  # ALWAYS creates the full 3-level structure with fixed labels and choice values
  # @return [Hash] API payload
  def build_nested_field_payload
    field_options = {
      'visible_in_portal' => true,
      'visible_in_agent_portal' => true,
      'displayed_to_requester' => true,
      'requester_can_edit' => true,
      'displayed_to_approver' => false,
      'dependent' => true
    }

    # Level 0 choices (Category) - positions 1, 9
    level1_choices = [
      {
        'value' => "category 1",
        'position' => 1,
        'level' => 0,
        'dependent_ids' => { 'choice' => %w[subcategory_1_1 subcategory_2_4 subcategory_3_7] },
        'data_temp_id' => 'category_1_0'
      },
      {
        'value' => "category 2",
        'position' => 9,
        'level' => 0,
        'dependent_ids' => { 'choice' => ['subcategory_1_9'] },
        'data_temp_id' => 'category_2_8'
      }
    ]

    # Level 1 choices (Subcategory) - positions 2, 5, 8, 10
    level2_choices = [
      {
        'value' => "subcategory 1",
        'position' => 2,
        'level' => 1,
        'dependent_ids' => { 'choice' => %w[item_1_2 item_2_3] },
        'data_temp_id' => 'subcategory_1_1'
      },
      {
        'value' => "subcategory 2",
        'position' => 5,
        'level' => 1,
        'dependent_ids' => { 'choice' => %w[item_1_5 item_2_6] },
        'data_temp_id' => 'subcategory_2_4'
      },
      {
        'value' => "subcategory 3",
        'position' => 8,
        'level' => 1,
        'dependent_ids' => { 'choice' => [] },
        'data_temp_id' => 'subcategory_3_7'
      },
      {
        'value' => "subcategory 1",
        'position' => 10,
        'level' => 1,
        'dependent_ids' => { 'choice' => %w[item_1_10 item_2_11] },
        'data_temp_id' => 'subcategory_1_9'
      }
    ]

    # Level 2 choices (Item) - positions 3, 4, 6, 7, 11, 12
    level3_choices = [
      { 'value' => "item 1", 'position' => 3, 'level' => 2, 'dependent_ids' => { 'choice' => [] }, 'data_temp_id' => 'item_1_2' },
      { 'value' => "item 2", 'position' => 4, 'level' => 2, 'dependent_ids' => { 'choice' => [] }, 'data_temp_id' => 'item_2_3' },
      { 'value' => "item 1", 'position' => 6, 'level' => 2, 'dependent_ids' => { 'choice' => [] }, 'data_temp_id' => 'item_1_5' },
      { 'value' => "item 2", 'position' => 7, 'level' => 2, 'dependent_ids' => { 'choice' => [] }, 'data_temp_id' => 'item_2_6' },
      { 'value' => "item 1", 'position' => 11, 'level' => 2, 'dependent_ids' => { 'choice' => [] }, 'data_temp_id' => 'item_1_10' },
      { 'value' => "item 2", 'position' => 12, 'level' => 2, 'dependent_ids' => { 'choice' => [] }, 'data_temp_id' => 'item_2_11' }
    ]

    # Level 3 field (Item)
    level3_field = {
      'field_type' => 'nested_field',
      'label' => "dependent_3",
      'field_options' => field_options,
      'choices' => level3_choices
    }

    # Level 2 field (Subcategory)
    level2_field = {
      'field_type' => 'nested_field',
      'label' => "dependent_2",
      'field_options' => field_options,
      'choices' => level2_choices,
      'fields' => [level3_field]
    }

    # Level 1 field (Category) - top level payload
    # ALWAYS include all 3 levels in the payload structure
    {
      'field_type' => 'nested_field',
      'label' => "dependent_1",
      'field_options' => field_options,
      'choices' => level1_choices,
      'required' => false,
      'fields' => [level2_field]
    }
  end

  # Transform nested child field name for place-request API
  # Converts: cf_02_dependent_2_767182 → cd_02_dependent_2
  # @param name [String] The field name from shared field API response (e.g., cf_02_dependent_2_767182)
  # @return [String] The transformed name for place-request (e.g., cd_02_dependent_2)
  def nested_field_api_name(name)
    # Replace cf_ with cd_ and remove account_id suffix
    # cf_02_dependent_2_767182 → cd_02_dependent_2
    transformed = name.sub(/^cf_/, 'cd_')
    # Remove account_id suffix (last underscore and digits)
    transformed[0..transformed.rindex('_') - 1]
  end

  # ============================================================================
  # SHARED FIELD LIFECYCLE HELPERS (Delete / Archive / Update)
  # ============================================================================

  # Delete a shared field via API and hard-delete derived fields on linked service items.
  #
  # The DELETE API soft-deletes the shared field on the reference form (returns 204).
  # It also enqueues ReferenceFormFieldsWorker → DestroyMultipleSharedFieldsService,
  # which calls SharedFieldAssociationsService#modify_field_associations to find linked
  # items and delete their derived fields. However, that service calls formserv's
  # field_associations_count_get HTTP endpoint which is not available in the test
  # environment — the worker catches the error silently, leaving derived fields intact.
  #
  # We explicitly hard-delete (delete_field) the derived field on each linked service
  # item to match production behavior.
  #
  # @param shared_field_id [String] The shared field ID
  # @param linked_service_items [Array<Catalog::Item>] Service items that have the field linked
  def delete_shared_field(shared_field_id:, linked_service_items: [])
    make_account_current
    workspace.make_current
    Sidekiq::Testing.inline! do
      delete "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{shared_field_id}",
             headers: admin_headers
      expect(response).to have_http_status(:no_content),
        "Failed to delete shared field #{shared_field_id}: #{response.body}"
    end

    # Hard-delete derived fields on linked service items
    # (mirrors production: DestroyMultipleSharedFieldsService → destroy_derived_fields_and_data)
    linked_service_items.each do |item|
      item.reload
      derived_field = item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == shared_field_id.to_s
      end
      next unless derived_field

      item.delete_field(derived_field.id)
    end
  end

  # Archive a shared field via API (reference form level)
  # Sets field_options.archived = true on the shared field and propagates to derived fields.
  # @param shared_field_id [String] The shared field ID
  def archive_shared_field(shared_field_id:)
    make_account_current
    Sidekiq::Testing.inline! do
      post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields/#{shared_field_id}/archive",
           headers: admin_headers
      expect(response).to have_http_status(:ok),
        "Failed to archive shared field #{shared_field_id}: #{response.body}"
    end
  end

  # Archive a field at the service item level (sets field_options.archived = 'true')
  # This is separate from archiving the shared field on the reference form.
  # @param service_item [Catalog::Item] The service item
  # @param field [Catalog::ItemFormField] The field to archive on the service item
  def archive_service_item_field(service_item:, field:)
    make_account_current
    workspace.make_current
    archived_options = field.field_options.merge('archived' => 'true')
    service_item.update_field(field.id, { field_options: archived_options })
  end

  # Update a shared field label and propagate to linked service items.
  #
  # In production, the PUT API updates the label via formserv and
  # BackgroundUpdateField + DerivedFieldSyncWorker propagate the change.
  # Since formserv isn't fully available in tests, we update the label
  # directly on the reference form and on each linked service item's
  # derived field.
  #
  # @param shared_field_id [String] The shared field ID
  # @param new_label [String] The new label for the field
  # @param linked_service_items [Array<Catalog::Item>] Service items with the linked field
  def update_shared_field_label(shared_field_id:, new_label:, linked_service_items: [])
    make_account_current
    workspace.make_current

    # Update label on the shared field (reference form)
    reference_form = workspace.service_catalog_reference_form
    reference_form.update_field(shared_field_id, { label: new_label })

    # Propagate label change to derived fields on linked service items
    # (mirrors BackgroundUpdateField + DerivedFieldSyncWorker in production)
    linked_service_items.each do |item|
      item.reload
      derived_field = item.fields.find do |f|
        f.reference&.dig('field_id')&.to_s == shared_field_id.to_s
      end
      next unless derived_field

      item.update_field(derived_field.id, { label: new_label })
    end
  end

  # ============================================================================
  # PLACEHOLDER HELPERS
  # ============================================================================

  # Build placeholder name for shared field
  # @param shared_field_name [String] The full field name (e.g., 'cf_text_field_123456')
  # @return [String] The placeholder name (e.g., 'sf_cf_text_field')
  def build_shared_field_placeholder(shared_field_name:, suffix: '')
    field_name_without_suffix = shared_field_name[0..shared_field_name.rindex('_') - 1]
    "sf_#{field_name_without_suffix}#{suffix}"
  end

  # Build placeholder name for service item field
  # @param service_item [Catalog::Item] The service item
  # @param field_name [String] The field name (e.g., 'cf_text_field_123456')
  # @return [String] The placeholder name (e.g., 'ri_10_cf_text_field')
  def build_item_field_placeholder(service_item:, field_name:, suffix: '')
    field_name_without_suffix = field_name[0..field_name.rindex('_') - 1]
    "ri_#{service_item.display_id}_#{field_name_without_suffix}#{suffix}"
  end

  # ============================================================================
  # WORKFLOW HELPERS
  # ============================================================================

  # Create a workflow with add_note action containing placeholders
  # Triggers on both service_request create AND update events by default.
  # @param placeholders [Array<String>] Array of placeholder names to include in note
  # @param note_prefix [String] Prefix for the note content
  # @return [Workflow] The created workflow
  def create_workflow_with_placeholders(placeholders:, note_prefix: 'Values: ')
    make_account_current
    workspace.make_current
    placeholder_html = placeholders.map { |ph| "{{ticket.#{ph}}}" }.join(' | ')

    workflow_hash = {
      name: "Test #{note_prefix.downcase} Placeholder Workflow #{timestamp}",
      description: 'Workflow to test field placeholder resolution',
      status: Workflow::STATES[:active],
      position: 1,
      module_id: Workflow::WF_MODULES_LIST['ticket'],
      workspace_id: workspace_id,
      additional_config: { 1 => { c: '1', r: '1' }, 40001 => { c: '2', r: '1' } },
      events: [{
        wf_node: 1,
        data: {
          performer: { type: RuleEngine::Performer::PERFORMER_LIST_BY_KEY[:anyone].to_s },
          events: [
            { name: 'service_request', value: 'create' },
            { name: 'service_request', value: 'update' }
          ]
        },
        flow: { 1 => 40001 },
        label: 'Service request is raised or updated',
        nodes: [{
          wf_node: 40001,
          label: 'Add note with field placeholders',
          data: {
            target: 'ticket',
            actions: [{
              name: 'add_note',
              body_html_add_note0: "<p>#{note_prefix}#{placeholder_html}</p>",
              identity: 'add_note0',
              private: 'true'
            }]
          }
        }]
      }]
    }

    workflow = create_consolidated_workflow(workflow_hash)
    expect(workflow).to be_present
    expect(workflow.status).to eq(Workflow::STATES[:active])
    workflow
  end

  # ============================================================================
  # SERVICE REQUEST HELPERS
  # ============================================================================

  # Add an additional requested item (service item) to an existing service request ticket.
  # Creates a Catalog::RequestedItem and sets its custom field values.
  # @param service_request [Helpdesk::Ticket] The existing service request ticket
  # @param service_item [Catalog::Item] The service item to add
  # @param custom_fields [Hash] Custom field values { field_name => value } (uses field.name keys)
  # @return [Catalog::RequestedItem] The created requested item
  def add_requested_item_to_service_request(service_request:, service_item:, custom_fields: {})
    make_account_current
    req_item = Account.current.catalog_items.find(service_item.id).requested_items.new(
      account_id: Account.current.id,
      is_parent: 1,
      stage: 1,
      quantity: 1
    )
    req_item.service_request_id = service_request.id
    req_item.item_id = service_item.id
    req_item.save!

    # Set custom field values if provided
    if custom_fields.present?
      req_item.requested_item_value_attributes = custom_fields
      req_item.save!
    end

    req_item
  end

  # Place a service request with custom field values
  # @param service_item [Catalog::Item] The service item
  # @param custom_fields [Hash] Custom field values { api_name: value }
  # @return [Helpdesk::Ticket] The created service request
  def place_service_request(service_item:, custom_fields:)
    make_account_current

    request_body = { email: agent_user.email, custom_fields: custom_fields }

    post "/api/_/catalog/service-items/#{service_item.display_id}/place-request",
         params: request_body.to_json,
         headers: agent_headers

    expect(response).to have_http_status(:ok), "Failed to place service request: #{response.body}"

    json = JSON.parse(response.body)
    service_request_id = json.dig('service_request', 'id')
    expect(service_request_id).to be_present

    make_account_current
    service_request = Account.current.tickets.find_by(display_id: service_request_id)
    expect(service_request).to be_present
    expect(service_request.service_request?).to be true
    trigger_workflow(service_request: service_request)
    service_request
  end

  # Trigger workflow for a service request
  # @param service_request [Helpdesk::Ticket] The service request
  # @param event [Hash] The event to trigger (default: service_request create)
  # @param user [User] The user triggering the workflow (default: agent_user)
  def trigger_workflow(service_request:, event: { 'service_request' => 'create' }, user: nil)
    make_account_current
    ActsAsTenant.current_tenant = Account.current
    trigger_user = user || agent_user

    Sidekiq::Testing.inline! do
      enqueue_workflow(event, service_request.id, trigger_user.id, 'Helpdesk::Ticket'.freeze)
    end
  end

  # ============================================================================
  # VERIFICATION HELPERS
  # ============================================================================

  # Verify workflow note contains resolved placeholder values
  # @param service_request [Helpdesk::Ticket] The service request
  # @param expected_values [Array<String>] Expected resolved values
  # @param note_prefix [String] The prefix to identify the workflow note
  def verify_workflow_note_contains_values(service_request:, expected_values:, note_prefix: 'Values: ')
    notes = service_request.notes.reload
    workflow_note = notes.find { |note| note.body_html&.include?(note_prefix) }

    expect(workflow_note).to be_present,
      "Expected workflow to create a note containing '#{note_prefix}'"

    expected_values.each do |expected_value|
      expect(workflow_note.body_html).to include(expected_value.to_s),
        "Placeholder not resolved. Expected '#{expected_value}' in note body: #{workflow_note.body_html}"
    end
  end

  # Build custom_fields hash and expected_values from field configs
  # @param field_configs [Array<Hash>] Field configurations
  # @param fields [Hash] Map of identifier => field object
  # @param identifier_key [Symbol] Key to use for field lookup (:id for shared fields, :field_type for item fields)
  # @return [Array] [custom_fields_hash, expected_values_array]
  def build_request_data(field_configs:, fields:)
    custom_fields = {}
    expected_values = []

    field_configs.each do |field_config|
      field = fields[field_config[:id]]
      test_value = field_config[:config][:test_value]
      expected_value = field_config[:config][:expected_resolved_value] || test_value.to_s

      # Skip custom_static_rich_text as it doesn't take input value
      custom_fields[field.api_name.to_sym] = test_value if field_config[:config][:field_type] != 'custom_static_rich_text'
      expected_values << expected_value
    end

    [custom_fields, expected_values]
  end

  # ============================================================================
  # SETUP HELPERS
  # ============================================================================

  # Common setup for placeholder tests
  def setup_placeholder_test_environment
    make_account_current
    enable_feature(:service_catalog)
    enable_feature(:workflow)
    enable_feature(:rte_fields)
    enable_feature(:formula_attachment_fields)
    enable_flag(:itsm_sr_new_fields)
    Account.current.enable_support_v2

    # CRITICAL: Enable workflow feature for workflows to execute
    allow_any_instance_of(Account).to receive(:workflow_feature_enabled?).and_return(true)

    # Stub S3 requests for workflow data cleanup
    stub_request(:any, /fs-attachment-test.s3.amazonaws.com/).to_return(status: 200, body: '', headers: {})

    # Clear existing workflows to avoid interference
    Account.current.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
  end

  # Common teardown for placeholder tests
  def teardown_placeholder_test_environment
    make_account_current
    disable_feature(:service_catalog)
    disable_feature(:rte_fields)
    disable_feature(:formula_attachment_fields)
    clear_flag(:itsm_sr_new_fields)
    Account.current.disable_support_v2
    # Clean up workflows
    Account.current.all_workflows.where(module_id: Workflow::WF_MODULES_LIST['ticket']).destroy_all
  end
  # ============================================================================
  # TICKET CUSTOM LOOKUP (label-derived field name) — workflow + email
  # ============================================================================

  # Liquid token base for a lookup field (e.g. lf_email from lf_email_530).
  def ticket_lookup_placeholder_base(field)
    field.name.sub(/_\d+$/, '')
  end

  # All-users lookup whose label drives the field name (Email / Id regression cases).
  def create_ticket_all_users_lookup_field!(label:, field_alias:, workspace_id:)
    # TicketHelper#create_ticket_lookup_field maps data_source via DATA_SOURCES[index][0],
    field = create_ticket_lookup_field(
      field_alias: field_alias,
      data_source: 4,
      workspace_id: workspace_id
    )
    field.update!(label: label, label_in_portal: label)
    Account.current.clear_ticket_fields_from_cache
    field.workspace.clear_ticket_fields_from_cache
    field.reload
  end

  # Create an incident ticket via API with a lookup custom field set to +user+.
  def create_ticket_with_lookup_field!(field:, user:, workspace_id:, headers:, requester_email:)
    params = {
      subject: "Lookup placeholder ticket #{Time.now.to_i}",
      description: '<p>custom lookup label placeholder integration</p>',
      email: requester_email,
      status: 2,
      priority: 1,
      workspace_id: workspace_id,
      custom_fields: { field.api_name => user.id.to_s },
      headers: headers
    }
    Sidekiq::Testing.inline! { create_ticket(**params) }
    expect(response).to have_http_status(:created), "ticket create failed: #{response.body}"
    body = JSON.parse(response.body)
    ticket_id = body.dig('ticket', 'display_id') || body.dig('ticket', 'id')
    @account.make_current
    Account.current.tickets.find_by!(display_id: ticket_id)
  end

  def expect_lookup_placeholders_resolved_in_html!(html, user:, include_email: true)
    expect(html).to include(user.id.to_s)
    expect(html).to include(user.email) if include_email
    expect(html).not_to include('{{ticket.')
  end

  # Seed NEW_TICKET requester template with lookup id/email placeholders for the given token base.
  def configure_new_ticket_lookup_email_template!(workspace:, base_token:)
    template = "<p>User {{ticket.#{base_token}_id}} email {{ticket.#{base_token}_email}}</p>"
    en = workspace.email_notifications.find_by(notification_type: EmailNotification::NEW_TICKET)
    en.update_columns(
      requester_notification: true,
      requester_subject_template: "Lookup placeholder #{Time.now.to_i}",
      requester_template: template
    )
  end
end
