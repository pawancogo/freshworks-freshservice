# frozen_string_literal: true

require_relative '../../integration_spec_helper'

RSpec.describe 'API Expression Evaluation - Validate Endpoint', type: :request do
  include ::Catalog::ItemHelper

  before_all do
    @account = make_account_current
  end

  let(:admin_user) { User.find_by(email: 'sample@freshservice.com') }
  let(:visibility) { ::Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published] }
  let(:category) { create_service_category(nil, account_id: @account.id) }

  let(:headers) { {} }

  before do
    headers['HTTP_COOKIE'] = generate_cookie(admin_user)
    headers['Content-Type'] = 'application/json'
    headers['Accept'] = 'application/json'
  end

  # Helper method to build validate API request params
  def validate_expression_params(expr:, return_type: 'boolean', options: nil)
    params = {
      expr: expr,
      return_type: return_type,
      options: options
    }
    params
  end

  # API endpoint path helper
  def validate_api_path(ws_id = nil)
    ws_id ||= Account.current.workspaces.first.display_id
    "/api/_/ws/#{ws_id}/expression-evaluation/validate"
  end

  describe 'POST /api/_/ws/:workspace_id/expression-evaluation/validate' do
    context 'when validate_field_name is specified but not present in expression' do
      let(:service_item) do
        item = create_service_item(category.id, visibility: visibility)
        item.fields = [
          get_field({ type: :custom_text, label: 'Text Field', name: "cf_text_field_#{@account.id}" })
        ]
        item.save!
        item.reload
      end

      it 'should return error when current_field is not used in expression', testID: '61798628,61798591' do
        expression = '{{name}} != ""'
        options = {
          module_name: 'service_catalog',
          module_id: service_item.id,
          validation_type: 'hard',
          validate_field_name: 'cf_text_field'  # This field is NOT in the expression
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to eq('expr')
        expect(json['errors'].first['message']).to eq(I18n.t('catalog.category.item.custom_validation.required_field_missing'))
        expect(json['errors'].first['code']).to eq('required_field_missing')
      end

      it 'should pass validation when current_field is used in expression', testID: '61798621' do
        expression = '{{cf_text_field}} != ""'
        options = {
          module_name: 'service_catalog',
          module_id: service_item.id,
          validation_type: 'hard',
          validate_field_name: 'cf_text_field'  # This field IS in the expression
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
      end
    end

    context 'when more than 10 placeholders are used in expression' do
      let(:service_item) do
        item = create_service_item(category.id, visibility: visibility)
        item.fields = [
          get_field({ type: :custom_text, label: 'Field 1', name: "cf_field1_#{@account.id}" }),
          get_field({ type: :custom_text, label: 'Field 2', name: "cf_field2_#{@account.id}" }),
          get_field({ type: :custom_text, label: 'Field 3', name: "cf_field3_#{@account.id}" }),
          get_field({ type: :custom_text, label: 'Field 4', name: "cf_field4_#{@account.id}" }),
          get_field({ type: :custom_text, label: 'Field 5', name: "cf_field5_#{@account.id}" }),
          get_field({ type: :custom_text, label: 'Field 6', name: "cf_field6_#{@account.id}" }),
          get_field({ type: :custom_text, label: 'Field 7', name: "cf_field7_#{@account.id}" }),
          get_field({ type: :custom_text, label: 'Field 8', name: "cf_field8_#{@account.id}" }),
          get_field({ type: :custom_text, label: 'Field 9', name: "cf_field9_#{@account.id}" })
        ]
        item.save!
        item.reload
      end

      it 'should return error when more than 10 placeholders are used', testID: '61798626,61798590' do
        # Expression with 11 placeholders (even if some are default placeholders)
        expression = '{{cf_field1}} != "" && {{cf_field2}} != "" && {{cf_field3}} != "" && {{cf_field4}} != "" && {{cf_field5}} != "" && {{cf_field6}} != "" && {{cf_field7}} != "" && {{cf_field8}} != "" && {{cf_field9}} != "" && {{name}} != "" && {{cost}} != ""'
        options = {
          module_name: 'service_catalog',
          module_id: service_item.id,
          validation_type: 'hard',
          validate_field_name: 'cf_field1'
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to eq('expr')
        expect(json['errors'].first['message']).to eq(
          I18n.t('catalog.category.item.custom_validation.max_placeholders_limit_exceeded', limit: 10)
        )
        expect(json['errors'].first['code']).to eq('max_placeholders_limit_exceeded')
      end

      it 'should pass validation when exactly 10 placeholders are used', testID: 'testId-not-exists-2' do
        # Expression with exactly 10 placeholders
        expression = '{{cf_field1}} != "" && {{cf_field2}} != "" && {{cf_field3}} != "" && {{cf_field4}} != "" && {{cf_field5}} != "" && {{cf_field6}} != "" && {{cf_field7}} != "" && {{cf_field8}} != "" && {{cf_field9}} != "" && {{name}} != ""'
        options = {
          module_name: 'service_catalog',
          module_id: service_item.id,
          validation_type: 'hard',
          validate_field_name: 'cf_field1'
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
      end
    end

    context 'when a deleted custom field is used in expression' do
      it 'should return error when using a deleted custom field placeholder', testID: '61798624' do
        # Create catalog item with two fields
        item = create_service_item(category.id, visibility: visibility)
        item.fields = [
          get_field({ type: :custom_text, label: 'Field 1', name: "cf_field1_#{@account.id}" }),
          get_field({ type: :custom_text, label: 'Field To Delete', name: "cf_to_delete_#{@account.id}" })
        ]
        item.save!
        item.reload

        # Mark the second field as deleted
        field_to_delete = item.fields.find { |f| f.name.start_with?('cf_field_to_delete', 'cf_to_delete') }
        field_to_delete.deleted = true
        item.save!
        item.reload

        # Try to use the deleted field in expression - should fail as deleted field is not in allowed placeholders
        expression = '{{cf_field1}} != "" && {{cf_to_delete}} != ""'
        options = {
          module_name: 'service_catalog',
          module_id: item.id,
          validation_type: 'hard',
          validate_field_name: 'cf_field1'
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to eq('expr')
        expect(json['errors'].first['message']).to include('{{cf_to_delete}}')
        expect(json['errors'].first['code']).to eq('invalid_placeholder')
      end
    end

    context 'when an archived custom field is used in expression' do
      it 'should return error when using an archived custom field placeholder', testID: '61798625,61798637' do
        # Create catalog item with two fields
        item = create_service_item(category.id, visibility: visibility)
        item.fields = [
          get_field({ type: :custom_text, label: 'Active Field', name: "cf_active_field_#{@account.id}" }),
          get_field({ type: :custom_text, label: 'Archived Field', name: "cf_archived_field_#{@account.id}" })
        ]
        item.save!
        item.reload

        # Archive the second field
        archived_field = item.fields.find { |f| f.name.start_with?('cf_archived_field') }
        archived_field.field_options['archived'] = 'true'
        item.save!
        item.reload

        # Try to use the archived field in expression - should fail as archived field is not in allowed placeholders
        expression = '{{cf_active_field}} != "" && {{cf_archived_field}} != ""'
        options = {
          module_name: 'service_catalog',
          module_id: item.id,
          validation_type: 'hard',
          validate_field_name: 'cf_active_field'
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to eq('expr')
        expect(json['errors'].first['message']).to include('{{cf_archived_field}}')
        expect(json['errors'].first['code']).to eq('invalid_placeholder')
      end
    end

    context 'happy path - using valid default and custom field placeholders' do
      let(:service_item) do
        item = create_service_item(category.id, visibility: visibility)
        item.fields = [
          get_field({ type: :custom_text, label: 'Text Field', name: "cf_text_field_#{@account.id}" }),
          get_field({ type: :custom_big_number, label: 'Number Field', name: "cf_number_field_#{@account.id}" }),
          get_field({ type: :custom_decimal, label: 'Decimal Field', name: "cf_decimal_field_#{@account.id}" })
        ]
        item.save!
        item.reload
      end

      it 'should successfully validate expression with default placeholders only', testID: '61798616,61798644' do
        # Using only default placeholders (name, category_name, short_description, cost, estimated_delivery)
        expression = '{{name}} != "" && {{cost}} > 0'
        options = {
          module_name: 'service_catalog',
          validation_type: 'hard',
          validate_field_name: 'name'
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
      end

      it 'should successfully validate expression with custom field placeholders', testID: '61798619,61798643' do
        # Using custom field placeholders
        expression = '{{cf_text_field}} != "" && {{cf_number_field}} > 0'
        options = {
          module_name: 'service_catalog',
          module_id: service_item.id,
          validation_type: 'hard',
          validate_field_name: 'cf_text_field'
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
      end

      it 'should successfully validate expression with mixed default and custom field placeholders', testID: '61798640' do
        # Mix of default and custom placeholders (within 10 limit)
        expression = '{{cf_text_field}} != "" && {{name}} != "" && {{cost}} > 0'
        options = {
          module_name: 'service_catalog',
          module_id: service_item.id,
          validation_type: 'hard',
          validate_field_name: 'cf_text_field'
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
      end

      it 'should successfully validate expression using current_field placeholder', testID: '61798628' do
        # Using current_field in expression (maps to the field being validated)
        expression = '{{current_field}} != "" && {{name}} != ""'
        options = {
          module_name: 'service_catalog',
          module_id: service_item.id,
          validation_type: 'hard',
          validate_field_name: 'current_field'
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:ok)
      end
    end

    context 'when using non-existent custom field placeholder' do
      let(:service_item) do
        item = create_service_item(category.id, visibility: visibility)
        item.fields = [
          get_field({ type: :custom_text, label: 'Text Field', name: "cf_text_field_#{@account.id}" })
        ]
        item.save!
        item.reload
      end

      it 'should return error for non-existent custom field placeholder', testID: '61798635,61798588' do
        # Using a placeholder that doesn't exist in the catalog item
        expression = '{{cf_text_field}} != "" && {{cf_non_existent}} != ""'
        options = {
          module_name: 'service_catalog',
          module_id: service_item.id,
          validation_type: 'hard',
          validate_field_name: 'cf_text_field'
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to eq('expr')
        expect(json['errors'].first['message']).to eq(
          I18n.t('catalog.category.item.custom_validation.invalid_placeholder', placeholder: '{{cf_non_existent}}')
        )
        expect(json['errors'].first['code']).to eq('invalid_placeholder')
      end

      it 'should return error with multiple non-existent placeholders in message', testID: '61798635,61798655' do
        # Using multiple placeholders that don't exist
        expression = '{{cf_text_field}} != "" && {{cf_fake1}} != "" && {{cf_fake2}} != ""'
        options = {
          module_name: 'service_catalog',
          module_id: service_item.id,
          validation_type: 'hard',
          validate_field_name: 'cf_text_field'
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to eq('expr')
        # Error message should contain both invalid placeholders
        expect(json['errors'].first['message']).to include('{{cf_fake1}}')
        expect(json['errors'].first['message']).to include('{{cf_fake2}}')
        expect(json['errors'].first['code']).to eq('invalid_placeholder')
      end
    end

    context 'when unsupported field type is used as placeholder' do
      # UNSUPPORTED_FIELD_TYPES_CUSTOM_VALIDATION includes:
      # custom_rich_text, custom_static_rich_text, custom_attachment,
      # custom_multi_select_dropdown, custom_multi_lookup, custom_lookup_bigint, custom_paragraph

      it 'should return error when using unsupported field types as placeholders', testID: '61798618' do
        # Create catalog item with all unsupported field types
        item = create_service_item(category.id, visibility: visibility)
        item.fields = [
          get_field({ type: :custom_text, label: 'Text Field', name: "cf_text_field_#{@account.id}" }),
          get_field({ type: :custom_paragraph, label: 'Paragraph Field', name: "cf_paragraph_field_#{@account.id}" }),
          get_field({ type: :custom_rich_text, label: 'Rich Text Field', name: "cf_rich_text_field_#{@account.id}" }),
          get_field({ type: :custom_attachment, label: 'Attachment Field', name: "cf_attachment_field_#{@account.id}" })
        ]
        item.save!
        item.reload

        # Try to use all unsupported field types in expression - should fail with invalid_placeholder error
        # Note: Using only 4 placeholders to stay within MAX_PLACEHOLDERS_LIMIT of 10 (including cf_text_field)
        expression = '{{cf_text_field}} != "" && {{cf_paragraph_field}} != "" && {{cf_rich_text_field}} != "" && {{cf_multi_select_field}} != ""'
        options = {
          module_name: 'service_catalog',
          module_id: item.id,
          validation_type: 'hard',
          validate_field_name: 'cf_text_field'
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to eq('expr')
        # All unsupported placeholders should be in the error message
        expect(json['errors'].first['message']).to include('{{cf_paragraph_field}}')
        expect(json['errors'].first['message']).to include('{{cf_rich_text_field}}')
        expect(json['errors'].first['code']).to eq('invalid_placeholder')
      end
    end

    context 'when validation_type is not hard' do
      let(:service_item) do
        item = create_service_item(category.id, visibility: visibility)
        item.fields = [
          get_field({ type: :custom_text, label: 'Text Field', name: "cf_text_field_#{@account.id}" })
        ]
        item.save!
        item.reload
      end

      it 'should skip placeholder validation when validation_type is not hard', testID: 'testId-not-exists' do
        # Using invalid placeholder but with soft validation
        expression = '{{cf_non_existent}} != ""'
        options = {
          module_name: 'service_catalog',
          module_id: service_item.id,
          validation_type: 'soft'  # Not 'hard', so placeholder validation is skipped
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        # Should not fail placeholder validation (may fail expression validation in evalserv)
        # The key point is that it doesn't fail with 'invalid_placeholder' error
        if response.status == 400
          json = JSON.parse(response.body)
          # Should NOT be invalid_placeholder error code from our validation
          expect(json['errors'].first['code']).not_to eq('invalid_placeholder')
        else
          expect(response).to have_http_status(:ok)
        end
      end
    end

    context 'when catalog item does not exist' do
      it 'should return error when module_id refers to non-existent catalog item', testID: 'testId-not-exists-1' do
        expression = '{{name}} != {{cf_text_field}}'
        options = {
          module_name: 'service_catalog',
          module_id: 999999999,  # Non-existent ID
          validation_type: 'hard',
          validate_field_name: 'name'
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to eq('expr')
        expect(json['errors'].first['message']).to eq(
          I18n.t('catalog.category.item.custom_validation.catalog_item_not_found', catalog_item_id: 999999999)
        )
        expect(json['errors'].first['code']).to eq('catalog_item_not_found')
      end
    end

    context 'error message format validation' do
      let(:service_item) do
        item = create_service_item(category.id, visibility: visibility)
        item.fields = [
          get_field({ type: :custom_text, label: 'Text Field', name: "cf_text_field_#{@account.id}" })
        ]
        item.save!
        item.reload
      end

      it 'should return properly formatted error for required_field_missing', testID: '61798639,61798653' do
        expression = '{{name}} != ""'
        options = {
          module_name: 'service_catalog',
          module_id: service_item.id,
          validation_type: 'hard',
          validate_field_name: 'cf_text_field'  # This field is NOT in the expression
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)

        # Verify error structure
        expect(json).to have_key('errors')
        expect(json['errors']).to be_an(Array)
        expect(json['errors'].length).to eq(1)

        error = json['errors'].first
        expect(error).to have_key('field')
        expect(error).to have_key('message')
        expect(error).to have_key('code')

        # Verify error content
        expect(error['field']).to eq('expr')
        expect(error['message']).to eq(I18n.t('catalog.category.item.custom_validation.required_field_missing'))
        expect(error['code']).to eq('required_field_missing')
      end

      it 'should return properly formatted error for max_placeholders_limit_exceeded', testID: '61798626' do
        expression = '{{name}} != "" && {{cost}} != "" && {{short_description}} != "" && {{category_name}} != "" && {{estimated_delivery}} != "" && {{cf_text_field}} != "" && {{quantity}} != "" && {{cost_visibility}} != "" && {{is_bundle}} != "" && {{primary_approver}} != "" && {{approval_type}} != ""'
        options = {
          module_name: 'service_catalog',
          module_id: service_item.id,
          validation_type: 'hard',
          validate_field_name: 'name'
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)

        error = json['errors'].first
        expect(error['field']).to eq('expr')
        expect(error['message']).to include(I18n.t('catalog.category.item.custom_validation.max_placeholders_limit_exceeded', limit: 10))
        expect(error['code']).to eq('max_placeholders_limit_exceeded')
      end

      it 'should return properly formatted error for invalid_placeholder', testID: '61798618' do
        expression = '{{cf_text_field}} != "" && {{cf_unknown}} != ""'
        options = {
          module_name: 'service_catalog',
          module_id: service_item.id,
          validation_type: 'hard',
          validate_field_name: 'cf_text_field'
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)

        error = json['errors'].first
        expect(error['field']).to eq('expr')
        expect(error['message']).to include('One or more placeholders in this expression are invalid or no longer available')
        expect(error['message']).to include('{{cf_unknown}}')
        expect(error['code']).to eq('invalid_placeholder')
      end

      it 'should return properly formatted error for catalog_item_not_found', testID: 'testId-not-exists-1' do
        expression = '{{name}} != {{cf_text_field}}'
        invalid_id = 12345678
        options = {
          module_name: 'service_catalog',
          module_id: invalid_id,
          validation_type: 'hard',
          validate_field_name: 'name'
        }

        post validate_api_path,
             params: validate_expression_params(expr: expression, options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)

        error = json['errors'].first
        expect(error['field']).to eq('expr')
        expect(error['message']).to include("Catalog item with id #{invalid_id} not found")
        expect(error['code']).to eq('catalog_item_not_found')
      end
    end

    context 'when expression does not return a boolean value' do
      let(:service_item) do
        item = create_service_item(category.id, visibility: visibility)
        item.fields = [
          get_field({ type: :custom_text, label: 'Text Field', name: "cf_text_field_#{@account.id}" })
        ]
        item.save!
        item.reload
      end

      it 'should return error when expression returns non-boolean value', testID: '61798587' do
        # Expression that returns a string instead of boolean
        expression = 'concat({{cf_text_field}}, "test")'
        options = {
          module_name: 'service_catalog',
          module_id: service_item.id,
          validation_type: 'hard',
          validate_field_name: 'cf_text_field'
        }

        # Stub evalserv to return error code 1512 (invalid return type)
        error_response = { 'field' => 'expr', 'message' => 'Invalid return type', 'code' => 1512 }
        stub_response = double('Response', status: 400, body: error_response.to_json)
        allow_any_instance_of(ExpressionEvaluationService).to receive(:evalserv_post_method).and_return(stub_response)

        post validate_api_path,
             params: validate_expression_params(expr: expression, return_type: 'boolean', options: options).to_json,
             headers: headers

        expect(response).to have_http_status(:bad_request)
        json = JSON.parse(response.body)
        expect(json['errors']).to be_present
        expect(json['errors'].first['field']).to eq('expr')
        expect(json['errors'].first['message']).to eq(
          I18n.t('catalog.category.item.custom_validation.invalid_return_type_boolean')
        )
      end
    end
  end
end
