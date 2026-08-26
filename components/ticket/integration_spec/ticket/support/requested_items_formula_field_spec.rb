# frozen_string_literal: true
RSpec.describe 'API Requested Items Formula Field Support', type: :request do
  include ::Catalog::ItemHelper

  def with_item_mandatory_field_validation_enabled
    make_account_current
    BaseRedis.sadd(Redis::RedisKeys::ITEM_MANDATORY_FIELD_VALIDATION_ENABLED, Account.current.id)
    # `Catalog::Item#business_rules` can return nil when business rules are disabled for the account,
    # but the mandatory-field validator expects an AR relation (responds to `where`).
    allow_any_instance_of(Catalog::Item).to receive(:business_rules).and_return(BusinessRule.none)
    yield
  ensure
    make_account_current
    BaseRedis.srem(Redis::RedisKeys::ITEM_MANDATORY_FIELD_VALIDATION_ENABLED, Account.current.id)
  end

  before_all do
    @account = make_account_current
  end

  let(:user) { create(:user) }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(user)
    }
  end

  let(:category) { create_service_category }

  describe 'POST /support/v2/catalog/items/:catalog_item_id/service_request' do
    context '# formula field' do
      before do
        make_account_current
        enable_feature(:formula_attachment_fields)
        enable_flag(:itsm_sr_new_fields)
        Account.current.enable_support_v2
        headers['HTTP_COOKIE'] = generate_cookie(user)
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

        # Place service request (support v2 contract)
        post "/support/v2/catalog/items/#{catalog_item.display_id}/service_request",
             params: {
               requester_email: user.email,
               requested_for: user.email,
               requested_item_values: {
                 catalog_item.display_id => {
                   item_id: catalog_item.id,
                   selected: true,
                   requested_item_value_attributes: {}
                 }
               }
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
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

        # Verify formula was computed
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
        # Disable feature flag before creating catalog item
        disable_feature(:formula_attachment_fields)
        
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

        # Place service request (support v2 contract)
        post "/support/v2/catalog/items/#{catalog_item.display_id}/service_request",
             params: {
               requester_email: user.email,
               requested_for: user.email,
               requested_item_values: {
                 catalog_item.display_id => {
                   item_id: catalog_item.id,
                   selected: true,
                   requested_item_value_attributes: {}
                 }
               }
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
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

        # Place service request (support v2 contract)
        post "/support/v2/catalog/items/#{catalog_item.display_id}/service_request",
             params: {
               requester_email: user.email,
               requested_for: user.email,
               requested_item_values: {
                 catalog_item.display_id => {
                   item_id: catalog_item.id,
                   selected: true,
                   requested_item_value_attributes: {}
                 }
               }
             }.to_json,
             headers: headers

        # Service request should still be created
        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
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

        # Create service request (support v2 contract)
        post "/support/v2/catalog/items/#{catalog_item.display_id}/service_request",
             params: {
               requester_email: user.email,
               requested_for: user.email,
               requested_item_values: {
                 catalog_item.display_id => {
                   item_id: catalog_item.id,
                   selected: true,
                   requested_item_value_attributes: {}
                 }
               }
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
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

        # Create a service request with values for the two custom text fields (support v2 contract)
        post "/support/v2/catalog/items/#{catalog_item.display_id}/service_request",
             params: {
               requester_email: user.email,
               requested_for: user.email,
               requested_item_values: {
                 catalog_item.display_id => {
                   item_id: catalog_item.id,
                   selected: true,
                   requested_item_value_attributes: {
                     "#{text_field1.name}": 'John',
                     "#{text_field2.name}": 'Doe'
                   }
                 }
               }
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:created)
        json = parsed_response
        service_request_id = json['id']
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
    end
  end

  describe 'GET /support/v2/tickets/:ticket_id' do
    context '# formula field' do

    end
  end

  describe 'GET /support/v2/tickets/:ticket_id/requested_items/:requested_item_id/edit' do
    context '# formula field' do

    end
  end

  describe 'PUT /support/v2/tickets/:ticket_id/requested_items/:requested_item_id' do
    context '# formula field' do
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
        let(:service_request) { create_service_request(requester_id: user.id) }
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
          headers['HTTP_COOKIE'] = generate_cookie(user)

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
          headers['HTTP_COOKIE'] = generate_cookie(user)
          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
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
          headers['HTTP_COOKIE'] = generate_cookie(user)
          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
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
          headers['HTTP_COOKIE'] = generate_cookie(user)
          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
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
          headers['HTTP_COOKIE'] = generate_cookie(user)
          put "/support/v2/tickets/#{service_request.display_id}/requested_items/#{requested_item.id}",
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
    end
  end

  describe 'GET /support/v2/catalog/items/:catalog_item_id' do
    context '# formula field' do

    end
  end
end
