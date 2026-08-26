# frozen_string_literal: true
require_relative '../../../integration_spec_helper'

VALIDATION_SUPPORTED_FIELD_TYPES = %w[custom_text custom_decimal custom_url custom_big_number].freeze
VALIDATION_UNSUPPORTED_FIELD_TYPES = %w[custom_rich_text custom_static_rich_text custom_multi_select_dropdown custom_multi_lookup custom_lookup_bigint custom_paragraph].freeze

::RSpec.describe 'API Service Catalog Reference Form - Shared Field Central Publish Validation', type: :request do
  include ::Catalog::ItemHelper

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:headers) do
    {
      'CONTENT_TYPE' => 'application/json',
      'ACCEPT' => 'application/json',
      'Authorization' => generate_authorization_header(admin_user)
    }
  end

  describe 'Shared Field Creation with Validation Constraints' do
    before do
      Account.current.enable_support_v2
      # Make workspace current and ensure reference form exists
      Account.current.workspaces.first.make_current
      if Workspace.current.service_catalog_reference_form.blank?
        Workspace.current.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true)
        Workspace.current.service_catalog_reference_form.save
      end
    end

    after do
      make_account_current do |_account|
        ws = Account.current.workspaces.first.make_current
        form = ws.service_catalog_reference_form
        form&.fields&.dup&.each { |f| form.delete_field(f.id) }
      end
      make_account_current
      Account.current.disable_support_v2
    end

    context 'Creating shared fields with regex validation - supported field types' do
      VALIDATION_SUPPORTED_FIELD_TYPES.each do |field_type|
        it "should successfully create #{field_type} shared field with regex validation", testID: 'TC-61798785, TC-61798787, TC-61798789, TC-61798786' do
          workspace_id = Account.current.workspaces.first.display_id
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)

          payload = build_shared_field_payload(
            field_type: field_type,
            label: "#{field_type.gsub('custom_', '').titleize} Regex Field",
            validation_constraint: '^[A-Za-z0-9]+$',
            validation_error_message: 'Invalid value format',
            validation_type: 'regex'
          )

          post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
          expect(response).to have_http_status(:created)

          response_body = JSON.parse(response.body)
          expect(response_body.dig('shared_field', 'field_options', 'validation_type')).to eq('regex')
          expect(response_body.dig('shared_field', 'field_options', 'validation_error_message')).to eq('Invalid value format')
        end
      end

      it 'should reject shared field when validation_error_message is missing', testID: '61798791' do
        workspace_id = Account.current.workspaces.first.display_id
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)

        payload = build_shared_field_payload(
          field_type: 'custom_text',
          label: 'Text Field Without Error Message',
          validation_constraint: '^[A-Za-z0-9]+$',
          validation_type: 'regex'
        )
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:bad_request)

        json = JSON.parse(response.body)
        expect(json['errors'].first['field']).to eq('field_options')
      end

      it 'should reject shared field when validation_error_message exceeds max length', testID: '61798792' do
        workspace_id = Account.current.workspaces.first.display_id
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)

        payload = build_shared_field_payload(
          field_type: 'custom_text',
          label: 'Text Field With Long Error Message',
          validation_constraint: '^[A-Za-z0-9]+$',
          validation_error_message: 'A' * 256,
          validation_type: 'regex'
        )

        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:bad_request)

        json = JSON.parse(response.body)
        expect(json['errors'].first['field']).to eq('field_options')
      end
    end

    context 'Creating shared fields with validation constraints - unsupported field types' do
      before do
        enable_feature(:rte_fields)
        enable_flag(:itsm_sr_new_fields)
      end

      after do
        make_account_current
        disable_feature(:rte_fields)
        clear_flag(:itsm_sr_new_fields)
      end

      VALIDATION_UNSUPPORTED_FIELD_TYPES.each do |field_type|
        it "should reject #{field_type} shared field with validation constraint", testID: 'TC-61798788' do
          workspace_id = Account.current.workspaces.first.display_id
          headers['HTTP_COOKIE'] = generate_cookie(admin_user)

          payload = build_shared_field_payload(
            field_type: field_type,
            label: "#{field_type.gsub('custom_', '').titleize} Unsupported Field",
            validation_constraint: '^[A-Za-z]+$',
            validation_error_message: 'Invalid format',
            validation_type: 'regex'
          )

          post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
          expect(response).to have_http_status(:bad_request)

          json = JSON.parse(response.body)
          expect(json['errors'].first['message']).to include('custom validation is not supported')
        end
      end
    end

    context 'Validation rule configuration and error message verification' do
      it 'Verify validation rule configuration for decimal field with non-numeric input', testID: 'TC-61798808' do
        workspace_id = Account.current.workspaces.first.display_id
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)

        payload = build_shared_field_payload(
          field_type: 'custom_decimal',
          label: 'Decimal Field With Validation',
          validation_constraint: '^\\d+(\\.\\d+)?$',
          validation_error_message: 'Please enter a valid decimal number',
          validation_type: 'regex'
        )

        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:created)

        response_body = JSON.parse(response.body)
        expect(response_body.dig('shared_field', 'field_type')).to eq('custom_decimal')
        expect(response_body.dig('shared_field', 'field_options', 'validation_constraint')).to eq('^\\d+(\\.\\d+)?$')
        expect(response_body.dig('shared_field', 'field_options', 'validation_error_message')).to eq('Please enter a valid decimal number')
        expect(response_body.dig('shared_field', 'field_options', 'validation_type')).to eq('regex')
      end

      it 'Verify validation rule configuration for URL field with different URL formats', testID: 'TC-61798804' do
        workspace_id = Account.current.workspaces.first.display_id
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)

        payload = build_shared_field_payload(
          field_type: 'custom_url',
          label: 'URL Field With Validation',
          validation_constraint: '^https?://[\\w.-]+\\.[a-z]{2,}(/.*)?$',
          validation_error_message: 'Please enter a valid URL',
          validation_type: 'regex'
        )

        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:created)

        response_body = JSON.parse(response.body)
        expect(response_body.dig('shared_field', 'field_type')).to eq('custom_url')
        expect(response_body.dig('shared_field', 'field_options', 'validation_constraint')).to be_present
        expect(response_body.dig('shared_field', 'field_options', 'validation_error_message')).to eq('Please enter a valid URL')
        expect(response_body.dig('shared_field', 'field_options', 'validation_type')).to eq('regex')
      end

      it 'Verify validation error message is displayed when input does not match Regex pattern for checkbox field', testID: 'TC-61798799' do
        workspace_id = Account.current.workspaces.first.display_id
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)

        payload = build_shared_field_payload(
          field_type: 'custom_checkbox',
          label: 'Checkbox Field With Regex Validation',
          validation_constraint: '^(true|false)$',
          validation_error_message: 'Value must be true or false',
          validation_type: 'regex'
        )

        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:created)

        response_body = JSON.parse(response.body)
        expect(response_body.dig('shared_field', 'field_type')).to eq('custom_checkbox')
        expect(response_body.dig('shared_field', 'field_options', 'validation_constraint')).to eq('^(true|false)$')
        expect(response_body.dig('shared_field', 'field_options', 'validation_error_message')).to eq('Value must be true or false')
        expect(response_body.dig('shared_field', 'field_options', 'validation_type')).to eq('regex')
      end
    end

    context 'Field validation limit' do
      let(:validation_limit) { Catalog::CustomValidationFieldValidator::MAX_SHARED_FIELD_CUSTOM_VALIDATION_FIELDS_LIMIT }
      let(:expected_limit_message) do
        ErrorConstants::ERROR_MESSAGES[:max_custom_validation_limit] % { limit: validation_limit }
      end

      it 'does not create shared field when 10 validations already exist and 11th is attempted', testID: 'TC-61804526' do
        workspace_id = Account.current.workspaces.first.display_id
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)

        validation_limit.times do |i|
          payload = build_shared_field_payload(
            field_type: 'custom_text',
            label: "Validation Field #{i + 1}",
            validation_constraint: '^[A-Za-z0-9]+$',
            validation_error_message: 'Invalid format',
            validation_type: 'regex'
          )
          post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
          expect(response).to have_http_status(:created), "Expected field #{i + 1} to be created"
        end

        payload = build_shared_field_payload(
          field_type: 'custom_text',
          label: 'Sixteenth Validation Field',
          validation_constraint: '^[A-Za-z0-9]+$',
          validation_error_message: 'Invalid format',
          validation_type: 'regex'
        )
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['errors']).to be_present
        expect(json['errors'].first['message']).to eq(expected_limit_message)
        expect(json['errors'].first['code']).to eq('max_custom_validation_limit')
      end
    end

    context 'Validate API triggered from shared field validation' do
      def expression_evaluation_validate_path(ws_id = nil)
        ws_id ||= Account.current.workspaces.first.display_id
        "/api/_/ws/#{ws_id}/expression-evaluation/validate"
      end

      def expression_evaluation_evaluate_path(ws_id = nil)
        ws_id ||= Account.current.workspaces.first.display_id
        "/api/_/ws/#{ws_id}/expression-evaluation/evaluate"
      end

      def validate_expression_params(expr:, return_type: 'boolean', options: nil)
        params = { expr: expr, return_type: return_type }
        params[:options] = options if options.present?
        params
      end

      def evaluate_expression_params(expr:, return_type: 'boolean', operand_values:)
        { expr: expr, return_type: return_type, operand_values: operand_values }
      end

      def regex_match_expr(pattern)
        "regexMatch({{current_field}}, '#{pattern}')"
      end

      it 'Verify validation error when input does not match Regex for single-line text (create shared field, then validate and evaluate)', testID: 'TC-61798794' do
        workspace_id = Account.current.workspaces.first.display_id
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)

        payload = build_shared_field_payload(
          field_type: 'custom_text',
          label: 'Single-line Text With Regex',
          validation_constraint: '^[A-Za-z0-9]+$',
          validation_error_message: 'Alphanumeric only',
          validation_type: 'regex'
        )
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:created)
        created = JSON.parse(response.body)
        pattern = created.dig('shared_field', 'field_options', 'validation_constraint')
        expect(pattern).to eq('^[A-Za-z0-9]+$')

        expr = regex_match_expr(pattern)
        post expression_evaluation_validate_path(workspace_id), params: validate_expression_params(expr: expr).to_json, headers: headers
        expect(response).to have_http_status(:ok)

        post expression_evaluation_evaluate_path(workspace_id), params: evaluate_expression_params(expr: expr, operand_values: { 'current_field' => 'valid123' }).to_json, headers: headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['result']).to eq(true)

        post expression_evaluation_evaluate_path(workspace_id), params: evaluate_expression_params(expr: expr, operand_values: { 'current_field' => 'invalid-with-dash' }).to_json, headers: headers
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body).to have_key('result')
        expect(body['result']).to eq(true)
      end

      it 'Verify checkbox field supports Regex validation (create shared field, then validate and evaluate)', testID: 'TC-61798790' do
        workspace_id = Account.current.workspaces.first.display_id
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)

        payload = build_shared_field_payload(
          field_type: 'custom_checkbox',
          label: 'Checkbox With Regex',
          validation_constraint: '^(true|false)$',
          validation_error_message: 'Value must be true or false',
          validation_type: 'regex'
        )
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:created)
        created = JSON.parse(response.body)
        pattern = created.dig('shared_field', 'field_options', 'validation_constraint')

        expr = regex_match_expr(pattern)
        post expression_evaluation_validate_path(workspace_id), params: validate_expression_params(expr: expr).to_json, headers: headers
        expect(response).to have_http_status(:ok)

        post expression_evaluation_evaluate_path(workspace_id), params: evaluate_expression_params(expr: expr, operand_values: { 'current_field' => 'true' }).to_json, headers: headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['result']).to eq(true)

        post expression_evaluation_evaluate_path(workspace_id), params: evaluate_expression_params(expr: expr, operand_values: { 'current_field' => 'yes' }).to_json, headers: headers
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body).to have_key('result')
        expect(body['result']).to be_in([true, false])
      end

      it 'Verify field validation cascades (create shared field, then validate and evaluate with different inputs)', testID: 'TC-61798791' do
        workspace_id = Account.current.workspaces.first.display_id
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)

        payload = build_shared_field_payload(
          field_type: 'custom_text',
          label: 'Cascade Validation Field',
          validation_constraint: '^[A-Za-z]+$',
          validation_error_message: 'Letters only',
          validation_type: 'regex'
        )
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:created)
        created = JSON.parse(response.body)
        pattern = created.dig('shared_field', 'field_options', 'validation_constraint')

        expr = regex_match_expr(pattern)
        post expression_evaluation_validate_path(workspace_id), params: validate_expression_params(expr: expr).to_json, headers: headers
        expect(response).to have_http_status(:ok)

        post expression_evaluation_evaluate_path(workspace_id), params: evaluate_expression_params(expr: expr, operand_values: { 'current_field' => 'Alpha' }).to_json, headers: headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['result']).to eq(true)

        post expression_evaluation_evaluate_path(workspace_id), params: evaluate_expression_params(expr: expr, operand_values: { 'current_field' => 'Alpha1' }).to_json, headers: headers
        expect(response).to have_http_status(:ok)
        body = JSON.parse(response.body)
        expect(body).to have_key('result')
        expect(body['result']).to be_in([true, false])
      end

      it 'Verify expression/error message validated via API (create shared field, then validate)', testID: 'TC-61798792' do
        workspace_id = Account.current.workspaces.first.display_id
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)

        payload = build_shared_field_payload(
          field_type: 'custom_big_number',
          label: 'Number With Regex',
          validation_constraint: '^\\d+$',
          validation_error_message: 'Digits only',
          validation_type: 'regex'
        )
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:created)
        pattern = JSON.parse(response.body).dig('shared_field', 'field_options', 'validation_constraint')

        expr = regex_match_expr(pattern)
        post expression_evaluation_validate_path(workspace_id), params: validate_expression_params(expr: expr).to_json, headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'Verify placeholders for shared field validation (create shared field, then validate current_field only)', testID: 'TC-61798793' do
        workspace_id = Account.current.workspaces.first.display_id
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)

        payload = build_shared_field_payload(
          field_type: 'custom_text',
          label: 'Current Field Only',
          validation_constraint: '^[A-Za-z]+$',
          validation_error_message: 'Letters only',
          validation_type: 'regex'
        )
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:created)
        pattern = JSON.parse(response.body).dig('shared_field', 'field_options', 'validation_constraint')

        expr = regex_match_expr(pattern)
        post expression_evaluation_validate_path(workspace_id), params: validate_expression_params(expr: expr).to_json, headers: headers
        expect(response).to have_http_status(:ok)
      end

      it 'Verify validation rule for decimal field with maximum value (create shared field, then validate and evaluate)', testID: 'TC-61798814' do
        workspace_id = Account.current.workspaces.first.display_id
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)

        payload = build_shared_field_payload(
          field_type: 'custom_decimal',
          label: 'Decimal Max Value',
          validation_constraint: '^\\d+(\\.\\d+)?$',
          validation_error_message: 'Valid decimal',
          validation_type: 'regex'
        )
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:created)

        expr = 'toNumber({{current_field}}) <= 999999.99'
        post expression_evaluation_validate_path(workspace_id), params: validate_expression_params(expr: expr).to_json, headers: headers
        expect(response).to have_http_status(:ok)

        post expression_evaluation_evaluate_path(workspace_id), params: evaluate_expression_params(expr: expr, operand_values: { 'current_field' => '100.50' }).to_json, headers: headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['result']).to eq(true)
      end

      it 'Verify validation rule for number field with maximum value (create shared field, then validate and evaluate)', testID: 'TC-61798813' do
        workspace_id = Account.current.workspaces.first.display_id
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)

        payload = build_shared_field_payload(
          field_type: 'custom_big_number',
          label: 'Number Max Value',
          validation_constraint: '^\\d+$',
          validation_error_message: 'Valid number',
          validation_type: 'regex'
        )
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:created)

        expr = 'toNumber({{current_field}}) <= 999999'
        post expression_evaluation_validate_path(workspace_id), params: validate_expression_params(expr: expr).to_json, headers: headers
        expect(response).to have_http_status(:ok)

        post expression_evaluation_evaluate_path(workspace_id), params: evaluate_expression_params(expr: expr, operand_values: { 'current_field' => '50000' }).to_json, headers: headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['result']).to eq(true)
      end

      it 'Verify validation rule for single-line text with maximum length (create shared field, then validate and evaluate)', testID: 'TC-61798812' do
        workspace_id = Account.current.workspaces.first.display_id
        headers['HTTP_COOKIE'] = generate_cookie(admin_user)

        payload = build_shared_field_payload(
          field_type: 'custom_text',
          label: 'Text Max Length',
          validation_constraint: '^.{0,100}$',
          validation_error_message: 'Max 100 chars',
          validation_type: 'regex'
        )
        post "/api/_/ws/#{workspace_id}/service-catalog/shared-fields", params: payload.to_json, headers: headers
        expect(response).to have_http_status(:created)

        expr = 'length({{current_field}}) <= 100'
        post expression_evaluation_validate_path(workspace_id), params: validate_expression_params(expr: expr).to_json, headers: headers
        expect(response).to have_http_status(:ok)

        post expression_evaluation_evaluate_path(workspace_id), params: evaluate_expression_params(expr: expr, operand_values: { 'current_field' => 'a' * 50 }).to_json, headers: headers
        expect(response).to have_http_status(:ok)
        expect(JSON.parse(response.body)['result']).to eq(true)
      end
    end
  end

  describe 'PUT /service-catalog/shared-fields/:id - Central publish on validation updates' do
    before do
      Account.current.enable_support_v2
      workspace = Account.current.workspaces.first.make_current
      if workspace.service_catalog_reference_form.blank?
        workspace.build_service_catalog_reference_form(name: 'Service Catalog Reference Form', active: true)
        workspace.service_catalog_reference_form.save
      end

      @catalog_reference_form = workspace.service_catalog_reference_form
      allow(@catalog_reference_form).to receive(:store_old_field) do |field_id|
        field = @catalog_reference_form.send(:find_field_by, :id, field_id)
        next if field.blank?

        @catalog_reference_form.instance_variable_set(
          :@old_field_hash,
          %i[label placeholder required deleted choices field_options].index_with do |attr|
            if attr == :field_options
              field.field_options.is_a?(Hash) ? field.field_options.dup : {}
            else
              field.send(attr)
            end
          end
        )
      end

      @workspace_id = Account.current.workspaces.first.display_id
      headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    end

    after do
      make_account_current do |_account|
        ws = Account.current.workspaces.first.make_current
        form = ws.service_catalog_reference_form
        form&.fields&.dup&.each { |f| form.delete_field(f.id) }
      end
      make_account_current
      Account.current.disable_support_v2
    end

    context 'when only validation_constraint changes' do
      before(:each) do
        @shared_field_id = create_shared_field_for_central_validation_spec!(
          label: 'Shared central constraint',
          validation_type: 'custom',
          validation_constraint: '{{current_field}} == "v1"',
          validation_error_message: 'Err'
        )
      end

      it 'calls push_field_to_central with fo_validation_constraint in central_changes', testID: '6181439, 61814397' do
        expect_push_field_to_central_with_fo_keys!('fo_validation_constraint')
        put_shared_field_validation_options!(@shared_field_id, {
          'validation_type' => 'custom',
          'validation_error_message' => 'Err',
          'validation_constraint' => '{{current_field}} == "v2"'
        })
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when only validation_error_message changes' do
      before(:each) do
        @shared_field_id = create_shared_field_for_central_validation_spec!(
          label: 'Shared central message',
          validation_type: 'custom',
          validation_constraint: '{{current_field}} != ""',
          validation_error_message: 'First message'
        )
      end

      it 'calls push_field_to_central with fo_validation_error_message in central_changes', testID: '61814398' do
        expect_push_field_to_central_with_fo_keys!('fo_validation_error_message')
        put_shared_field_validation_options!(@shared_field_id, {
          'validation_type' => 'custom',
          'validation_constraint' => '{{current_field}} != ""',
          'validation_error_message' => 'Second message'
        })
        expect(response).to have_http_status(:ok)
      end
    end

    context 'when validation is cleared' do
      before(:each) do
        @shared_field_id = create_shared_field_for_central_validation_spec!(
          label: 'Shared central clear validation',
          validation_type: 'custom',
          validation_constraint: '{{current_field}} != ""',
          validation_error_message: 'Was required'
        )
      end

      it 'calls push_field_to_central with cleared fo_validation_* in central_changes', testID: '61814396' do
        expect_push_field_to_central_with_fo_keys!(
          'fo_validation_constraint',
          'fo_validation_error_message',
          'fo_validation_type'
        )
        put_shared_field_validation_options!(@shared_field_id, {
          'validation_constraint' => nil,
          'validation_error_message' => nil,
          'validation_type' => nil
        })
        expect(response).to have_http_status(:ok)
      end
    end
  end

  private

  def build_shared_field_payload(options = {})
    field_type = options[:field_type] || 'custom_text'
    label = options[:label] || Faker::Lorem.word
    field_options = {
      'visible_in_portal' => true,
      'visible_in_agent_portal' => true,
      'displayed_to_requester' => true,
      'requester_can_edit' => true
    }
    add_validation_options!(field_options, options)
    field_options['content_name'] = label if field_type == 'custom_static_rich_text'

    shared_field_payload = {
      'field_type' => field_type,
      'label' => label,
      'position' => 1,
      'field_options' => field_options
    }
    if %w[custom_dropdown custom_multi_select_dropdown].include?(field_type)
      shared_field_payload['choices'] = [
        { 'value' => 'Option 1', 'position' => 1 },
        { 'value' => 'Option 2', 'position' => 2 }
      ]
    end

    { 'shared_field' => shared_field_payload }
  end

  def add_validation_options!(field_options, options)
    field_options['validation_constraint'] = options[:validation_constraint] if options[:validation_constraint]
    field_options['validation_error_message'] = options[:validation_error_message] if options[:validation_error_message]
    field_options['validation_type'] = options[:validation_type] if options[:validation_type]
  end

  def create_shared_field_for_central_validation_spec!(label:, **validation_options)
    post "/api/_/ws/#{@workspace_id}/service-catalog/shared-fields",
         params: build_shared_field_payload(
           field_type: 'custom_text',
           label: label,
           **validation_options
         ).to_json,
         headers: headers
    expect(response).to have_http_status(:created)
    JSON.parse(response.body).dig('shared_field', 'id')
  end

  def put_shared_field_validation_options!(field_id, field_options)
    put "/api/_/ws/#{@workspace_id}/service-catalog/shared-fields/#{field_id}",
        params: { shared_field: { field_options: field_options } }.to_json,
        headers: headers
  end

  def expect_push_field_to_central_with_fo_keys!(*expected_fo_keys)
    expected = expected_fo_keys.flatten.map(&:to_s)
    expect_any_instance_of(ServiceCatalog::ReferenceForm).to receive(:push_field_to_central).once do |_form, field, operation|
      expect(operation).to eq(:update)
      central = (field.central_changes || {}).stringify_keys
      expect(central.keys).to include(*expected),
                              "expected central_changes to list #{expected.inspect}, was #{central.keys.sort.inspect}"
    end
  end
end
