# frozen_string_literal: true

require 'spec_helper'
describe Support::V2::RequestedItemsController do

  include TicketHelper
  include RolesHelper
  include Itil::RequesterGroupHelper
  include GroupHelper
  include MobileHelper
  include APIAuthHelper
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper
  include Catalog::ItemHelper
  include Itil::ApprovalHelper
  include AttachmentHelper

  setup :activate_authlogic

  before_all do
    @account.features.service_catalog.create
    @category = create_service_category
    @package = create_service_item_with_additional_items(@category.id)
    @item = create_service_item(@category.id)
    @error_keys = ['error']
    @edit_keys = %w[requested_item catalog_item]
    @user = create_dummy_customer
  end

  before(:each) do
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  describe '#edit' do
    it 'should render editable fields' do
      log_in(create_dummy_customer)
      @category = create_service_category
      new_service_item = create_service_item_with_all_custom_fields(@category.id)
      service_request = create_service_request
      requested_item = requested_item_value(new_service_item, service_request)
      create_service_request_approval(approvable: service_request, member_id: 1, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      get :edit, params: { ticket_id: service_request.id, id: requested_item.id }, format: :json
      expect(response).to have_http_status(:ok)
      expect(parse_json(response).keys).to match_array(@edit_keys)
    end

    it 'should render editable fields with translation' do
      allow(MultiLingual::TranslationService).to receive(:should_translate?).and_return(true)
      log_in(create_dummy_customer)
      @category = create_service_category
      new_service_item = create_service_item_with_all_custom_fields(@category.id)
      service_request = create_service_request
      requested_item = requested_item_value(new_service_item, service_request)
      create_service_request_approval(approvable: service_request, member_id: 1, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      get :edit, params: { ticket_id: service_request.id, id: requested_item.id }, format: :json
      expect(response).to have_http_status(:ok)
      expect(parse_json(response).keys).to match_array(@edit_keys)
    end
  end

  describe '#update' do
    it 'should update an requested_item with multiselect_custom_fields' do
      log_in(create_dummy_customer)
      @category = create_service_category
      new_service_item = create_service_item_with_multiselect_dropdown_field(@category.id)
      c_fields_hash = frame_cf_params(new_service_item)
      service_request = create_service_request
      requested_item = requested_item_value(new_service_item, service_request)
      create_service_request_approval(approvable: service_request, member_id: 1, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      put :update, params: { ticket_id: service_request.id, id: requested_item.id, requested_item: { custom_fields: c_fields_hash } }, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'should update an requested_item with number_field' do
      log_in(create_dummy_customer)
      @category = create_service_category
      new_service_item = create_service_item_with_custom_number_field(@category.id, { label: :number })
      service_request = create_service_request
      requested_item = requested_item_value(new_service_item, service_request)
      params = { custom_fields: { number: '922337203' } }
      put :update, params: { ticket_id: service_request.id, id: requested_item.id, requested_item: params }, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'should not update an requested_item with dependent missing fields' do
      log_in(create_dummy_customer)
      @category = create_service_category
      new_service_item = create_service_item_with_custom_nested_fields(@category.id)
      c_fields_hash = frame_cf_params(new_service_item)
      service_request = create_service_request
      requested_item = requested_item_value(new_service_item, service_request)
      params = { custom_fields: c_fields_hash }
      put :update, params: { ticket_id: service_request.id, id: requested_item.id, requested_item: params }, format: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'should update an requested_item with date_time field' do
      log_in(create_dummy_customer)
      @category = create_service_category
      new_service_item = create_service_item_with_custom_date_time_field(@category.id)
      service_request = create_service_request
      requested_item = requested_item_value(new_service_item, service_request)
      filed_name = new_service_item.fields.first.api_name
      params = { custom_fields: {"#{filed_name}_date": '2022-12-16', "#{filed_name}_time": '08:30:00'} }
      put :update, params: { ticket_id: service_request.id, id: requested_item.id, requested_item: params }, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'should update an requested_item with date_only field' do
      log_in(create_dummy_customer)
      @category = create_service_category
      new_service_item = create_service_item_with_custom_date_time_field(@category.id)
      service_request = create_service_request
      requested_item = requested_item_value(new_service_item, service_request)
      field_name = new_service_item.fields.first.api_name
      params = { custom_fields: {"#{field_name}_date": '2022-12-16'} }
      put :update, params: { ticket_id: service_request.id, id: requested_item.id, requested_item: params }, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'should update an requested_item with no date information in date_only field' do
      log_in(create_dummy_customer)
      @category = create_service_category
      new_service_item = create_service_item_with_custom_date_time_field(@category.id)
      service_request = create_service_request
      requested_item = requested_item_value(new_service_item, service_request)
      field_name = new_service_item.fields.first.api_name
      params = { custom_fields: {"#{field_name}_date": ''} }
      put :update, params: { ticket_id: service_request.id, id: requested_item.id, requested_item: params }, format: :json
      expect(response).to have_http_status(:ok)
    end

    it 'should not update an requested_item with missing section fields' do
      log_in(create_dummy_customer)
      @category = create_service_category
      new_service_item = create_service_item_with_one_dynamic_section(@category.id)
      c_fields_hash = frame_cf_params(new_service_item)
      service_request = create_service_request
      requested_item = requested_item_value(new_service_item, service_request)
      params = { custom_fields: c_fields_hash }
      put :update,  params: { ticket_id: service_request.id, id: requested_item.id, requested_item: params }, format: :json
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'renders payload with error key when RequestedItemValidation fails with non-custom_validation error (e.g. invalid quantity)' do
      log_in(create_dummy_customer)
      new_service_item = create_service_item_with_custom_number_field(@category.id, { label: :number })
      service_request = create_service_request
      requested_item = requested_item_value(new_service_item, service_request)
      create_service_request_approval(approvable: service_request, member_id: 1, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
      params = { quantity: -1, custom_fields: { number: '1' } }

      put :update, params: { ticket_id: service_request.id, id: requested_item.id, requested_item: params }, format: :json

      expect(response).to have_http_status(:unprocessable_entity)
      expect(parse_json(response)).to have_key('error')
      expect(parse_json(response)).not_to have_key('description')
    end

    describe 'validate_params error rendering' do
      context 'when errors contain only custom_validation errors' do
        it 'renders via render_validation_errors with description and errors payload' do
          log_in(create_dummy_customer)
          new_service_item = create_service_item_with_custom_number_field(@category.id, { label: :number })
          service_request = create_service_request
          requested_item = requested_item_value(new_service_item, service_request)
          create_service_request_approval(approvable: service_request, member_id: 1, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])

          errors = ActiveModel::Errors.new(OpenStruct.new)
          errors.add(:cf_quantity, :custom_validation, message: 'Quantity must be greater than 5')
          validator_double = instance_double(
            RequestedItemValidation,
            valid?: false,
            errors: errors,
            error_options: {},
            field_param_name: { new_service_item.display_id => {} }
          )
          allow(RequestedItemValidation).to receive(:new).and_return(validator_double)

          put :update, params: { ticket_id: service_request.id, id: requested_item.id, requested_item: { custom_fields: { number: '10' } } }, format: :json

          expect(response).to have_http_status(:unprocessable_entity)
          expect(parse_json(response)['description']).to eq(ErrorConstants::ERROR_MESSAGES[:validation_failure])
          expect(parse_json(response)).to have_key('errors')
          expect(parse_json(response)['errors']).to be_an(Array)
        end
      end

      context 'when errors contain any non-custom_validation error' do
        it 'renders via render_response with error key only' do
          log_in(create_dummy_customer)
          new_service_item = create_service_item_with_custom_number_field(@category.id, { label: :number })
          service_request = create_service_request
          requested_item = requested_item_value(new_service_item, service_request)
          create_service_request_approval(approvable: service_request, member_id: 1, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])

          errors = ActiveModel::Errors.new(OpenStruct.new)
          errors.add(:quantity, :custom_numericality, message: 'must be greater than 0')
          validator_double = instance_double(
            RequestedItemValidation,
            valid?: false,
            errors: errors,
            error_options: { quantity: 'must be greater than 0' },
            field_param_name: { new_service_item.display_id => {} }
          )
          allow(RequestedItemValidation).to receive(:new).and_return(validator_double)

          put :update, params: { ticket_id: service_request.id, id: requested_item.id, requested_item: { custom_fields: { number: '10' } } }, format: :json

          expect(response).to have_http_status(:unprocessable_entity)
          expect(parse_json(response)).to have_key('error')
          expect(parse_json(response)).not_to have_key('description')
        end
      end
    end

    describe '#only_custom_validation_errors?' do
      it 'returns false when errors are empty' do
        errors = ActiveModel::Errors.new(OpenStruct.new)
        expect(controller.send(:only_custom_validation_errors?, errors)).to be false
      end

      it 'returns true when all errors have type custom_validation' do
        errors = ActiveModel::Errors.new(OpenStruct.new)
        errors.add(:cf_quantity, :custom_validation, message: 'Invalid')
        expect(controller.send(:only_custom_validation_errors?, errors)).to be true
      end

      it 'returns false when any error is not custom_validation' do
        errors = ActiveModel::Errors.new(OpenStruct.new)
        errors.add(:cf_quantity, :custom_validation, message: 'Invalid')
        errors.add(:quantity, :custom_numericality, message: 'must be greater than 0')
        expect(controller.send(:only_custom_validation_errors?, errors)).to be false
      end
    end

    describe '#render_validation_errors' do
      it 'formats errors via ErrorHelper and renders with unprocessable_entity status' do
        errors = ActiveModel::Errors.new(OpenStruct.new)
        errors.add(:quantity, :invalid_value)
        error_options = {}

        expect(controller).to receive(:render_response).with(
          payload: hash_including(
            description: ErrorConstants::ERROR_MESSAGES[:validation_failure],
            errors: be_an(Array)
          ),
          status: :unprocessable_entity
        )
        controller.send(:render_validation_errors, errors, error_options)
      end
    end

    it 'should update an requested_item with attachments only - no custom fields' do
      allow_any_instance_of(Account).to receive(:itsm_sr_item_attachment?).and_return(true)
      log_in(create_dummy_customer)
      @category = create_service_category
      new_service_item = create_service_item(@category.id, { attachment_visibility: true })
      service_request = create_service_request
      requested_item = requested_item_value(new_service_item, service_request)
      attachment = build_attachment
      put :update, params: { ticket_id: service_request.id, id: requested_item.id, attachments: { new_service_item.display_id => attachment.id.to_s } }, format: :json
      expect(response).to have_http_status(:ok)
    end

    describe '#sr_attachment_params (private)' do
      it 'returns [] when attachments are blank' do
        item = double('CatalogItem', display_id: 133)
        controller.instance_variable_set(:@item, item)
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({ attachments: { '133' => '' } }))
        expect(controller.send(:sr_attachment_params)).to eq([])
      end

      it 'parses comma-separated attachments into integers' do
        item = double('CatalogItem', display_id: 133)
        controller.instance_variable_set(:@item, item)
        allow(controller).to receive(:params).and_return(ActionController::Parameters.new({ attachments: { '133' => '1,2,03' } }))
        expect(controller.send(:sr_attachment_params)).to eq([1, 2, 3])
      end
    end

    describe '#process_request_params (private) - formula field handling' do
      it 'calls FormService::Formula::FieldHandler for formula computation (lines 161-162)' do
        log_in(create_dummy_customer)
        catalog_item = create_service_item(@category.id)

        # Add a formula field to the catalog item
        formula_field_hash = get_field(type: :custom_text)
        formula_field_hash['field_options'] = { formula: 'true', expr: '#{name}' }
        catalog_item.fields = [formula_field_hash]
        catalog_item.save!

        # Set up controller instance variables as process_request_params expects
        controller.instance_variable_set(:@item, catalog_item)

        # process_request_params reads custom_fields from params[cname] and uses @field_param_name
        # to map api_name keys to internal field names
        text_field = catalog_item.flat_fields.first
        field_param_name = { text_field.api_name => text_field.name }
        controller.instance_variable_set(:@field_param_name, field_param_name)

        # Set up @requested_item to return existing custom_fields_hash
        requested_item = double('RequestedItem', custom_fields_hash: {})
        controller.instance_variable_set(:@requested_item, requested_item)

        # Set up params as the controller expects: params['requested_item'][:custom_fields]
        allow(controller).to receive(:params).and_return(
          ActionController::Parameters.new({
            'requested_item' => {
              'custom_fields' => { text_field.api_name => 'Test Value' }
            }
          })
        )

        # Mock the adapter and field handler
        adapter = instance_double(FormService::Formula::Adapters::CatalogItemAdapter)
        allow(FormService::Formula::Adapters::CatalogItemAdapter).to receive(:new).with(catalog_item).and_return(adapter)
        allow(FormService::Formula::FieldHandler).to receive(:call)

        # Stub permit_hash and validate_lookup_field_params to avoid side effects
        allow(controller).to receive(:permit_hash).and_return({})
        allow(controller).to receive(:validate_lookup_field_params)

        # Call the private method (no arguments — it reads from controller state)
        controller.send(:process_request_params)

        # Verify formula computation lines 161-162 are executed
        expect(FormService::Formula::Adapters::CatalogItemAdapter).to have_received(:new).with(catalog_item)
        expect(FormService::Formula::FieldHandler).to have_received(:call).with(
          adapter: adapter,
          attributes: hash_including(text_field.name => 'Test Value')
        )
      end

      it 'enqueues formula sync retry when ExpressionEvaluationService returns 429 rate limit' do
        allow_any_instance_of(Account).to receive(:features_included?).and_call_original
        allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
        allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
        log_in(create_dummy_customer)
        category = create_service_category
        new_service_item = create_service_item(category.id, name: 'Formula Rate Limit Item', cost: 50.0)
        formula_field_hash = get_field(type: :custom_text, formula: true, expression: "concat({{name}}, ' - Computed')", label: 'Formula Text')
        new_service_item.fields = (new_service_item.fields.as_json || []) + [formula_field_hash]
        new_service_item.save!
        new_service_item.reload
        service_request = create_service_request
        requested_item = requested_item_value(new_service_item, service_request)
        text_field = new_service_item.flat_fields.first
        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          {
            success: false,
            errors: [{ 'code' => 'rate_limit', 'message' => 'Rate limit exceeded' }],
            retry_after_seconds: 30
          }
        )
        allow(SidekiqWorker).to receive(:enqueue_at)
        put :update, params: {
          ticket_id: service_request.id, id: requested_item.id,
          requested_item: { custom_fields: { text_field.api_name => 'Updated Value' } }
        }, format: :json
        expect(response).to have_http_status(:ok)
        expect(SidekiqWorker).to have_received(:enqueue_at).with(
          anything,
          Catalog::RequestedItemFormulaSyncWorker,
          hash_including(:requested_item_id, :account_id)
        )
      end

      it 'updates requested item without error when FieldHandler.call returns nil' do
        allow(FormService::Formula::FieldHandler).to receive(:call).and_return(nil)
        allow(SidekiqWorker).to receive(:enqueue_at)
        log_in(create_dummy_customer)
        category = create_service_category
        new_service_item = create_service_item(category.id)
        service_request = create_service_request
        requested_item = requested_item_value(new_service_item, service_request)
        text_field = new_service_item.flat_fields.first
        put :update, params: {
          ticket_id: service_request.id, id: requested_item.id,
          requested_item: { custom_fields: { text_field.api_name => 'Updated Value' } }
        }, format: :json
        expect(response).to have_http_status(:ok)
        expect(SidekiqWorker).not_to have_received(:enqueue_at).with(
          anything,
          Catalog::RequestedItemFormulaSyncWorker,
          anything
        )
      end
    end
  end

  it('update a loaned requested item') do
    log_in(create_dummy_customer)
    new_service_item = create_service_item_with_custom_date_time_field(@category.id)
    new_service_item.item_type = Catalog::ItemConstants::ITEM_TYPE[:loaner]
    new_service_item.save
    service_request = create_service_request
    requested_item = requested_item_value(new_service_item, service_request)
    requested_item.item_type = Catalog::ItemConstants::ITEM_TYPE[:loaner]
    requested_item.save
    create_service_request_approval(approvable: service_request, member_id: 1, status: Itil::Approval::APPROVAL_KEYS_BY_TOKEN[:rejected])
    create_location({name: 'India'})
    location_id = @account.cmdb_locations.first.id
    field_name = new_service_item.fields.first.api_name
    params = { from_date: Time.zone.today + 1, to_date: Time.zone.today + 2, location_id: location_id, custom_fields: { "#{field_name}_date": Time.zone.today } }
    put :update, params: { ticket_id: service_request.id, id: requested_item.id, requested_item: params }, format: :json
    expect(response).to have_http_status(:ok)
    expect(parsed_response['ticket_id']).to eq(service_request.id.to_s)
    expect(parsed_response['item']['id']).to eq(new_service_item.id)
    expect(parsed_response['item']['item_type']['id']).to eq(Catalog::ItemConstants::ITEM_TYPE[:loaner])
    expect(Date.parse(parsed_response['custom_fields'][field_name])).to eq(Time.zone.today)
    expect(Date.parse(parsed_response['from_date'])).to eq(Time.zone.today + 1)
    expect(Date.parse(parsed_response['to_date'])).to eq(Time.zone.today + 2)
  end
end
