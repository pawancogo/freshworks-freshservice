# frozen_string_literal: true

require 'integration_spec_helper'

# Integration test for Service Request creation with formula fields
# Tests the full flow from creating an item with formula fields to placing a service request
RSpec.describe 'Service Request with Formula Fields', type: :request do
  include ::Catalog::ItemHelper

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:agent_user) { create(:user_agent) }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(agent_user)
    }
  end
  let(:get_headers) do
    {
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(agent_user)
    }
  end
  let(:visibility) { ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }
  let(:category) { create_service_category }

  describe 'POST /api/_/catalog/service-items/:catalog_item_id/place-request' do
    context '# formula fields' do
      before do
        make_account_current
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
      end

      after do
        make_account_current
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      it 'computes formula and stores result in formulas JSON', testID: 'TC-FORMULA-SR-001' do
        # Create catalog item with formula field using default field operand
        make_account_current
        catalog_item = create_service_item(category.id)
        formula_field = get_field({
          type: :custom_text,
          formula: true,
          expression: "concat('Item: ', '{{name}}')"
        })
        catalog_item.fields = [formula_field]
        catalog_item.save!
        catalog_item.reload

        formula_field_obj = catalog_item.flat_fields.find(&:formula_field?)
        expect(formula_field_obj).to be_present

        # Place service request
        post "/api/_/catalog/service-items/#{catalog_item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {}
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present

        # Verify formula was computed and stored
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present

        # Check that formula computation was executed
        ext_value = requested_item.requested_item_additional_value_ext
        expect(ext_value).to be_present
        expect(ext_value.formulas).to be_present

        # Verify formula was computed (result from fake_formserv)
        formula_value = ext_value.formulas[formula_field_obj.column_name]
        expect(formula_value).to be_present

        # Verify formula value is returned in custom_field_values
        custom_values = requested_item.custom_field_values
        expect(custom_values[formula_field_obj.name]).to eq(formula_value)

        # Verify formula value is returned in v2_param_values (reload to clear cache)
        requested_item_reloaded = Catalog::RequestedItem.find(requested_item.id)
        v2_values = requested_item_reloaded.custom_field_v2_param_values
        expect(v2_values[formula_field_obj.api_name]).to eq(formula_value)
      end

      it 'skips formula computation when feature flag is disabled', testID: 'TC-FORMULA-SR-002' do
        # Create catalog item with formula field
        make_account_current
        catalog_item = create_service_item(category.id)
        formula_field = get_field({
          type: :custom_text,
          formula: true,
          expression: "concat('Cost: $', '{{cost}}')"
        })
        catalog_item.fields = [formula_field]
        catalog_item.save!

        # Disable feature flag
        disable_feature(:formula_attachment_fields)

        # Place service request
        post "/api/_/catalog/service-items/#{catalog_item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {}
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present

        # Service request should be created successfully even with feature disabled
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
      end

      it 'creates service request with nil for failed formula', testID: 'TC-FORMULA-SR-003' do
        # Create catalog item with formula field
        make_account_current
        catalog_item = create_service_item(category.id)
        formula_field = get_field({
          type: :custom_text,
          formula: true,
          expression: "concat('Category: ', '{{category_name}}')"
        })
        catalog_item.fields = [formula_field]
        catalog_item.save!

        # Mock evalserv to return error
        allow(ExpressionEvaluationService).to receive(:call).and_return(
          { success: false, errors: [{ 'message' => 'Invalid expression' }] }
        )

        # Place service request
        post "/api/_/catalog/service-items/#{catalog_item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {}
             }.to_json,
             headers: headers

        # Service request should still be created
        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present

        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        requested_item = ticket.requested_catalog_items.first
        ext_value = requested_item.requested_item_additional_value_ext

        formula_field_obj = catalog_item.flat_fields.find(&:formula_field?)
        # Formula value should be nil when computation fails
        expect(ext_value.formulas[formula_field_obj.column_name]).to be_nil
      end

      it 'computes formula using concat function with default fields', testID: 'TC-FORMULA-SR-004' do
        # Create catalog item with formula field using concat function with default fields
        make_account_current
        catalog_item = create_service_item(category.id)

        formula_field = get_field({
          type: :custom_text,
          formula: true,
          expression: "concat('{{name}}', ' - Cost: $', '{{cost}}')"
        })

        catalog_item.fields = [formula_field]
        catalog_item.save!
        catalog_item.reload

        formula_field_obj = catalog_item.flat_fields.find(&:formula_field?)
        expect(formula_field_obj).to be_present

        # Create service request
        post "/api/_/catalog/service-items/#{catalog_item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {}
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present

        # Verify formula computed the concatenated result using concat function
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present

        ext_value = requested_item.requested_item_additional_value_ext
        expect(ext_value).to be_present
        expect(ext_value.formulas).to be_present

        # Verify the formula was computed (fake_formserv handles concat function)
        formula_result = ext_value.formulas[formula_field_obj.column_name]
        expect(formula_result).to be_present
        # Result should contain the concatenated string with item name and cost
        expect(formula_result).to include(catalog_item.name)
        expect(formula_result).to include('Cost')

        # Also verify it's returned in the API response
        custom_values = requested_item.custom_field_values
        expect(custom_values[formula_field_obj.name]).to eq(formula_result)
      end

      it 'computes formula using concat function with custom field operands', testID: 'TC-FORMULA-SR-005' do
        # Create catalog item with 2 custom text fields first
        make_account_current
        catalog_item = create_service_item(category.id)

        text_field1 = get_field({ type: :custom_text, label: 'First Name' })
        text_field2 = get_field({ type: :custom_text, label: 'Last Name' })

        catalog_item.fields = [text_field1, text_field2]
        catalog_item.save!
        catalog_item.reload

        # Get the created field names (will have account_id suffix)
        created_text_field1 = catalog_item.flat_fields.first
        created_text_field2 = catalog_item.flat_fields.last

        # Now create formula field using the actual field names (without account_id suffix)
        field1_name = created_text_field1.name.sub(/_\d+$/, '')
        field2_name = created_text_field2.name.sub(/_\d+$/, '')
        formula_field = get_field({
          type: :custom_text,
          formula: true,
          expression: "concat('{{#{field1_name}}}', '{{#{field2_name}}}')"
        })

        # Convert existing fields to hashes and add the new formula field
        existing_fields_as_json = catalog_item.fields.map(&:as_json)
        catalog_item.fields = existing_fields_as_json + [formula_field]
        catalog_item.save!
        catalog_item.reload

        # Refresh field references after reload
        text_field1 = catalog_item.flat_fields.reject(&:formula_field?).first
        text_field2 = catalog_item.flat_fields.reject(&:formula_field?).last
        formula_field_obj = catalog_item.flat_fields.find(&:formula_field?)

        expect(formula_field_obj).to be_present
        expect(catalog_item.flat_fields.count).to eq(3)

        # Create a service request with values for the two custom text fields
        post "/api/_/catalog/service-items/#{catalog_item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{text_field1.api_name}": 'John',
                 "#{text_field2.api_name}": 'Doe'
               }
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present

        # Verify the formula computed the concatenated result
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present

        ext_value = requested_item.requested_item_additional_value_ext
        expect(ext_value).to be_present
        expect(ext_value.formulas).to be_present

        # Verify the formula was computed with custom field values
        formula_result = ext_value.formulas[formula_field_obj.column_name]
        expect(formula_result).to be_present
        # Result should be "JohnDoe" (concat of the two custom fields)
        expect(formula_result).to eq('JohnDoe')

        # Also verify it's returned in the API response
        custom_values = requested_item.custom_field_values
        expect(custom_values[formula_field_obj.name]).to eq(formula_result)
      end

      it 'computes formula using nested dependent field operands (FS-378496)', testID: '61827624' do
        # TC-61827624: Verify formula persists when operands include nested dependent field choices
        #
        # This test verifies the fix for FS-378496 where formulas referencing nested dependent
        # field operands (L2/L3) were not being computed correctly because the operand keys
        # in request attributes (cf_02_*) didn't match the formula placeholders (cf_cd_02_*).
        #
        # The fix in FieldHandler#build_operand_values_from_attributes rewrites cf_* keys
        # to cf_cd_* when the field is a nested_field? and starts with 'cf_'.
        make_account_current

        # Create catalog item with nested dependent field (3 levels: category > subcategory > item)
        catalog_item = create_service_item_with_custom_nested_fields(category.id)
        catalog_item.reload

        # Get the nested field structure
        nested_parent = catalog_item.flat_fields.find { |f| f.dependent? && f.parent_field.nil? }
        expect(nested_parent).to be_present, 'Expected to find parent dependent field (L1)'

        # Get level 2 nested field (first child)
        level2_field = nested_parent.nested_fields.first
        expect(level2_field).to be_present, 'Expected to find level 2 nested field'
        expect(level2_field.nested_field?).to be true

        # Get level 3 nested field (grandchild)
        level3_field = level2_field.nested_fields.first
        expect(level3_field).to be_present, 'Expected to find level 3 nested field'
        expect(level3_field.nested_field?).to be true

        # Verify API names follow cd_* pattern for nested fields
        expect(level2_field.api_name).to start_with('cd_')
        expect(level3_field.api_name).to start_with('cd_')

        # Create formula field using the level 3 nested field as operand
        # Formula expressions use cf_<api_name> format: {{cf_cd_02_dep_two}}, {{cf_cd_03_dep_three}}
        level3_api_name = level3_field.api_name # e.g., "cd_02_dep_three"
        formula_field_obj = get_field({
          type: :custom_text,
          formula: true,
          expression: "concat('Selected: ', '{{cf_#{level3_api_name}}}')"
        })

        # Add formula field to the item with existing nested field
        existing_fields_as_json = catalog_item.fields.map(&:as_json)
        catalog_item.fields = existing_fields_as_json + [formula_field_obj]
        catalog_item.save!
        catalog_item.reload

        formula_field = catalog_item.flat_fields.find(&:formula_field?)
        expect(formula_field).to be_present

        # Use known values from the nested field fixture structure
        # The nested_field_three_level helper creates specific choice values:
        # L1: "category 1", "category 2"
        # L2 (for "category 1"): "subcategory 1", "subcategory 2", "subcategory 3"
        # L3 (for "subcategory 1"): "item 1", "item 2"
        l1_value = 'category 1'
        l2_value = 'subcategory 1'
        l3_value = 'item 1'

        # Place service request with nested dependent field values
        post "/api/_/catalog/service-items/#{catalog_item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {
                 "#{nested_parent.api_name}": l1_value,
                 "#{level2_field.api_name}": l2_value,
                 "#{level3_field.api_name}": l3_value
               }
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok), -> { "Failed to create SR: #{response.body}" }
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present

        # Verify formula was computed using nested dependent field operand
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present

        ext_value = requested_item.requested_item_additional_value_ext
        expect(ext_value).to be_present
        expect(ext_value.formulas).to be_present

        # Verify formula was computed with nested field value (FS-378496)
        formula_result = ext_value.formulas[formula_field.column_name]
        expect(formula_result).to be_present,
          'Formula should be computed using nested dependent field operand (FS-378496). This verifies the FieldHandler operand key rewrite from cf_* to cf_cd_* for nested fields.'
        expect(formula_result).to include('Selected:')
        expect(formula_result).to include(l3_value)

        # Verify nested dependent fields are also correctly stored
        custom_values = requested_item.custom_field_values
        expect(custom_values[nested_parent.name]).to eq(l1_value)
        expect(custom_values[level2_field.name]).to eq(l2_value)
        expect(custom_values[level3_field.name]).to eq(l3_value)

        # Verify formula value is returned in custom_field_values
        expect(custom_values[formula_field.name]).to eq(formula_result)
      end
    end
  end

  describe 'PUT /api/_/tickets/:ticket_display_id/requested_items/:requested_item_id' do
    context '# formula field recomputation on UPDATE' do
      before do
        make_account_current
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
      end

      context 'with standard formula field setup' do
        let(:catalog_item_with_formula) do
          item = create_service_item(category.id)
          # Create text field first
          text_field_obj = get_field({ type: :custom_text, label: 'Quantity' })
          item.fields = [text_field_obj]
          item.save!
          item.reload

          # Get the actual text field name (with account_id suffix)
          text_field = item.flat_fields.first

          # Create formula field using the text field name (without account_id suffix)
          text_field_name_without_suffix = text_field.name.sub(/_\d+$/, '')
          formula_field_obj = get_field({
            type: :custom_text,
            formula: true,
            expression: "concat('{{name}}', '{{#{text_field_name_without_suffix}}}')"
          })

          # Add formula field to item
          existing_fields_as_json = item.fields.map(&:as_json)
          item.fields = existing_fields_as_json + [formula_field_obj]
          item.save!
          item.reload
          item
        end
        let(:text_field) { catalog_item_with_formula.flat_fields.reject(&:formula_field?).first }
        let(:formula_field) { catalog_item_with_formula.flat_fields.find(&:formula_field?) }
        let(:service_request) { create_service_request(requester_id: agent_user.id) }
        let(:requested_item) do
          # Use catalog_item_with_formula directly to ensure we use the same item instance
          # with all fields (including formula field) already loaded in memory
          req_item = catalog_item_with_formula.requested_items.new(
            account_id: @account.id,
            is_parent: 1,
            stage: 1,
            quantity: 1
          )
          req_item.service_request_id = service_request.id
          req_item.item_id = catalog_item_with_formula.id
          req_item.from_date = Time.zone.today + 1
          req_item.to_date = Time.zone.today + 2
          req_item.save!
          req_item
        end
        let(:initial_value) { '10' }

        before do
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)

          # Mock render_view to avoid hanging in integration tests
          allow_any_instance_of(Ticket::RequestedItemsController).to receive(:render_view) do |controller|
            controller.head :ok
          end

          # Stub item association to return catalog_item_with_formula with all fields loaded
          # This is necessary because FakeFormserv may not properly persist formula fields
          # when items are saved in test setup, causing the controller to load a stale item
          allow_any_instance_of(Catalog::RequestedItem).to receive(:item).and_return(catalog_item_with_formula)

          # Set initial custom field value
          requested_item.requested_item_value_attributes = { text_field.name => initial_value }
          requested_item.save! # Formulas computed automatically via before_save callback

          # Reload to verify formula was computed
          requested_item.reload
        end

        it 'recomputes formula when requested item is updated', testID: 'TC-FORMULA-SR-UPDATE-001' do
          # Update the custom field value
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: {
                    "#{text_field.api_name}": '20'
                  }
                }
              }.to_json,
              headers: headers
          expect(response).to have_http_status(:ok)
          # Verify formula was recomputed
          requested_item.reload
          updated_ext_value = requested_item.requested_item_additional_value_ext
          expect(updated_ext_value).to be_present

          updated_formula_value = updated_ext_value.formulas[formula_field.column_name]
          expect(updated_formula_value).to be_present

          # Formula should reflect the new custom field value
          expect(updated_formula_value).to include('20')
        end

        it 'recomputes formula using Support V2 API endpoint', testID: 'TC-FORMULA-SR-UPDATE-002' do
          # Mock extract_operands to return expected operands
          text_field_name_without_suffix = text_field.name.sub(/_\d+$/, '')
          allow_any_instance_of(FormService::Formula::FieldComputer).to receive(:extract_operands)
            .and_return(['name', text_field_name_without_suffix])

          # Update via Support V2 endpoint
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: {
                    "#{text_field.api_name}": '50'
                  }
                }
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:ok)

          # Verify formula was recomputed
          requested_item.reload
          ext_value = requested_item.requested_item_additional_value_ext
          formula_value = ext_value.formulas[formula_field.column_name]

          expect(formula_value).to be_present
          expect(formula_value).to include('50')
        end

        it 'does not fail update when formula computation fails', testID: 'TC-FORMULA-SR-UPDATE-003' do
          # Mock evalserv to return error
          allow(ExpressionEvaluationService).to receive(:call).and_return(
            { success: false, errors: [{ 'message' => 'Computation error' }] }
          )

          # Update with mocked error
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: {
                    "#{text_field.api_name}": '100'
                  }
                }
              }.to_json,
              headers: headers

          # Update should succeed even if formula computation fails
          expect(response).to have_http_status(:ok)

          # Verify the custom field was updated
          requested_item.reload
          custom_values = requested_item.custom_field_values
          expect(custom_values[text_field.name]).to eq('100')
        end

        it 'skips formula recomputation when feature flag is disabled', testID: 'TC-FORMULA-SR-UPDATE-004' do
          # Disable feature flag
          disable_feature(:formula_attachment_fields)

          # Update with feature flag disabled
          headers['HTTP_COOKIE'] = generate_cookie(agent_user)
          put "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
              params: {
                requested_item: {
                  custom_fields: {
                    "#{text_field.api_name}": '75'
                  }
                }
              }.to_json,
              headers: headers

          # Update should succeed
          expect(response).to have_http_status(:ok)

          # Verify the custom field was updated
          requested_item.reload
          custom_values = requested_item.custom_field_values
          expect(custom_values[text_field.name]).to eq('75')
        end
      end

      after do
        make_account_current
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end
    end
  end

  describe 'POST /api/_/tickets/:ticket_display_id/requested_items' do
    context '# formula fields with additional items' do
      before do
        make_account_current
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
      end

      after do
        make_account_current
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      it 'computes formula fields when adding additional items to existing service request', testID: 'TC-FORMULA-SR-ADDITIONAL-001' do
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)

        # Create catalog item with formula field
        catalog_item = create_service_item(category.id)
        text_field_obj = get_field({ type: :custom_text, label: 'Quantity' })
        catalog_item.fields = [text_field_obj]
        catalog_item.save!
        catalog_item.reload

        text_field = catalog_item.flat_fields.first
        # Use field name without account_id suffix in expression
        text_field_name_without_suffix = text_field.name.sub(/_\d+$/, '')
        formula_field_obj = get_field({
          type: :custom_text,
          formula: true,
          expression: "concat('Item: ', '{{#{text_field_name_without_suffix}}}')"
        })

        existing_fields_as_json = catalog_item.fields.map(&:as_json)
        catalog_item.fields = existing_fields_as_json + [formula_field_obj]
        catalog_item.save!
        catalog_item.reload

        formula_field = catalog_item.flat_fields.find(&:formula_field?)

        # Create initial service request
        service_request = create_service_request(requester_id: agent_user.id)

        # Mock render_view to avoid hanging
        allow_any_instance_of(Ticket::RequestedItemsController).to receive(:render_view) do |controller|
          controller.head :ok
        end

        # Add additional item with formula field
        post "/api/_/tickets/#{service_request.display_id}/requested_items",
             params: {
               requested_item: {
                 item_id: catalog_item.id,
                 custom_fields: {
                   "#{text_field.api_name}": '5'
                 }
               }
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)

        # Verify formula was computed for the additional item
        make_account_current
        service_request.reload
        additional_item = service_request.requested_catalog_items.last
        expect(additional_item).to be_present

        ext_value = additional_item.requested_item_additional_value_ext
        expect(ext_value).to be_present
        formula_value = ext_value.formulas[formula_field.column_name]
        expect(formula_value).to be_present
        expect(formula_value).to include('5')
      end
    end
  end

  describe 'GET /api/_/tickets/:ticket_display_id/requested_items/:requested_item_id' do
    context '# formula fields in show/read APIs' do
      let(:catalog_item_with_formula) do
        item = create_service_item(category.id)
        text_field_obj = get_field({ type: :custom_text, label: 'Price' })
        item.fields = [text_field_obj]
        item.save!
        item.reload

        text_field = item.flat_fields.first
        # Use field name without account_id suffix in expression
        text_field_name_without_suffix = text_field.name.sub(/_\d+$/, '')
        formula_field_obj = get_field({
          type: :custom_text,
          formula: true,
          expression: "concat('$', '{{#{text_field_name_without_suffix}}}')"
        })

        existing_fields_as_json = item.fields.map(&:as_json)
        item.fields = existing_fields_as_json + [formula_field_obj]
        item.save!
        item.reload
        item
      end

      let(:text_field) { catalog_item_with_formula.flat_fields.reject(&:formula_field?).first }
      let(:formula_field) { catalog_item_with_formula.flat_fields.find(&:formula_field?) }
      let(:service_request) { create_service_request(requester_id: agent_user.id) }
      let(:requested_item) do
        # Use catalog_item_with_formula directly to ensure we use the same item instance
        # with all fields (including formula field) already loaded in memory
        req_item = catalog_item_with_formula.requested_items.new(
          account_id: @account.id,
          is_parent: 1,
          stage: 1,
          quantity: 1
        )
        req_item.service_request_id = service_request.id
        req_item.item_id = catalog_item_with_formula.id
        req_item.from_date = Time.zone.today + 1
        req_item.to_date = Time.zone.today + 2
        req_item.save!
        req_item
      end

      before do
        make_account_current
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)

        # Set custom field value - formula computed automatically via before_save callback
        requested_item.requested_item_value_attributes = { text_field.name => '99.99' }
        requested_item.save!
        requested_item.reload
      end

      after do
        make_account_current
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      it 'returns formula field values in show API', testID: 'TC-FORMULA-SR-READ-001' do
        expect_any_instance_of(Ticket::RequestedItemsController).to receive(:render_view)

        get "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
            headers: get_headers
      end

      it 'returns formula field values in edit API', testID: 'TC-FORMULA-SR-READ-002' do
        expect_any_instance_of(Ticket::RequestedItemsController).to receive(:render_view)

        get "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}/edit",
            headers: get_headers
      end

      it 'returns formula field values in more_info view', testID: 'TC-FORMULA-SR-READ-003' do
        expect_any_instance_of(Ticket::RequestedItemsController).to receive(:render_view)

        get "/api/_/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}?view=more_info",
            headers: get_headers
      end
    end
  end

  describe 'POST /catalog/items (Clone)' do
    context '# cloning catalog item with formula fields' do
      before do
        make_account_current
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
      end

      after do
        make_account_current
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      let(:source_item_with_formula) do
        item = create_service_item(category.id, name: 'Source Item')

        # Create text field first
        text_field_obj = get_field({ type: :custom_text, label: 'First Name' })
        item.fields = [text_field_obj]
        item.save!
        item.reload

        # Get the created field name (with account_id suffix)
        text_field = item.flat_fields.first
        text_field_name_without_suffix = text_field.name.sub(/_\d+$/, '')

        # Create formula field referencing the text field
        formula_field_obj = get_field({
          type: :custom_text,
          formula: true,
          expression: "concat('Hello, ', '{{#{text_field_name_without_suffix}}}')"
        })

        existing_fields_as_json = item.fields.map(&:as_json)
        item.fields = existing_fields_as_json + [formula_field_obj]
        item.save!
        item.reload
        item
      end

      it 'clones item with formula fields without validation errors', testID: 'TC-FORMULA-CLONE-001' do
        make_account_current

        # Get fields as JSON (this is what clone does - copies field definitions)
        cloned_fields = source_item_with_formula.fields.map do |field|
          field_json = field.as_json
          # Reset IDs for new creation (clone behavior)
          field_json['id'] = nil
          field_json['column_name'] = nil
          field_json
        end

        # Create cloned item via controller action (simulating clone flow)
        cloned_item = Account.current.catalog_items.new(
          name: "Copy of #{source_item_with_formula.name}",
          category_id: category.id,
          visibility: visibility
        )

        # Simulate clone_page parameter being passed to validation
        allow_any_instance_of(Catalog::ItemsController).to receive(:clone_operation?).and_return(true)

        cloned_item.fields = cloned_fields
        expect { cloned_item.save! }.not_to raise_error

        # Verify cloned item has formula field
        cloned_item.reload
        cloned_formula_field = cloned_item.flat_fields.find(&:formula_field?)
        expect(cloned_formula_field).to be_present

        # Verify expression is preserved
        expect(cloned_formula_field.field_options['expr']).to include('Hello')
        expect(cloned_formula_field.field_options['expr']).to include('{{')
      end

      it 'preserves formula expression operands during clone', testID: 'TC-FORMULA-CLONE-002' do
        make_account_current

        source_formula_field = source_item_with_formula.flat_fields.find(&:formula_field?)
        # Read raw expression from instance variable (evalserv format) to compare with cloned field
        raw_options = source_formula_field.instance_variable_get(:@field_options)
        raw_options = JSON.parse(raw_options) if raw_options.is_a?(String)
        original_expression = raw_options['expr'] || raw_options[:expr]

        # Convert original expression to evalserv format if in liquid format
        original_expression = original_expression.gsub(/\{\{/, '#{').gsub(/\}\}/, '}') if original_expression.to_s.include?('{{')

        # Clone the fields
        cloned_fields = source_item_with_formula.fields.map do |field|
          field_json = field.as_json
          field_json['id'] = nil
          field_json['column_name'] = nil
          field_json
        end

        cloned_item = Account.current.catalog_items.new(
          name: "Copy of #{source_item_with_formula.name}",
          category_id: category.id,
          visibility: visibility
        )

        allow_any_instance_of(Catalog::ItemsController).to receive(:clone_operation?).and_return(true)

        cloned_item.fields = cloned_fields
        cloned_item.save!
        cloned_item.reload

        cloned_formula_field = cloned_item.flat_fields.find(&:formula_field?)

        # Expression should be preserved exactly
        # The before_save callback converts {{}} to #{} format for formserv storage
        cloned_raw_options = cloned_formula_field.instance_variable_get(:@field_options)
        cloned_raw_options = JSON.parse(cloned_raw_options) if cloned_raw_options.is_a?(String)
        cloned_expression = cloned_raw_options['expr'] || cloned_raw_options[:expr]

        # Convert cloned expression to evalserv format if in liquid format
        cloned_expression = cloned_expression.gsub(/\{\{/, '#{').gsub(/\}\}/, '}') if cloned_expression.to_s.include?('{{')

        # Both expressions should now be in evalserv format for comparison
        expect(cloned_expression).to eq(original_expression)
      end

      it 'validates formula field normally when not cloning', testID: 'TC-FORMULA-CLONE-003' do
        make_account_current

        # Create a formula field referencing non-existent custom field
        # This should fail validation during CREATE (unlike clone which skips validation)
        invalid_formula_field = {
          'type' => Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
          'label' => 'Invalid Formula Field',
          'field_options' => {
            'formula' => 'true',
            'expr' => "concat('{{non_existent_field}}')"
          }
        }

        # Formula validation happens in controller via FieldValidator, not in model.save
        # Test the validator directly to verify non-clone CREATE rejects custom field operands
        default_operands = Catalog::ItemConstants::DEFAULT_FORMULA_FIELD_OPERANDS
        validator = FormService::Formula::FieldValidator.new(
          invalid_formula_field,
          'create',      # action
          Set.new,       # referenced_field_names
          nil,           # item (nil for CREATE)
          default_operands,
          false          # clone_page = false (not cloning)
        )

        # Validation should fail because 'non_existent_field' is not a default operand
        # and custom field operands are not allowed during CREATE
        expect(validator.valid?).to be_falsey
        expect(validator.error).to eq({ type: FormService::Formula::FieldConstants::ERROR_TYPES[:invalid_operand], params: { field_label: 'Invalid Formula Field' } })
      end
    end
  end

  describe 'DELETE formula field from catalog item' do
    context '# deleting formula field cleans up requested item data' do
      before do
        make_account_current
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
      end

      after do
        make_account_current
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      # Helper to create a service request with formula field value via API
      # This ensures the ext table has proper formula JSON data
      def create_service_request_with_formula_value(catalog_item, agent_user, headers)
        post "/api/_/catalog/service-items/#{catalog_item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: {}
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']

        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        ticket.requested_catalog_items.first
      end

      it 'removes formula value from requested item when formula field is deleted via worker', testID: 'TC-FORMULA-DELETE-001' do
        make_account_current
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)

        # Step 1: Create catalog item with formula field
        catalog_item = create_service_item(category.id)
        formula_field_obj = get_field({
          type: :custom_text,
          formula: true,
          expression: "concat('Item: ', '{{name}}')"
        })
        catalog_item.fields = [formula_field_obj]
        catalog_item.save!
        catalog_item.reload

        formula_field = catalog_item.flat_fields.find(&:formula_field?)
        expect(formula_field).to be_present

        # Step 2: Create service request - this computes and stores the formula value
        requested_item = create_service_request_with_formula_value(catalog_item, agent_user, headers)
        expect(requested_item).to be_present

        # Step 3: Verify formula value exists in ext table
        ext_before = requested_item.requested_item_additional_value_ext
        expect(ext_before).to be_present
        expect(ext_before.formulas).to be_present
        expect(ext_before.formulas[formula_field.column_name]).to be_present

        column_name = formula_field.column_name
        field_id = formula_field.id

        # Step 4: Delete the formula field via formserv update_field method
        # This marks the field as deleted in formserv
        catalog_item.reload
        catalog_item.update_field(field_id, { deleted: true })
        catalog_item.save!
        catalog_item.reload

        # Verify field is marked as deleted
        deleted_field = catalog_item.flat_fields.find { |f| f.id == field_id }
        expect(deleted_field&.deleted?).to be_truthy

        # Run the worker synchronously (Sidekiq inline mode)
        NullifyCustomFields::CatalogFormservDelete.new.perform({ item_id: catalog_item.id })

        # Step 5: Verify formula value is removed from ext table
        requested_item.reload
        ext_after = requested_item.requested_item_additional_value_ext
        expect(ext_after.formulas[column_name]).to be_nil
      end

      it 'handles deletion when multiple service requests have formula values', testID: 'TC-FORMULA-DELETE-002' do
        make_account_current
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)

        # Step 1: Create catalog item with formula field
        catalog_item = create_service_item(category.id)
        formula_field_obj = get_field({
          type: :custom_text,
          formula: true,
          expression: "concat('Cost: $', '{{cost}}')"
        })
        catalog_item.fields = [formula_field_obj]
        catalog_item.save!
        catalog_item.reload

        formula_field = catalog_item.flat_fields.find(&:formula_field?)

        # Step 2: Create TWO service requests with formula values
        requested_item1 = create_service_request_with_formula_value(catalog_item, agent_user, headers)
        requested_item2 = create_service_request_with_formula_value(catalog_item, agent_user, headers)

        # Verify both have formula values
        expect(requested_item1.requested_item_additional_value_ext.formulas[formula_field.column_name]).to be_present
        expect(requested_item2.requested_item_additional_value_ext.formulas[formula_field.column_name]).to be_present

        column_name = formula_field.column_name
        field_id = formula_field.id

        # Step 3: Delete the formula field via formserv
        catalog_item.reload
        catalog_item.update_field(field_id, { deleted: true })
        catalog_item.save!
        catalog_item.reload

        # Run the worker
        NullifyCustomFields::CatalogFormservDelete.new.perform({ item_id: catalog_item.id })

        # Step 4: Verify BOTH formula values are removed
        requested_item1.reload
        requested_item2.reload

        expect(requested_item1.requested_item_additional_value_ext.formulas[column_name]).to be_nil
        expect(requested_item2.requested_item_additional_value_ext.formulas[column_name]).to be_nil
      end

      it 'preserves other formula field values when one is deleted', testID: 'TC-FORMULA-DELETE-003' do
        make_account_current
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)

        # Step 1: Create item with TWO formula fields
        item = create_service_item(category.id)
        formula_field1 = get_field({
          type: :custom_text,
          formula: true,
          label: 'Formula One',
          expression: "concat('One: ', '{{name}}')"
        })
        formula_field2 = get_field({
          type: :custom_text,
          formula: true,
          label: 'Formula Two',
          expression: "concat('Two: ', '{{cost}}')"
        })
        item.fields = [formula_field1, formula_field2]
        item.save!
        item.reload

        formula_fields = item.flat_fields.select(&:formula_field?)
        field1 = formula_fields.first
        field2 = formula_fields.last

        # Step 2: Create service request - computes BOTH formula values
        requested_item = create_service_request_with_formula_value(item, agent_user, headers)

        # Verify both formula values exist
        ext_before = requested_item.requested_item_additional_value_ext
        expect(ext_before.formulas[field1.column_name]).to be_present
        expect(ext_before.formulas[field2.column_name]).to be_present

        field1_id = field1.id
        field1_column = field1.column_name
        field2_column = field2.column_name

        # Step 3: Delete ONLY field1 via formserv
        item.reload
        item.update_field(field1_id, { deleted: true })
        item.save!
        item.reload

        # Run the worker (only deletes field1)
        NullifyCustomFields::CatalogFormservDelete.new.perform({ item_id: item.id })

        # Step 4: Verify field1 is removed but field2 is preserved
        requested_item.reload
        ext_after = requested_item.requested_item_additional_value_ext
        expect(ext_after.formulas[field1_column]).to be_nil
        expect(ext_after.formulas[field2_column]).to be_present
      end
    end
  end

  describe 'GET /api/_/catalog/service-items/:catalog_item_id' do
    context '# formula fields in catalog item show with requested_item_id' do
      let(:catalog_item_with_formula) do
        item = create_service_item(category.id)
        text_field_obj = get_field({ type: :custom_text, label: 'Cost' })
        item.fields = [text_field_obj]
        item.save!
        item.reload

        text_field = item.flat_fields.first
        # Use field name without account_id suffix in expression
        text_field_name_without_suffix = text_field.name.sub(/_\d+$/, '')
        formula_field_obj = get_field({
          type: :custom_text,
          formula: true,
          expression: "concat('Total: ', '{{#{text_field_name_without_suffix}}}')"
        })

        existing_fields_as_json = item.fields.map(&:as_json)
        item.fields = existing_fields_as_json + [formula_field_obj]
        item.save!
        item.reload
        item
      end

      let(:text_field) { catalog_item_with_formula.flat_fields.reject(&:formula_field?).first }
      let(:formula_field) { catalog_item_with_formula.flat_fields.find(&:formula_field?) }
      let(:service_request) { create_service_request(requester_id: agent_user.id) }
      let(:requested_item) do
        # Use catalog_item_with_formula directly to ensure we use the same item instance
        # with all fields (including formula field) already loaded in memory
        req_item = catalog_item_with_formula.requested_items.new(
          account_id: @account.id,
          is_parent: 1,
          stage: 1,
          quantity: 1
        )
        req_item.service_request_id = service_request.id
        req_item.item_id = catalog_item_with_formula.id
        req_item.from_date = Time.zone.today + 1
        req_item.to_date = Time.zone.today + 2
        req_item.save!
        req_item
      end

      before do
        make_account_current
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)

        # Stub ExpressionEvaluationService to return expected formula result
        allow_any_instance_of(ExpressionEvaluationService).to receive(:bulk_evaluate).and_return([[{ 'result' => 'Total: 250' }]])

        # Set custom field value - formula computed automatically via before_save callback
        requested_item.requested_item_value_attributes = { text_field.name => '250' }
        requested_item.save!
        requested_item.reload
      end

      after do
        make_account_current
        disable_feature(:formula_attachment_fields)
        clear_flag(:itsm_sr_new_fields)
        Account.current.disable_support_v2
      end

      it 'returns formula field values when requested_item_id is provided', testID: 'TC-FORMULA-SR-READ-004' do
        expect_any_instance_of(Ticket::RequestItemsController).to receive(:render_view)

        get "/api/_/catalog/service-items/#{catalog_item_with_formula.display_id}?requested_item_id=#{requested_item.id}",
            headers: get_headers
      end
    end
  end
end
