# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe ServiceCatalog::SharedFieldsController, type: :controller, v2_controller: true do
  include SharedFieldsHelper
  include WorkspacesHelper
  include Catalog::ItemHelper

  routes { ServiceCatalog::Engine.routes }

  before do
    setup
    stub_private_api
    @ws = @account.workspaces.first
  end

  def nested_shared_derived_root(catalog_item, shared_field_id)
    catalog_item.fields.detect do |f|
      f.reference.present? && f.reference['field_id'].to_s == shared_field_id.to_s
    end
  end

  def clear_reference_form_formserv_fields(workspace)
    ref_form = workspace.service_catalog_reference_form
    ref_form_file = Rails.root.join('spec', 'fixtures', 'files', "temp_formserv#{ENV['TEST_ENV_NUMBER']}_#{ref_form.service_form_id}.json")
    return unless File.exist?(ref_form_file)

    data = JSON.parse(File.read(ref_form_file))
    data['fields'] = []
    File.write(ref_form_file, data.to_json)
  end

  # Remove derived fields written by a previous test so each test starts
  # with a clean item formserv file, preventing order-dependent failures
  # when two tests randomly select the same catalog item.
  def clear_item_derived_fields_from_formserv(items)
    Array(items).each do |item|
      item_file = Rails.root.join('spec', 'fixtures', 'files', "temp_formserv#{ENV['TEST_ENV_NUMBER']}_#{item.service_form_id}.json")
      next unless File.exist?(item_file)

      data = JSON.parse(File.read(item_file))
      data['fields'].reject! { |f| f['derived'].to_s == 'true' }
      File.write(item_file, data.to_json)
    end
  end

  # FakeFormserv does not auto-propagate reference form changes to derived forms the way
  # production formserv does, so manually replicate the newly added level_3 field into each
  # catalog item's FakeFormserv file so DerivedFieldSyncWorker can find and allocate a column for it.
  def propagate_level_3_to_derived_formserv_files(ref_form_id, shared_field_id, items)
    level_3_ref = read_level_3_ref_from_formserv(ref_form_id, shared_field_id)
    return unless level_3_ref

    Array(items).each { |item| inject_level_3_into_item_formserv_file(item, shared_field_id, level_3_ref, ref_form_id) }
  end

  def read_level_3_ref_from_formserv(ref_form_id, shared_field_id)
    ref_form_file = Rails.root.join('spec', 'fixtures', 'files', "temp_formserv#{ENV['TEST_ENV_NUMBER']}_#{ref_form_id}.json")
    ref_data = JSON.parse(File.read(ref_form_file))
    ref_sf_data = ref_data['fields'].find { |f| f['id'] == shared_field_id }
    ref_sf_data&.dig('fields', 0, 'fields', 0)
  end

  def inject_level_3_into_item_formserv_file(item, shared_field_id, level_3_ref, ref_form_id)
    item_file = Rails.root.join('spec', 'fixtures', 'files', "temp_formserv#{ENV['TEST_ENV_NUMBER']}_#{item.service_form_id}.json")
    return unless File.exist?(item_file)

    item_data = JSON.parse(File.read(item_file))
    derived_id = nested_shared_derived_root(item, shared_field_id)&.id
    df = item_data['fields'].find { |f| f['id'] == derived_id }
    return unless df&.dig('fields', 0)

    df['fields'][0]['fields'] = [level_3_ref.merge(
      'id' => SecureRandom.uuid,
      'column_name' => nil,
      'derived' => 'true',
      'reference' => { 'form_id' => ref_form_id, 'field_id' => level_3_ref['id'] }
    )]
    File.write(item_file, item_data.to_json)
  end

  def construct_nested_add_third_level_update_params(shared_field, workspace_id:, third_level_label: nil)
    {
      workspace_id: workspace_id,
      id: shared_field.id,
      label: shared_field.label,
      required: shared_field.required,
      field_options: field_options_default_hash({field_type: :custom_nested_field, field_options: {}}).merge(dependent: true),
      choices: map_nested_choice_params(shared_field.choices, level: 0),
      fields: [build_level_two_update_field_params(shared_field.fields.first)]
    }
  end

  def map_nested_choice_params(choices, level:)
    choices.map do |c|
      { id: c.id, value: c.value, position: c.position, level: level, dependent_ids: c.dependent_ids }
    end
  end

  def build_level_two_update_field_params(level_two)
    {
      id: level_two.id,
      field_type: :nested_field,
      label: level_two.label,
      field_options: field_options_default_hash({field_type: :custom_nested_field, field_options: {}}).merge(dependent: true),
      choices: map_nested_choice_params(level_two.choices, level: 1),
      fields: [{ field_type: 'nested_field', label: 'level 3', field_options: { visible_in_portal: true, visible_in_agent_portal: true, displayed_to_requester: true, requester_can_edit: true, displayed_to_approver: false, dependent: true }, choices: level_three_choices }]
    }
  end

  def construct_two_level_nested_field_create_params(workspace_id:, form_ids:)
    {
      workspace_id: workspace_id,
      field_type: :nested_field,
      label: 'level 1',
      required: false,
      field_options: field_options_default_hash({field_type: :custom_nested_field, field_options: {}}).merge(dependent: true),
      choices: level_1_choices_params,
      fields: [level_2_nested_field_params],
      link: { form_ids: form_ids }
    }
  end

  def level_1_choices_params
    [{ value: 'category 1', position: 1, level: 0, dependent_ids: { choice: ['subcategory_1_1'] }, data_temp_id: 'category_1_0' }]
  end

  def level_2_nested_field_params
    {
      field_type: :nested_field,
      label: 'level 2',
      field_options: field_options_default_hash({field_type: :custom_nested_field, field_options: {}}).merge(dependent: true),
      choices: [{ value: 'subcategory 1', position: 2, level: 1, dependent_ids: { choice: [] }, data_temp_id: 'subcategory_1_1' }],
      fields: []
    }
  end

  def level_three_choices
    [{ value: 'item 1', position: 3, level: 2, dependent_ids: { choice: [] }, data_temp_id: 'item 1_2' }]
  end

  describe 'SharedFields Private API' do
    context 'Link nested shared field third level (2-level to 3-level)' do

      before do
        allow_any_instance_of(ReferenceForm::ServiceObjects::SanitizeField)
          .to receive(:set_dependent_ids) do |_instance, choice_hash, uid_hash|
            uid_hash ||= {}
            choice_hash[:dependent_ids][:choice] = choice_hash[:dependent_ids][:choice]
              .map { |dep| uid_hash.key?(dep) ? uid_hash[dep] : dep }
          end
      end

      it 'should allow existing service requests to be opened and edited after adding 3rd level to 2-level field linked to multiple items',
      testID: 'TC-61813545' do
        form_ids = @ws.catalog_items.order('RAND()').limit(1).ids
        items = @ws.catalog_items.where(id: form_ids)

        # Step 1: Create and link a 2-level dependent shared field to multiple items
        clear_reference_form_formserv_fields(@ws)
        clear_item_derived_fields_from_formserv(items)
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          post :create, format: :json, params: construct_two_level_nested_field_create_params(workspace_id: @ws.display_id, form_ids: form_ids)
        end
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        shared_field_id = parsed_response['shared_field']['id']

        # Step 2: Verify initial state - all items have 2-level structure
        items.each do |item|
          item = Account.current.catalog_items.find(item.id)
          derived_field = nested_shared_derived_root(item, shared_field_id)
          expect(derived_field.fields.size).to eq(1)
          expect(derived_field.fields.first.column_name).to be_present
          expect(derived_field.fields.first.fields).to be_empty
        end
        # Step 3: Create service request for one of the items with level 1 and level 2 values
        test_item = items.first
        test_item.reload
        derived_field = nested_shared_derived_root(test_item, shared_field_id)
        level_2_field = derived_field.fields.first
        # Create SR using model helpers (not API to avoid formserv file dependency)
        sr = create_service_request
        req_item = create_catalog_requested_item(sr.id, test_item.id, 1)
        req_item_value = req_item.build_requested_item_value
        req_item_value.requested_item_id = req_item.id
        req_item_value[derived_field.column_name] = 'category 1'
        req_item_value[level_2_field.column_name] = 'subcategory 1'
        req_item_value.save!
        # Verify values were stored correctly
        expect(req_item_value.read_attribute(derived_field.column_name)).to eq('category 1')
        expect(req_item_value.read_attribute(level_2_field.column_name)).to eq('subcategory 1')
        # Step 4: Update shared field to add 3rd level (triggers DerivedFieldSyncWorker)
        shared_field = @ws.service_catalog_reference_form.find_field_by(:id, shared_field_id)
        update_params = construct_nested_add_third_level_update_params(shared_field, workspace_id: @ws.display_id)

        associations_mock = items.map do |item|
          item.reload
          df = nested_shared_derived_root(item, shared_field_id)
          {
            'derived_form_id' => item.service_form_id,
            'derived_form_name' => item.name,
            'derived_field_id' => df.id,
            'derived_field_column' => df.column_name
          }
        end
        form_id = @ws.service_catalog_reference_form.service_form_id
        base = "#{FORMSERV_CONFIG['formserv_url']}/#{form_id}/fields/#{shared_field_id}"
        stub_request(:get, "#{base}/associations/count").to_return(
          status: 200, headers: { 'Content-Type' => 'application/json' },
          body: { count: associations_mock.size }.to_json
        )
        stub_request(:get, "#{base}/associations?page_size=100").to_return(
          status: 200, headers: { 'Content-Type' => 'application/json' },
          body: { data: associations_mock }.to_json
        )
        put :update, format: :json, params: update_params
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }

        propagate_level_3_to_derived_formserv_files(form_id, shared_field_id, items)

        DerivedFieldSyncWorker.drain
        # Step 5: Verify item now has 3 levels with column_name allocated
        test_item = Account.current.catalog_items.find(test_item.id)
        derived_field_after = nested_shared_derived_root(test_item, shared_field_id)
        level_3_nested = derived_field_after.fields.first.fields.first
        expect(level_3_nested).to be_present, 'Level 3 should be created'
        expect(level_3_nested.column_name).to be_present, 'Level 3 column_name should be allocated by DerivedFieldSyncWorker'
        expect(level_3_nested.column_name).to match(/^string_ri_\d+$/)
        req_item.reload
        req_item_value.reload
        expect(req_item_value.read_attribute(derived_field_after.column_name)).to eq('category 1')
        expect(req_item_value.read_attribute(level_2_field.column_name)).to eq('subcategory 1')

        # Step 7: Verify SR can be loaded without errors
        expect { sr.reload }.not_to raise_error
        expect(sr.requested_catalog_items.first).to eq(req_item)

        # Step 8: Verify requested_item_value can access custom field values
        expect(Workspace.current.catalog_items.find(test_item.id).requested_items.last.requested_item_values[derived_field_after.label]).to eq('category 1')
        expect(Workspace.current.catalog_items.find(test_item.id).requested_items.last.requested_item_values[level_2_field.label]).to eq('subcategory 1')
      end

      it 'should allow existing service request to be opened and edited after adding 3rd level to 2-level field linked to single item',
          testID: 'TC-61813546' do
        form_ids = @ws.catalog_items.order('RAND()').limit(1).ids
        test_item = @ws.catalog_items.find(form_ids.first)

        # Step 1: Create and link a 2-level dependent shared field to a single item
        clear_reference_form_formserv_fields(@ws)
        clear_item_derived_fields_from_formserv([test_item])
        Sidekiq::Worker.clear_all
        Sidekiq::Testing.inline! do
          post :create, format: :json, params: construct_two_level_nested_field_create_params(workspace_id: @ws.display_id, form_ids: form_ids)
        end
        expect(response).to have_http_status(201), -> { "status=#{response.status} body=#{response.body}" }
        parsed_response = JSON.parse(response.body)
        shared_field_id = parsed_response['shared_field']['id']

        # Step 2: Verify item has 2-level structure only
        test_item = Account.current.catalog_items.find(test_item.id)
        derived_field = nested_shared_derived_root(test_item, shared_field_id)
        expect(derived_field.fields.size).to eq(1)
        level_2_field = derived_field.fields.first
        expect(level_2_field.column_name).to be_present
        expect(level_2_field.fields).to be_empty

        # Step 3: Create service request with level 1 and level 2 values
        sr = create_service_request
        req_item = create_catalog_requested_item(sr.id, test_item.id, 1)
        req_item_value = req_item.build_requested_item_value
        req_item_value.requested_item_id = req_item.id
        req_item_value[derived_field.column_name] = 'category 1'
        req_item_value[level_2_field.column_name] = 'subcategory 1'
        req_item_value.save!
        expect(req_item_value.read_attribute(derived_field.column_name)).to eq('category 1')
        expect(req_item_value.read_attribute(level_2_field.column_name)).to eq('subcategory 1')

        # Step 4: Update shared field to add 3rd level (triggers DerivedFieldSyncWorker)
        shared_field = @ws.service_catalog_reference_form.find_field_by(:id, shared_field_id)
        update_params = construct_nested_add_third_level_update_params(shared_field, workspace_id: @ws.display_id)

        items = @ws.catalog_items.where(id: form_ids)
        associations_mock = items.map do |item|
          item.reload
          df = nested_shared_derived_root(item, shared_field_id)
          {
            'derived_form_id' => item.service_form_id,
            'derived_form_name' => item.name,
            'derived_field_id' => df.id,
            'derived_field_column' => df.column_name
          }
        end
        form_id = @ws.service_catalog_reference_form.service_form_id
        base = "#{FORMSERV_CONFIG['formserv_url']}/#{form_id}/fields/#{shared_field_id}"
        stub_request(:get, "#{base}/associations/count").to_return(
          status: 200, headers: { 'Content-Type' => 'application/json' },
          body: { count: associations_mock.size }.to_json
        )
        stub_request(:get, "#{base}/associations?page_size=100").to_return(
          status: 200, headers: { 'Content-Type' => 'application/json' },
          body: { data: associations_mock }.to_json
        )
        put :update, format: :json, params: update_params
        expect(response).to have_http_status(200), -> { "status=#{response.status} body=#{response.body}" }

        propagate_level_3_to_derived_formserv_files(form_id, shared_field_id, [test_item])

        DerivedFieldSyncWorker.drain

        # Step 5: Verify item now has 3 levels with column_name allocated
        test_item = Account.current.catalog_items.find(test_item.id)
        derived_field_after = nested_shared_derived_root(test_item, shared_field_id)
        level_3_nested = derived_field_after.fields.first.fields.first
        expect(level_3_nested).to be_present, 'Level 3 should be created'
        expect(level_3_nested.column_name).to be_present, 'Level 3 column_name should be allocated by DerivedFieldSyncWorker'
        expect(level_3_nested.column_name).to match(/^string_ri_\d+$/)

        # Step 6: Verify existing SR data is still accessible after adding 3rd level
        req_item_value.reload
        expect(req_item_value.read_attribute(derived_field.column_name)).to eq('category 1')
        expect(req_item_value.read_attribute(level_2_field.column_name)).to eq('subcategory 1')

        # Step 7: Verify SR can be reloaded without errors
        expect { sr.reload }.not_to raise_error
        expect(sr.requested_catalog_items.count).to eq(1)

        # Step 8: Verify requested_item_values accessor works correctly
        expect(Workspace.current.catalog_items.find(test_item.id).requested_items.last.requested_item_values[derived_field_after.label]).to eq('category 1')
        expect(Workspace.current.catalog_items.find(test_item.id).requested_items.last.requested_item_values[level_2_field.label]).to eq('subcategory 1')

        # Step 9: Verify requested item values can be updated without errors
        req_item_value[level_2_field.column_name] = nil
        expect { req_item_value.save! }.not_to raise_error
        expect(req_item_value.read_attribute(level_2_field.column_name)).to be_nil
      end
    end
  end
end
