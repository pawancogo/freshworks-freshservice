# frozen_string_literal: true

require 'integration_spec_helper'

RSpec.describe 'Place request - custom field validation', type: :request do
  include ::Catalog::ItemHelper
  include ::BusinessRuleHelper
  include WorkspaceTestHelper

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
  let(:visibility) { ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }
  let(:category) { create_service_category(nil, account_id: ::Account.current.id) }

  def get_service_catalog_reference_form(workspace)
    ref_form = workspace.service_catalog_reference_form
    ref_form ||= workspace.build_service_catalog_reference_form(name: "sc_ref_#{workspace.display_id}", active: true)
    ref_form.save! if ref_form.new_record?
    ref_form
  end

  def create_workspace_with_reference_form_via_formserv
    workspace = create_workspace(name: "sc_ref_ws_#{@account.id}_#{SecureRandom.hex(4)}", primary: false)
    ref_form = workspace.build_service_catalog_reference_form(name: "sc_ref_#{workspace.display_id}", active: true)
    ref_form.save!
    [workspace, ref_form]
  end

  def create_catalog_item_br_for_item(item, field_names, state: BusinessRules::Constants::STATE[:active], action_data: nil, condition_data: nil, rule_data: nil)
    Account.current.features.business_rules.create unless Account.current.business_rules_enabled?
    resolved_rule_data = if rule_data
      rule_data
    else
      {
        condition_data: condition_data || { all: nil },
        action_data: action_data || { action: [{ name: Array(field_names), property: 'hide' }] }
      }
    end
    create_business_rule(
      name: "BR for item #{item.id}",
      module_type: BusinessRules::Constants::MODULE_TYPE[:service_request],
      user_type: BusinessRules::Constants::USER_TYPE[:agent],
      form_type: BusinessRules::Constants::FORM_TYPE[:new_form],
      item_id: item.id,
      state: state,
      rule_type: BusinessRules::Constants::RULE_TYPE[:client_side],
      rule_data: resolved_rule_data
    )
  end

  def create_catalog_item_br_hide_fields(item, field_names, state: BusinessRules::Constants::STATE[:active])
    create_catalog_item_br_for_item(item, field_names, state: state)
  end

  def br_validation_excludes_token(item, field_names)
    payload = {
      item.id.to_s => {
        'hidden' => Array(field_names).to_json,
        'disabled' => [].to_json
      }
    }
    JWT.encode(payload, '', 'HS256')
  end

  describe 'POST /api/_/catalog/service-items/:catalog_item_id/place-request' do
    context 'when custom validation is enabled' do
      before do
        make_account_current
        # Stabilize catalog item workspace + visible scope (fetch_accessible_workspace_ids) across random example order
        Workspace.primary_workspace.make_current if Workspace.primary_workspace
        enable_flag(:service_catalog_custom_validation)
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
      end

      after do
        make_account_current
        clear_flag(:service_catalog_custom_validation)
      end

      it 'accepts valid input and persists single-line text field value', testId: %w[61798822] do
        make_account_current
        # Catalog item with single-line text field and custom validation rule
        item = create_service_item(category.id, visibility: visibility)
        text_field = get_field(
          type: :custom_text,
          label: 'Single Line Text',
          name: "cf_text_#{@account.id}"
        )
        text_field[:field_options][:validation_constraint] = '{{cf_text}} != ""'
        text_field[:field_options][:validation_error_message] = 'Text is required'
        text_field[:field_options][:validation_type] = 'custom'
        item.fields = [text_field]
        item.save!
        item.reload

        text_field_obj = item.flat_fields.find { |f| f.label == 'Single Line Text' }
        expect(text_field_obj).to be_present
        valid_value = 'ValidValue'

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: { text_field_obj.api_name => valid_value }
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        service_request_id = json['service_request']['id']
        expect(service_request_id).to be_present

        make_account_current
        ticket = Account.current.tickets.find_by(display_id: service_request_id)
        expect(ticket).to be_present
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item).to be_present

        # Verify the submitted value is saved correctly in the backend
        custom_values = requested_item.custom_field_values
        expect(custom_values[text_field_obj.name]).to eq(valid_value)
      end

      it 'blocks submission and returns validation error for invalid input', testId: %w[61798823] do
        make_account_current
        # Catalog item with single-line text field: minimum 5 characters (custom validation with regexMatch placeholder)
        item = create_service_item(category.id, visibility: visibility)
        text_field = get_field(
          type: :custom_text,
          label: 'Single Line Text',
          name: "cf_text_#{@account.id}"
        )
        text_field[:field_options][:validation_constraint] = "regexMatch({{current_field}}, '^.{5,}$')"
        text_field[:field_options][:validation_error_message] = 'Enter a valid text'
        text_field[:field_options][:validation_type] = 'custom'
        item.fields = [text_field]
        item.save!
        item.reload

        text_field_obj = item.flat_fields.find { |f| f.label == 'Single Line Text' }
        expect(text_field_obj).to be_present
        invalid_value = '123'  # fewer than 5 characters

        # Stub ExpressionEvaluationService so validation fails for invalid input (FakeFormserv always returns true for boolean)
        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: { text_field_obj.api_name => invalid_value }
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid text')
      end

      context 'regex validation' do
        it 'accepts valid number input with regex validation and persists value', testId: %w[61798824] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        number_field = get_field(type: :custom_big_number, label: 'Number Field', name: "cf_number_#{@account.id}")
        number_field[:field_options][:validation_constraint] = '^\\d+$'
        number_field[:field_options][:validation_error_message] = 'Enter a valid number'
        number_field[:field_options][:validation_type] = 'regex'
        item.fields = [number_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Number Field' }
        valid_value = 50

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => valid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq(valid_value)
      end

        it 'blocks submission for invalid number input with regex validation', testId: %w[61798825] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        number_field = get_field(type: :custom_big_number, label: 'Number Field', name: "cf_number_#{@account.id}")
        number_field[:field_options][:validation_constraint] = '^\\d+$'
        number_field[:field_options][:validation_error_message] = 'Enter a valid number'
        number_field[:field_options][:validation_type] = 'regex'
        item.fields = [number_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Number Field' }
        invalid_value = -1  # does not match ^\d+$

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => invalid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid number')
      end

        it 'accepts valid decimal input with regex validation and persists value', testId: %w[61798826] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        decimal_field = get_field(type: :custom_decimal, label: 'Decimal Field', name: "cf_decimal_#{@account.id}")
        decimal_field[:field_options][:validation_constraint] = '^\\d+(\\.\\d+)?$'
        decimal_field[:field_options][:validation_error_message] = 'Enter a valid decimal number'
        decimal_field[:field_options][:validation_type] = 'regex'
        item.fields = [decimal_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Decimal Field' }
        valid_value = 123.45

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => valid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq(valid_value)
      end

        it 'blocks submission for invalid decimal input with regex validation', testId: %w[61798827] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        decimal_field = get_field(type: :custom_decimal, label: 'Decimal Field', name: "cf_decimal_#{@account.id}")
        decimal_field[:field_options][:validation_constraint] = '^\\d+(\\.\\d+)?$'
        decimal_field[:field_options][:validation_error_message] = 'Enter a valid decimal number'
        decimal_field[:field_options][:validation_type] = 'regex'
        item.fields = [decimal_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Decimal Field' }
        invalid_value = -1.5  # does not match ^\d+(\.\d+)?$

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => invalid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid decimal number')
      end

        it 'accepts valid date input with regex validation and persists value', testId: %w[61798828] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        date_field = get_field(type: :custom_date_time, label: 'Date Field', name: "cf_date_#{@account.id}", date_only: true)
        date_field[:field_options][:validation_constraint] = '^\\d{4}-\\d{2}-\\d{2}$'
        date_field[:field_options][:validation_error_message] = 'Enter a valid date'
        date_field[:field_options][:validation_type] = 'regex'
        item.fields = [date_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Date Field' }
        valid_value = '2023-10-15'

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => valid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to be_present
      end

        it 'blocks submission for invalid date input with regex validation', testId: %w[61798829] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        date_field = get_field(type: :custom_date_time, label: 'Date Field', name: "cf_date_#{@account.id}", date_only: true)
        date_field[:field_options][:validation_constraint] = '^\\d{4}-\\d{2}-\\d{2}$'
        date_field[:field_options][:validation_error_message] = 'Enter a valid date'
        date_field[:field_options][:validation_type] = 'regex'
        item.fields = [date_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Date Field' }
        invalid_value = 'invalid-date'  # does not match ISO date pattern

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => invalid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid date')
      end

        it 'accepts valid URL input with regex validation and persists value', testId: %w[61798830] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        url_field = get_field(type: :custom_url, label: 'URL Field', name: "cf_url_#{@account.id}")
        url_field[:field_options][:validation_constraint] = '^https?://.+'
        url_field[:field_options][:validation_error_message] = 'Enter a valid URL'
        url_field[:field_options][:validation_type] = 'regex'
        item.fields = [url_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'URL Field' }
        valid_value = 'https://www.example.com'

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => valid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq(valid_value)
      end

        it 'blocks submission for invalid URL input with regex validation', testId: %w[61798831] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        url_field = get_field(type: :custom_url, label: 'URL Field', name: "cf_url_#{@account.id}")
        url_field[:field_options][:validation_constraint] = '^https?://.+'
        url_field[:field_options][:validation_error_message] = 'Enter a valid URL'
        url_field[:field_options][:validation_type] = 'regex'
        item.fields = [url_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'URL Field' }
        invalid_value = 'invalid-url'  # does not match ^https?://.+

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => invalid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid URL')
      end

        it 'accepts valid checkbox input with regex validation and persists value', testId: %w[61798832] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        checkbox_field = get_field(type: :custom_checkbox, label: 'Checkbox Field', name: "cf_checkbox_#{@account.id}")
        checkbox_field[:field_options][:validation_constraint] = '^true$'
        checkbox_field[:field_options][:validation_error_message] = 'Checkbox must be checked'
        checkbox_field[:field_options][:validation_type] = 'regex'
        item.fields = [checkbox_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Checkbox Field' }
        valid_value = true

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => valid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq(valid_value)
      end

        it 'blocks submission for invalid checkbox input with regex validation', testId: %w[61798833] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        checkbox_field = get_field(type: :custom_checkbox, label: 'Checkbox Field', name: "cf_checkbox_#{@account.id}")
        checkbox_field[:field_options][:validation_constraint] = '^true$'
        checkbox_field[:field_options][:validation_error_message] = 'Checkbox must be checked'
        checkbox_field[:field_options][:validation_type] = 'regex'
        item.fields = [checkbox_field]
        item.save!
        item.reload

        field_obj = item.flat_fields.find { |f| f.label == 'Checkbox Field' }
        invalid_value = false  # does not match ^true$

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => invalid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Checkbox must be checked')
      end
      end

      context 'custom validation' do
        it 'accepts valid number input with custom validation and persists value', testId: %w[61798858] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        number_field = get_field(type: :custom_big_number, label: 'Number Field', name: "cf_number_#{@account.id}")
        number_field[:field_options][:validation_constraint] = '{{cf_number}} >= 1 && {{cf_number}} <= 100'
        number_field[:field_options][:validation_error_message] = 'Number must be between 1 and 100'
        number_field[:field_options][:validation_type] = 'custom'
        item.fields = [number_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Number Field' }
        valid_value = 50

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => valid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq(valid_value)
      end

        it 'blocks submission for invalid number input with custom validation', testId: %w[61798859] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        number_field = get_field(type: :custom_big_number, label: 'Number Field', name: "cf_number_#{@account.id}")
        number_field[:field_options][:validation_constraint] = '{{cf_number}} >= 1 && {{cf_number}} <= 100'
        number_field[:field_options][:validation_error_message] = 'Enter a valid number'
        number_field[:field_options][:validation_type] = 'custom'
        item.fields = [number_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Number Field' }
        invalid_value = 150  # outside 1..100

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => invalid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid number')
      end

        it 'accepts valid decimal input with custom validation and persists value', testId: %w[61798856] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        decimal_field = get_field(type: :custom_decimal, label: 'Decimal Field', name: "cf_decimal_#{@account.id}")
        decimal_field[:field_options][:validation_constraint] = '{{cf_decimal}} > 0 && {{cf_decimal}} < 1000'
        decimal_field[:field_options][:validation_error_message] = 'Decimal value must be between 0 and 1000'
        decimal_field[:field_options][:validation_type] = 'custom'
        item.fields = [decimal_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Decimal Field' }
        valid_value = 123.45

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => valid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq(valid_value)
      end

        it 'blocks submission for invalid decimal input with custom validation', testId: %w[61798857] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        decimal_field = get_field(type: :custom_decimal, label: 'Decimal Field', name: "cf_decimal_#{@account.id}")
        decimal_field[:field_options][:validation_constraint] = '{{cf_decimal}} > 0 && {{cf_decimal}} < 1000'
        decimal_field[:field_options][:validation_error_message] = 'Enter a valid decimal number'
        decimal_field[:field_options][:validation_type] = 'custom'
        item.fields = [decimal_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Decimal Field' }
        invalid_value = 1500  # outside 0..1000

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => invalid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid decimal number')
      end

        it 'accepts valid date input with custom validation and persists value', testId: %w[61798852] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        date_field = get_field(type: :custom_date_time, label: 'Date Field', name: "cf_date_#{@account.id}", date_only: true)
        date_field[:field_options][:validation_constraint] = '{{cf_date}} != null'
        date_field[:field_options][:validation_error_message] = 'Date field is required'
        date_field[:field_options][:validation_type] = 'custom'
        item.fields = [date_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Date Field' }
        valid_value = '2023-10-15'

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => valid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to be_present
      end

        it 'blocks submission for invalid date input with custom validation', testId: %w[61798853] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        date_field = get_field(type: :custom_date_time, label: 'Date Field', name: "cf_date_#{@account.id}", date_only: true)
        date_field[:field_options][:validation_constraint] = '{{cf_date}} != null'
        date_field[:field_options][:validation_error_message] = 'Enter a valid date'
        date_field[:field_options][:validation_type] = 'custom'
        item.fields = [date_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Date Field' }
        invalid_value = 'invalid-date'

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => invalid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid date')
      end

        it 'accepts valid URL input with custom validation and persists value', testId: %w[61798854] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        url_field = get_field(type: :custom_url, label: 'URL Field', name: "cf_url_#{@account.id}")
        url_field[:field_options][:validation_constraint] = '{{current_field}} != "https://www.google.com"'
        url_field[:field_options][:validation_error_message] = 'URL field cannot be empty'
        url_field[:field_options][:validation_type] = 'custom'
        item.fields = [url_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'URL Field' }
        valid_value = 'https://www.example.com'

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => valid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq(valid_value)
      end

        it 'blocks submission for invalid URL input with custom validation', testId: %w[61798855] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        url_field = get_field(type: :custom_url, label: 'URL Field', name: "cf_url_#{@account.id}")
        url_field[:field_options][:validation_constraint] = '{{current_field}} != ""'
        url_field[:field_options][:validation_error_message] = 'Enter a valid URL'
        url_field[:field_options][:validation_type] = 'custom'
        item.fields = [url_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'URL Field' }
        invalid_value = 'invalid-url'

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => invalid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid URL')
      end

        it 'accepts valid checkbox input with custom validation and persists value', testId: %w[61798860] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        checkbox_field = get_field(type: :custom_checkbox, label: 'Checkbox Field', name: "cf_checkbox_#{@account.id}")
        checkbox_field[:field_options][:validation_constraint] = '{{cf_checkbox}} == true'
        checkbox_field[:field_options][:validation_error_message] = 'Checkbox must be checked'
        checkbox_field[:field_options][:validation_type] = 'custom'
        item.fields = [checkbox_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Checkbox Field' }
        valid_value = true

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => valid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq(valid_value)
      end

        it 'blocks submission for invalid checkbox input with custom validation', testId: %w[61798861] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        checkbox_field = get_field(type: :custom_checkbox, label: 'Checkbox Field', name: "cf_checkbox_#{@account.id}")
        checkbox_field[:field_options][:validation_constraint] = '{{cf_checkbox}} == true'
        checkbox_field[:field_options][:validation_error_message] = 'Checkbox must be checked'
        checkbox_field[:field_options][:validation_type] = 'custom'
        item.fields = [checkbox_field]
        item.save!
        item.reload

        field_obj = item.flat_fields.find { |f| f.label == 'Checkbox Field' }
        invalid_value = false  # unchecked when required to be checked

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => invalid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Checkbox must be checked')
      end
      end

      it 'accepts valid email (custom_text with email regex)', testId: %w[61798846] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        email_field = get_field(type: :custom_text, label: 'Email Field', name: "cf_email_#{@account.id}")
        email_field[:field_options][:validation_constraint] = "regexMatch({{cf_email}}, '^[^@]+@[^@]+\\.[^@]+$')"
        email_field[:field_options][:validation_error_message] = 'Enter a valid email ID'
        email_field[:field_options][:validation_type] = 'custom'
        item.fields = [email_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Email Field' }
        valid_value = 'user@example.com'

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => valid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq(valid_value)
      end

      it 'blocks submission for invalid email (custom_text with email regex)', testId: %w[61798847] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        email_field = get_field(type: :custom_text, label: 'Email Field', name: "cf_email_#{@account.id}")
        email_field[:field_options][:validation_constraint] = "regexMatch({{cf_email}}, '^[^@]+@[^@]+\\.[^@]+$')"
        email_field[:field_options][:validation_error_message] = 'Enter a valid email ID'
        email_field[:field_options][:validation_type] = 'custom'
        item.fields = [email_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Email Field' }
        invalid_value = 'invalidemail@'

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => invalid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid email ID')
      end

      it 'accepts valid phone number (custom_text with phone regex)', testId: %w[61798848] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        phone_field = get_field(type: :custom_text, label: 'Phone Field', name: "cf_phone_#{@account.id}")
        phone_field[:field_options][:validation_constraint] = "regexMatch({{cf_phone}}, '^\\d{10}$')"
        phone_field[:field_options][:validation_error_message] = 'Enter a valid phone number'
        phone_field[:field_options][:validation_type] = 'custom'
        item.fields = [phone_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Phone Field' }
        valid_value = '1234567890'

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => valid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq(valid_value)
      end

      it 'blocks submission for invalid phone number (custom_text with phone regex)', testId: %w[61798849] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        phone_field = get_field(type: :custom_text, label: 'Phone Field', name: "cf_phone_#{@account.id}")
        phone_field[:field_options][:validation_constraint] = "regexMatch({{cf_phone}}, '^\\d{10}$')"
        phone_field[:field_options][:validation_error_message] = 'Enter a valid phone number'
        phone_field[:field_options][:validation_type] = 'custom'
        item.fields = [phone_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Phone Field' }
        invalid_value = '12345'

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => invalid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid phone number')
      end

      it 'accepts valid postal code (custom_text with postal regex)', testId: %w[61798850] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        postal_field = get_field(type: :custom_text, label: 'Postal Code Field', name: "cf_postal_#{@account.id}")
        postal_field[:field_options][:validation_constraint] = "regexMatch({{cf_postal}}, '^\\d{5}(-\\d{4})?$')"
        postal_field[:field_options][:validation_error_message] = 'Enter a valid postal code'
        postal_field[:field_options][:validation_type] = 'custom'
        item.fields = [postal_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Postal Code Field' }
        valid_value = '12345'

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => valid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[field_obj.name]).to eq(valid_value)
      end

      it 'blocks submission for invalid postal code (custom_text with postal regex)', testId: %w[61798851] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        postal_field = get_field(type: :custom_text, label: 'Postal Code Field', name: "cf_postal_#{@account.id}")
        postal_field[:field_options][:validation_constraint] = "regexMatch({{cf_postal}}, '^\\d{5}(-\\d{4})?$')"
        postal_field[:field_options][:validation_error_message] = 'Enter a valid postal code'
        postal_field[:field_options][:validation_type] = 'custom'
        item.fields = [postal_field]
        item.save!
        item.reload
        field_obj = item.flat_fields.find { |f| f.label == 'Postal Code Field' }
        invalid_value = 'ABCDE'

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: { field_obj.api_name => invalid_value } }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid postal code')
      end

      it 'skips validation when a placeholder field is empty and allows submission', testId: %w[61798838] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        # Sum of both must be > 100; if placeholder is empty, validation is skipped (all_operands_present? false)
        main_f = get_field(type: :custom_big_number, label: 'Main Field', name: "cf_main_#{@account.id}")
        main_f[:field_options][:validation_constraint] = '{{cf_main}} + {{cf_placeholder}} > 100'
        main_f[:field_options][:validation_error_message] = 'Sum of main and placeholder must be greater than 100'
        main_f[:field_options][:validation_type] = 'custom'
        placeholder_f = get_field(type: :custom_big_number, label: 'Placeholder Field', name: "cf_placeholder_#{@account.id}", required: false)
        placeholder_f[:field_options][:validation_type] = nil
        item.fields = [main_f, placeholder_f]
        item.save!
        item.reload

        main_obj = item.flat_fields.find { |f| f.name.include?('cf_main') }

        # Main is 150 (above 100) but placeholder is empty → validation skipped, submission allowed
        custom_fields = {
          main_obj.api_name => 150
        }

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: custom_fields }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['errors']).to be_blank
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        requested_item = ticket.requested_catalog_items.first
        expect(requested_item.custom_field_values[main_obj.name]).to eq(150)
      end

      it 'accepts valid input in all field types and persists values', testId: %w[61798867] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        text_f = get_field(type: :custom_text, label: 'Text', name: "cf_text_#{@account.id}")
        text_f[:field_options][:validation_constraint] = '{{cf_text}} != ""'
        text_f[:field_options][:validation_error_message] = 'Required'
        text_f[:field_options][:validation_type] = 'custom'
        number_f = get_field(type: :custom_big_number, label: 'Number', name: "cf_number_#{@account.id}")
        number_f[:field_options][:validation_constraint] = '{{cf_number}} >= 1 && {{cf_number}} <= 100'
        number_f[:field_options][:validation_error_message] = 'Between 1 and 100'
        number_f[:field_options][:validation_type] = 'custom'
        decimal_f = get_field(type: :custom_decimal, label: 'Decimal', name: "cf_decimal_#{@account.id}")
        decimal_f[:field_options][:validation_constraint] = '{{cf_decimal}} > 0'
        decimal_f[:field_options][:validation_error_message] = 'Must be positive'
        decimal_f[:field_options][:validation_type] = 'custom'
        date_f = get_field(type: :custom_date_time, label: 'Date', name: "cf_date_#{@account.id}", date_only: true)
        date_f[:field_options][:validation_constraint] = '{{cf_date}} != null'
        date_f[:field_options][:validation_error_message] = 'Required'
        date_f[:field_options][:validation_type] = 'custom'
        url_f = get_field(type: :custom_url, label: 'URL', name: "cf_url_#{@account.id}")
        url_f[:field_options][:validation_constraint] = '{{current_field}} != ""'
        url_f[:field_options][:validation_error_message] = 'Required'
        url_f[:field_options][:validation_type] = 'custom'
        checkbox_f = get_field(type: :custom_checkbox, label: 'Checkbox', name: "cf_checkbox_#{@account.id}")
        checkbox_f[:field_options][:validation_constraint] = '{{cf_checkbox}} == true'
        checkbox_f[:field_options][:validation_error_message] = 'Must be checked'
        checkbox_f[:field_options][:validation_type] = 'custom'
        item.fields = [text_f, number_f, decimal_f, date_f, url_f, checkbox_f]
        item.save!
        item.reload

        text_obj = item.flat_fields.find { |f| f.label == 'Text' }
        number_obj = item.flat_fields.find { |f| f.label == 'Number' }
        decimal_obj = item.flat_fields.find { |f| f.label == 'Decimal' }
        date_obj = item.flat_fields.find { |f| f.label == 'Date' }
        url_obj = item.flat_fields.find { |f| f.label == 'URL' }
        checkbox_obj = item.flat_fields.find { |f| f.label == 'Checkbox' }

        custom_fields = {
          text_obj.api_name => 'ValidText',
          number_obj.api_name => 50,
          decimal_obj.api_name => 99.9,
          date_obj.api_name => '2023-10-15',
          url_obj.api_name => 'https://www.example.com',
          checkbox_obj.api_name => true
        }

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: custom_fields }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        make_account_current
        ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
        requested_item = ticket.requested_catalog_items.first
        values = requested_item.custom_field_values
        expect(values[text_obj.name]).to eq('ValidText')
        expect(values[number_obj.name]).to eq(50)
        expect(values[decimal_obj.name]).to eq(99.9)
        expect(values[date_obj.name]).to be_present
        expect(values[url_obj.name]).to eq('https://www.example.com')
        expect(values[checkbox_obj.name]).to eq(true)
      end

      it 'returns errors for all fields when all fail validation', testId: %w[61798868 61798836] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        text_f = get_field(type: :custom_text, label: 'Text', name: "cf_text_#{@account.id}")
        text_f[:field_options][:validation_constraint] = '{{cf_text}} != ""'
        text_f[:field_options][:validation_error_message] = 'Required'
        text_f[:field_options][:validation_type] = 'custom'
        number_f = get_field(type: :custom_big_number, label: 'Number', name: "cf_number_#{@account.id}")
        number_f[:field_options][:validation_constraint] = '{{cf_number}} >= 1 && {{cf_number}} <= 100'
        number_f[:field_options][:validation_error_message] = 'Enter a valid number'
        number_f[:field_options][:validation_type] = 'custom'
        decimal_f = get_field(type: :custom_decimal, label: 'Decimal', name: "cf_decimal_#{@account.id}")
        decimal_f[:field_options][:validation_constraint] = '{{cf_decimal}} > 0'
        decimal_f[:field_options][:validation_error_message] = 'Enter a valid decimal'
        decimal_f[:field_options][:validation_type] = 'custom'
        date_f = get_field(type: :custom_date_time, label: 'Date', name: "cf_date_#{@account.id}", date_only: true)
        date_f[:field_options][:validation_constraint] = '{{cf_date}} != null'
        date_f[:field_options][:validation_error_message] = 'Required'
        date_f[:field_options][:validation_type] = 'custom'
        url_f = get_field(type: :custom_url, label: 'URL', name: "cf_url_#{@account.id}")
        url_f[:field_options][:validation_constraint] = '{{current_field}} != ""'
        url_f[:field_options][:validation_error_message] = 'Required'
        url_f[:field_options][:validation_type] = 'custom'
        checkbox_f = get_field(type: :custom_checkbox, label: 'Checkbox', name: "cf_checkbox_#{@account.id}")
        checkbox_f[:field_options][:validation_constraint] = '{{cf_checkbox}} == true'
        checkbox_f[:field_options][:validation_error_message] = 'Must be checked'
        checkbox_f[:field_options][:validation_type] = 'custom'
        item.fields = [text_f, number_f, decimal_f, date_f, url_f, checkbox_f]
        item.save!
        item.reload

        text_obj = item.flat_fields.find { |f| f.label == 'Text' }
        number_obj = item.flat_fields.find { |f| f.label == 'Number' }
        decimal_obj = item.flat_fields.find { |f| f.label == 'Decimal' }
        date_obj = item.flat_fields.find { |f| f.label == 'Date' }
        url_obj = item.flat_fields.find { |f| f.label == 'URL' }
        checkbox_obj = item.flat_fields.find { |f| f.label == 'Checkbox' }

        all_six_api_names = [text_obj, number_obj, decimal_obj, date_obj, url_obj, checkbox_obj].map(&:api_name)

        # All six invalid; use non-blank values so all six validations run (none skipped for empty operand)
        custom_fields = {
          text_obj.api_name => 'x',
          number_obj.api_name => 150,
          decimal_obj.api_name => -1,
          date_obj.api_name => '2023-10-15',
          url_obj.api_name => 'x',
          checkbox_obj.api_name => false
        }

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [
            { 'result' => false },
            { 'result' => false },
            { 'result' => false },
            { 'result' => false },
            { 'result' => false },
            { 'result' => false }
          ]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: custom_fields }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present

        error_fields_returned = json['errors'].filter_map { |e| e['field'] }
        all_six_api_names.each do |api_name|
          expect(error_fields_returned).to include(api_name), "expected errors to include field #{api_name}; got #{error_fields_returned}"
        end
      end

      it 'returns errors only for the failed fields that fail validation', testId: %w[61798869] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        text_f = get_field(type: :custom_text, label: 'Text', name: "cf_text_#{@account.id}")
        text_f[:field_options][:validation_constraint] = '{{cf_text}} != ""'
        text_f[:field_options][:validation_error_message] = 'Required'
        text_f[:field_options][:validation_type] = 'custom'
        number_f = get_field(type: :custom_big_number, label: 'Number', name: "cf_number_#{@account.id}")
        number_f[:field_options][:validation_constraint] = '{{cf_number}} >= 1 && {{cf_number}} <= 100'
        number_f[:field_options][:validation_error_message] = 'Enter a valid number'
        number_f[:field_options][:validation_type] = 'custom'
        decimal_f = get_field(type: :custom_decimal, label: 'Decimal', name: "cf_decimal_#{@account.id}")
        decimal_f[:field_options][:validation_constraint] = '{{cf_decimal}} > 0'
        decimal_f[:field_options][:validation_error_message] = 'Enter a valid decimal'
        decimal_f[:field_options][:validation_type] = 'custom'
        date_f = get_field(type: :custom_date_time, label: 'Date', name: "cf_date_#{@account.id}", date_only: true)
        date_f[:field_options][:validation_constraint] = '{{cf_date}} != null'
        date_f[:field_options][:validation_error_message] = 'Required'
        date_f[:field_options][:validation_type] = 'custom'
        url_f = get_field(type: :custom_url, label: 'URL', name: "cf_url_#{@account.id}")
        url_f[:field_options][:validation_constraint] = '{{current_field}} != ""'
        url_f[:field_options][:validation_error_message] = 'Required'
        url_f[:field_options][:validation_type] = 'custom'
        checkbox_f = get_field(type: :custom_checkbox, label: 'Checkbox', name: "cf_checkbox_#{@account.id}")
        checkbox_f[:field_options][:validation_constraint] = '{{cf_checkbox}} == true'
        checkbox_f[:field_options][:validation_error_message] = 'Must be checked'
        checkbox_f[:field_options][:validation_type] = 'custom'
        item.fields = [text_f, number_f, decimal_f, date_f, url_f, checkbox_f]
        item.save!
        item.reload

        text_obj = item.flat_fields.find { |f| f.label == 'Text' }
        number_obj = item.flat_fields.find { |f| f.label == 'Number' }
        decimal_obj = item.flat_fields.find { |f| f.label == 'Decimal' }
        date_obj = item.flat_fields.find { |f| f.label == 'Date' }
        url_obj = item.flat_fields.find { |f| f.label == 'URL' }
        checkbox_obj = item.flat_fields.find { |f| f.label == 'Checkbox' }

        # Two fields invalid: number (150), decimal (-1)
        custom_fields = {
          text_obj.api_name => 'ValidText',
          number_obj.api_name => 150,
          decimal_obj.api_name => -1,
          date_obj.api_name => '2023-10-15',
          url_obj.api_name => 'https://www.example.com',
          checkbox_obj.api_name => true
        }

        # Order matches validation_fields: text, number, decimal, date, url, checkbox. Only number and decimal fail.
        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [
            { 'result' => true },
            { 'result' => false },
            { 'result' => false },
            { 'result' => true },
            { 'result' => true },
            { 'result' => true }
          ]
        )

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: { email: agent_user.email, custom_fields: custom_fields }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        error_fields_returned = json['errors'].filter_map { |e| e['field'] }
        expect(error_fields_returned.size).to eq(2)
        expect(error_fields_returned).to contain_exactly(number_obj.api_name, decimal_obj.api_name)
        error_messages = json['errors'].map { |e| e['message'] }
        expect(error_messages).to include('Enter a valid number')
        expect(error_messages).to include('Enter a valid decimal')
      end

      context ':bundle items:' do
        it 'accepts valid regex pattern input for bundle (parent + child)', testId: %w[61804367] do
          make_account_current
          parent_item = create_service_item(category.id, visibility: visibility)
          s1_text = get_field(type: :custom_text, label: 'Service1 Text', name: "cf_s1_#{@account.id}")
          s1_text[:field_options][:validation_constraint] = '^\\d{1,4}$'
          s1_text[:field_options][:validation_error_message] = 'Numbers up to 4 digits'
          s1_text[:field_options][:validation_type] = 'regex'
          parent_item.fields = [s1_text]
          parent_item.save!
          parent_item.reload

          child_item = create_service_item(category.id, visibility: visibility)
          s2_text = get_field(type: :custom_text, label: 'Service2 Text', name: "cf_s2_#{@account.id}")
          s2_text[:field_options][:validation_constraint] = '^\\d+\\.\\d+$'
          s2_text[:field_options][:validation_error_message] = 'Decimal numbers'
          s2_text[:field_options][:validation_type] = 'regex'
          child_item.fields = [s2_text]
          child_item.save!
          child_item.reload

          make_item_as_bundle_item(parent_item, child_item)
          parent_obj = parent_item.flat_fields.find { |f| f.label == 'Service1 Text' }
          child_obj = child_item.flat_fields.find { |f| f.label == 'Service2 Text' }

          allow(ExpressionEvaluationService).to receive(:call).and_return(
            success: true,
            results: [{ 'result' => true }, { 'result' => true }]
          )

          post "/api/_/catalog/service-items/#{parent_item.display_id}/place-request",
               params: {
                 email: agent_user.email,
                 custom_fields: { parent_obj.api_name => '1234' },
                 child_items: [
                   { service_item_id: child_item.display_id, quantity: 1, custom_fields: { child_obj.api_name => '678.90' } }
                 ]
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:ok)
          json = parsed_response
          expect(json['service_request']['id']).to be_present
          make_account_current
          ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
          expect(ticket.requested_catalog_items.count).to eq(2)
          parent_ri = ticket.requested_catalog_items.find_by(item_id: parent_item.id)
          child_ri = ticket.requested_catalog_items.find_by(item_id: child_item.id)
          expect(parent_ri.custom_field_values[parent_obj.name]).to eq('1234')
          expect(child_ri.custom_field_values[child_obj.name]).to eq('678.90')
        end

        it 'returns 400 when regex validation fails for bundle (parent + child)', testId: %w[61804368] do
          make_account_current
          parent_item = create_service_item(category.id, visibility: visibility)
          s1_text = get_field(type: :custom_text, label: 'Service1 Text', name: "cf_s1_#{@account.id}")
          s1_text[:field_options][:validation_constraint] = '^\\d{1,4}$'
          s1_text[:field_options][:validation_error_message] = 'Numbers up to 4 digits'
          s1_text[:field_options][:validation_type] = 'regex'
          parent_item.fields = [s1_text]
          parent_item.save!
          parent_item.reload

          child_item = create_service_item(category.id, visibility: visibility)
          s2_text = get_field(type: :custom_text, label: 'Service2 Text', name: "cf_s2_#{@account.id}")
          s2_text[:field_options][:validation_constraint] = '^\\d+\\.\\d+$'
          s2_text[:field_options][:validation_error_message] = 'Decimal numbers'
          s2_text[:field_options][:validation_type] = 'regex'
          child_item.fields = [s2_text]
          child_item.save!
          child_item.reload

          make_item_as_bundle_item(parent_item, child_item)
          parent_obj = parent_item.flat_fields.find { |f| f.label == 'Service1 Text' }
          child_obj = child_item.flat_fields.find { |f| f.label == 'Service2 Text' }

          allow(ExpressionEvaluationService).to receive(:call).and_return(
            success: true,
            results: [{ 'result' => false }, { 'result' => false }]
          )

          post "/api/_/catalog/service-items/#{parent_item.display_id}/place-request",
               params: {
                 email: agent_user.email,
                 custom_fields: { parent_obj.api_name => '122.2' },
                 child_items: [
                   { service_item_id: child_item.display_id, quantity: 1, custom_fields: { child_obj.api_name => '222' } }
                 ]
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:bad_request)
          json = parsed_response
          expect(json['errors']).to be_present
        end

        it 'accepts valid custom validation input for bundle (contains Test)', testId: %w[61804369] do
          make_account_current
          parent_item = create_service_item(category.id, visibility: visibility)
          p_text = get_field(type: :custom_text, label: 'Name', name: "cf_name_#{@account.id}")
          p_text[:field_options][:validation_constraint] = 'contains({{cf_name}}, "Test")'
          p_text[:field_options][:validation_error_message] = 'Must contain Test'
          p_text[:field_options][:validation_type] = 'custom'
          parent_item.fields = [p_text]
          parent_item.save!
          parent_item.reload

          child_item = create_service_item(category.id, visibility: visibility)
          c_text = get_field(type: :custom_text, label: 'Name', name: "cf_name2_#{@account.id}")
          c_text[:field_options][:validation_constraint] = 'contains({{cf_name2}}, "Test")'
          c_text[:field_options][:validation_error_message] = 'Must contain Test'
          c_text[:field_options][:validation_type] = 'custom'
          child_item.fields = [c_text]
          child_item.save!
          child_item.reload

          make_item_as_bundle_item(parent_item, child_item)
          parent_obj = parent_item.flat_fields.find { |f| f.label == 'Name' }
          child_obj = child_item.flat_fields.find { |f| f.label == 'Name' }

          allow(ExpressionEvaluationService).to receive(:call).and_return(
            success: true,
            results: [{ 'result' => true }, { 'result' => true }]
          )

          post "/api/_/catalog/service-items/#{parent_item.display_id}/place-request",
               params: {
                 email: agent_user.email,
                 custom_fields: { parent_obj.api_name => 'TestUser' },
                 child_items: [
                   { service_item_id: child_item.display_id, quantity: 1, custom_fields: { child_obj.api_name => 'TestAccount' } }
                 ]
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:ok)
          json = parsed_response
          expect(json['service_request']['id']).to be_present
          make_account_current
          ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
          parent_ri = ticket.requested_catalog_items.find_by(item_id: parent_item.id)
          child_ri = ticket.requested_catalog_items.find_by(item_id: child_item.id)
          expect(parent_ri.custom_field_values[parent_obj.name]).to eq('TestUser')
          expect(child_ri.custom_field_values[child_obj.name]).to eq('TestAccount')
        end

        it 'returns 400 when custom validation fails for bundle (contains Test)', testId: %w[61804370] do
          make_account_current
          parent_item = create_service_item(category.id, visibility: visibility)
          p_text = get_field(type: :custom_text, label: 'Name', name: "cf_name_#{@account.id}")
          p_text[:field_options][:validation_constraint] = 'contains({{cf_name}}, "Test")'
          p_text[:field_options][:validation_error_message] = 'Must contain Test'
          p_text[:field_options][:validation_type] = 'custom'
          parent_item.fields = [p_text]
          parent_item.save!
          parent_item.reload

          child_item = create_service_item(category.id, visibility: visibility)
          c_text = get_field(type: :custom_text, label: 'Name', name: "cf_name2_#{@account.id}")
          c_text[:field_options][:validation_constraint] = 'contains({{cf_name2}}, "Test")'
          c_text[:field_options][:validation_error_message] = 'Must contain Test'
          c_text[:field_options][:validation_type] = 'custom'
          child_item.fields = [c_text]
          child_item.save!
          child_item.reload

          make_item_as_bundle_item(parent_item, child_item)
          parent_obj = parent_item.flat_fields.find { |f| f.label == 'Name' }
          child_obj = child_item.flat_fields.find { |f| f.label == 'Name' }

          allow(ExpressionEvaluationService).to receive(:call).and_return(
            success: true,
            results: [{ 'result' => false }, { 'result' => false }]
          )

          post "/api/_/catalog/service-items/#{parent_item.display_id}/place-request",
               params: {
                 email: agent_user.email,
                 custom_fields: { parent_obj.api_name => 'User' },
                 child_items: [
                   { service_item_id: child_item.display_id, quantity: 1, custom_fields: { child_obj.api_name => 'Account' } }
                 ]
               }.to_json,
               headers: headers

          expect(response).to have_http_status(:bad_request)
          json = parsed_response
          expect(json['errors']).to be_present
        end

        it 'accepts valid value for item with shared field (regex: email)', testId: %w[61804371] do
          make_account_current
          workspace, ref_form = create_workspace_with_reference_form_via_formserv

          shared_field_opts = {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true
          }
          shared_field = ref_form.create_field(
            type: 1001,
            label: 'Email',
            required: false,
            field_options: shared_field_opts
          )
          expect(shared_field.errors).to be_empty

          item = create_service_item(category.id, visibility: visibility, workspace_id: workspace.display_id)
          text_f = get_field(type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[shared_field.type], label: shared_field.label, name: shared_field.name)
          text_f[:field_options] = shared_field.field_options.merge(
            validation_type: 'regex',
            validation_constraint: '^[^@]+@[^@]+\\.[^@]+$',
            validation_error_message: 'Enter a valid email ID'
          )
          item.fields = [text_f]
          item.save!
          item.reload
          text_obj = item.flat_fields.find { |f| f.label == 'Email' }
          expect(text_obj).to be_present
          expect(text_obj.reference).to be_present

          allow(ExpressionEvaluationService).to receive(:call).and_return(
            success: true,
            results: [{ 'result' => true }]
          )

          valid_value = 'user@example.com'
          post "/api/_/catalog/service-items/#{item.display_id}/place-request",
               params: { email: agent_user.email, custom_fields: { text_obj.api_name => valid_value } }.to_json,
               headers: headers

          expect(response).to have_http_status(:ok)
          json = parsed_response
          make_account_current
          ticket = Account.current.tickets.find_by(display_id: json['service_request']['id'])
          requested_item = ticket.requested_catalog_items.first
          expect(requested_item.custom_field_values[text_obj.name]).to eq(valid_value)
        end

        it 'returns 400 for invalid value with shared field (regex: email)', testId: %w[61804372] do
          make_account_current
          workspace, ref_form = create_workspace_with_reference_form_via_formserv

          shared_field_opts = {
            visible_in_portal: true,
            visible_in_agent_portal: true,
            displayed_to_requester: true,
            requester_can_edit: true
          }
          shared_field = ref_form.create_field(
            type: 1001,
            label: 'Email',
            required: false,
            field_options: shared_field_opts
          )
          expect(shared_field.errors).to be_empty

          item = create_service_item(category.id, visibility: visibility, workspace_id: workspace.display_id)
          text_f = get_field(type: Catalog::ItemFormField::LEGACY_FIELD_TYPE_TOKENS_BY_KEY[shared_field.type], label: shared_field.label, name: shared_field.name)
          text_f[:field_options] = shared_field.field_options.merge(
                validation_type: 'regex',
            validation_constraint: '^[^@]+@[^@]+\\.[^@]+$',
            validation_error_message: 'Enter a valid email ID'
          )
          item.fields = [text_f]
          item.save!
          item.reload
          text_obj = item.flat_fields.find { |f| f.label == 'Email' }
          expect(text_obj).to be_present
          expect(text_obj.reference).to be_present

          allow(ExpressionEvaluationService).to receive(:call).and_return(
            success: true,
            results: [{ 'result' => false }]
          )

          invalid_value = 'invalidemail@'
          post "/api/_/catalog/service-items/#{item.display_id}/place-request",
            params: { email: agent_user.email, custom_fields: { text_obj.api_name => invalid_value } }.to_json,
            headers: headers

          expect(response).to have_http_status(:bad_request)
          json = parsed_response
          expect(json['errors']).to be_present
        end
      end
    end

    context 'when business rules interact with custom validation' do

      before do
        make_account_current
        enable_feature(:business_rules)
        enable_flag(:service_catalog_custom_validation)
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
        Workspace.primary_workspace.make_current if Workspace.primary_workspace
      end

      after do
        make_account_current
        clear_flag(:service_catalog_custom_validation)
        destroy_all_business_rules
      end

      it 'runs custom validation first; errors for BR-hidden field are skipped when br_validation_excludes is sent', testId: %w[61798839] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        validated_f = get_field(type: :custom_big_number, label: 'Validated Field', name: "cf_validated_#{@account.id}")
        validated_f[:field_options][:validation_constraint] = '{{cf_validated}} >= 1 && {{cf_validated}} <= 100'
        validated_f[:field_options][:validation_error_message] = 'Enter a value between 1 and 100'
        validated_f[:field_options][:validation_type] = 'custom'
        item.fields = [validated_f]
        item.save!
        item.reload

        validated_obj = item.flat_fields.find { |f| f.name.include?('cf_validated') }
        create_catalog_item_br_hide_fields(item, [validated_obj.name])

        # Invalid value (150) but field is hidden by BR; client sends br_validation_excludes so error is skipped
        token = br_validation_excludes_token(item, [validated_obj.name])
        custom_fields = { validated_obj.api_name => 150 }

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: custom_fields,
               br_validation_excludes: token
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['errors']).to be_blank
      end

      it 'allows submission when field with validation is hidden by BR and br_validation_excludes is passed', testId: %w[61798840] do
        make_account_current
        item = create_service_item(category.id, visibility: visibility)
        validated_f = get_field(type: :custom_big_number, label: 'Validated Field', name: "cf_validated_#{@account.id}")
        validated_f[:field_options][:validation_constraint] = '{{cf_validated}} >= 1 && {{cf_validated}} <= 100'
        validated_f[:field_options][:validation_error_message] = 'Enter a value between 1 and 100'
        validated_f[:field_options][:validation_type] = 'custom'
        other_f = get_field(type: :custom_text, label: 'Other Field', name: "cf_other_#{@account.id}")
        other_f[:field_options][:validation_type] = nil
        item.fields = [validated_f, other_f]
        item.save!
        item.reload

        validated_obj = item.flat_fields.find { |f| f.name.include?('cf_validated') }
        other_obj = item.flat_fields.find { |f| f.name.include?('cf_other') }
        create_catalog_item_br_hide_fields(item, [validated_obj.name])

        # Send only the other field (validated field omitted as if BR hid it); include br_validation_excludes for that field
        token = br_validation_excludes_token(item, [validated_obj.name])
        custom_fields = { other_obj.api_name => 'value' }

        post "/api/_/catalog/service-items/#{item.display_id}/place-request",
             params: {
               email: agent_user.email,
               custom_fields: custom_fields,
               br_validation_excludes: token
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
        json = parsed_response
        expect(json['errors']).to be_blank
      end

    end
  end

  describe 'Public API - POST /api/v2/service_catalog/items/:item_id/place_request' do
    context 'when custom validation is enabled' do
      before do
        make_account_current
        Workspace.primary_workspace.make_current if Workspace.primary_workspace
        enable_flag(:service_catalog_custom_validation)
        headers['HTTP_COOKIE'] = generate_cookie(agent_user)
      end

      after do
        make_account_current
        clear_flag(:service_catalog_custom_validation)
      end

      it 'Verify validation error is displayed when user tries to create a bundle item record via public API with invalid data', testId: %w[61810346] do
        make_account_current
        parent_item = create_service_item(category.id, visibility: visibility)
        p_text = get_field(type: :custom_text, label: 'Name', name: "cf_name_#{@account.id}")
        p_text[:field_options][:validation_constraint] = 'contains({{cf_name}}, "Test")'
        p_text[:field_options][:validation_error_message] = 'Must contain Test'
        p_text[:field_options][:validation_type] = 'custom'
        parent_item.fields = [p_text]
        parent_item.save!
        parent_item.reload

        child_item = create_service_item(category.id, visibility: visibility)
        c_text = get_field(type: :custom_text, label: 'Name', name: "cf_name2_#{@account.id}")
        c_text[:field_options][:validation_constraint] = 'contains({{cf_name2}}, "Test")'
        c_text[:field_options][:validation_error_message] = 'Must contain Test'
        c_text[:field_options][:validation_type] = 'custom'
        child_item.fields = [c_text]
        child_item.save!
        child_item.reload

        make_item_as_bundle_item(parent_item, child_item)
        parent_obj = parent_item.flat_fields.find { |f| f.label == 'Name' }
        child_obj = child_item.flat_fields.find { |f| f.label == 'Name' }

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          success: true,
          results: [{ 'result' => false }, { 'result' => false }]
        )

        post "/api/v2/service_catalog/items/#{parent_item.display_id}/place_request",
             params: {
               email: agent_user.email,
               custom_fields: { parent_obj.api_name => 'User' },
               child_items: [
                 { service_item_id: child_item.display_id, quantity: 1, custom_fields: { child_obj.api_name => 'Account' } }
               ]
             }.to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = parsed_response
        expect(json['errors']).to be_present
        make_account_current
        expect((Account.current.tickets.where(requester_id: agent_user.id).order(id: :desc).first&.requested_catalog_items&.count) || 0).to eq(0)
      end
    end
  end
end
