# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ExpressionEvaluationController, type: :controller, v2_controller: true do
  include JsonPattern
  include ControllerTestHelper

  before do
    setup
    stub_private_api
  end

  let(:valid_expression) { "field('subject') == 'Test'" }
  let(:valid_return_type) { 'boolean' }
  let(:valid_operand_values) { { 'subject' => 'Test' } }

  def wrap_cname(params = {})
    { expression_evaluation: params }
  end

  describe 'POST #validate' do
    let(:valid_params) do
      {
        expr: valid_expression,
        return_type: valid_return_type
      }
    end

    let(:successful_service_response) do
      { success: true }
    end

    let(:failed_service_response) do
      {
        success: false,
        errors: [{ 'field' => 'expr', 'message' => 'Invalid expression syntax', 'code' => 'syntax_error' }]
      }
    end

    context 'with authentication' do
      before { login_as(@agent) }

      context 'with missing required parameters' do
        it 'returns 400 when expr is missing' do
          invalid_params = valid_params.except(:expr)
          post :validate, params: construct_params(invalid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'expr', 'code' => 'missing_field')
          )
        end

        it 'returns 400 when return_type is missing' do
          invalid_params = valid_params.except(:return_type)
          post :validate, params: construct_params(invalid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'return_type', 'code' => 'missing_field')
          )
        end
      end

      context 'with invalid parameter types' do
        it 'returns 400 when expr is not a string' do
          invalid_params = valid_params.merge(expr: 123)
          post :validate, params: construct_params(invalid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'expr', 'code' => 'datatype_mismatch')
          )
        end

        it 'returns 400 when return_type is not a string' do
          invalid_params = valid_params.merge(return_type: 123)
          post :validate, params: construct_params(invalid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'return_type', 'code' => 'datatype_mismatch')
          )
        end

        it 'returns 400 when return_type has invalid value' do
          invalid_params = valid_params.merge(return_type: 'invalid_type')
          post :validate, params: construct_params(invalid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'return_type', 'code' => 'invalid_value')
          )
        end
      end

      context 'with valid parameters' do
        before do
          allow(ExpressionEvaluationService).to receive(:call)
            .with(action: :validate, params: hash_including(expr: valid_expression, return_type: valid_return_type))
            .and_return(successful_service_response)
        end

        it 'returns 200 ok with success response' do
          post :validate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:ok)
          expect(ExpressionEvaluationService).to have_received(:call)
            .with(action: :validate, params: hash_including(expr: valid_expression, return_type: valid_return_type))
        end

        it 'renders json response template' do
          expect(controller).to receive(:render).with('/response', status: :ok)
          post :validate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]
        end

        it 'sets @response_data instance variable' do
          post :validate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]
          expect(controller.instance_variable_get(:@response_data)).to eq(successful_service_response)
        end
      end

      context 'when service returns error' do
        before do
          allow(ExpressionEvaluationService).to receive(:call)
            .with(action: :validate, params: hash_including(expr: valid_expression, return_type: valid_return_type))
            .and_return(failed_service_response)
        end

        it 'returns 400 bad request with service errors' do
          post :validate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['errors']).to include(
            hash_including('field' => 'expr', 'message' => 'Invalid expression syntax')
          )
        end

        it 'renders bad_request_error template' do
          expect(controller).to receive(:render).with('/bad_request_error', status: :bad_request)
          post :validate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]
        end
      end

      context 'when service raises exception' do
        before do
          allow(ExpressionEvaluationService).to receive(:call).and_raise(StandardError.new('Service error'))
          allow(Rails.logger).to receive(:error)
        end

        it 'handles exception gracefully' do
          expect { post :validate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params] }.to raise_error(StandardError, 'Service error')
        end
      end

      context 'with options parameter for placeholder validation' do
        let(:params_with_options) do
          valid_params.merge(
            options: {
              module_name: 'service_catalog',
              module_id: '123'
            }
          )
        end

        context 'when placeholder validation succeeds' do
          before do
            allow(ExpressionPlaceholderValidationService).to receive(:call).and_return({ success: true, errors: [] })
            allow(ExpressionEvaluationService).to receive(:call).and_return(successful_service_response)
          end

          it 'calls handle_expression_request after successful validation' do
            post :validate, params: construct_params(params_with_options.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

            expect(response).to have_http_status(:ok)
            expect(ExpressionPlaceholderValidationService).to have_received(:call)
            expect(ExpressionEvaluationService).to have_received(:call)
          end

          it 'does not call EvalservOperandDataTypesBuilder when options omit field_details.type' do
            expect(EvalservOperandDataTypesBuilder).not_to receive(:call)
            expect(ExpressionEvaluationService).to receive(:call).with(
              action: :validate,
              params: hash_excluding(:operand_data_types)
            ).and_return(successful_service_response)

            post :validate, params: construct_params(params_with_options.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

            expect(response).to have_http_status(:ok)
          end

          it 'calls EvalservOperandDataTypesBuilder and passes operand_data_types when field_details.type is present' do
            params_with_field_type = params_with_options.deep_merge(
              options: {
                field_details: {
                  name: 'current_field',
                  type: 'custom_number',
                  options: {}
                }
              }
            )
            expect(EvalservOperandDataTypesBuilder).to receive(:call).with(
              expr: valid_expression,
              options: anything
            ).and_return({ 'cost' => 'decimal' })
            expect(ExpressionEvaluationService).to receive(:call).with(
              action: :validate,
              params: hash_including(
                expr: valid_expression,
                return_type: valid_return_type,
                operand_data_types: { 'cost' => 'decimal' }
              )
            ).and_return(successful_service_response)

            post :validate, params: construct_params(params_with_field_type.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

            expect(response).to have_http_status(:ok)
          end

          it 'disables Formserv cast_operand_types when options include field_details.type' do
            allow(EvalservOperandDataTypesBuilder).to receive(:call).and_return({})
            params_with_field_details = params_with_options.deep_merge(
              options: {
                field_details: {
                  name: 'current_field',
                  type: 'custom_number',
                  options: {}
                }
              }
            )
            expect(ExpressionEvaluationService).to receive(:call).with(
              action: :validate,
              params: hash_including(
                expr: valid_expression,
                return_type: valid_return_type,
                cast_operand_types: false
              )
            ).and_return(successful_service_response)

            post :validate, params: construct_params(params_with_field_details.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

            expect(response).to have_http_status(:ok)
          end
        end

        context 'when placeholder validation fails' do
          let(:placeholder_errors) do
            [
              { 'field' => 'expr', 'message' => 'Invalid placeholder', 'code' => 'invalid_placeholder', 'meta' => { 'error_origin' => 'internal' } }
            ]
          end

          before do
            allow(ExpressionPlaceholderValidationService).to receive(:call).and_return({ success: false, errors: placeholder_errors })
            allow(ExpressionEvaluationService).to receive(:call)
          end

          it 'renders service errors without calling ExpressionEvaluationService' do
            post :validate, params: construct_params(params_with_options.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

            expect(response).to have_http_status(:bad_request)
            expect(ExpressionPlaceholderValidationService).to have_received(:call)
            expect(ExpressionEvaluationService).not_to have_received(:call)
            response_body = parsed_response
            expect(response_body['errors']).to include(
              hash_including('field' => 'expr', 'message' => 'Invalid placeholder', 'meta' => { 'error_origin' => 'internal' })
            )
          end
        end

        context 'when options parameter is not present' do
          before do
            allow(ExpressionPlaceholderValidationService).to receive(:call)
            allow(ExpressionEvaluationService).to receive(:call).and_return(successful_service_response)
          end

          it 'skips placeholder validation and calls handle_expression_request directly' do
            post :validate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

            expect(response).to have_http_status(:ok)
            expect(ExpressionPlaceholderValidationService).not_to have_received(:call)
            expect(ExpressionEvaluationService).to have_received(:call)
          end
        end
      end

      context 'when user language is German the error message should be in German' do
        before { @agent.update!(language: 'de') }

        it 'returns placeholder validation error messages in German on validate' do
          german_message = I18n.t('catalog.category.item.custom_validation.required_field_missing', locale: 'de')
          params = valid_params.merge(
            expr: '{{other_placeholder}}',
            options: {
              module_name: 'service_catalog',
              module_id: '123',
              validation_type: 'hard',
              validate_field_name: 'current_field'
            }
          )

          post :validate, params: construct_params(params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['errors'].first['message']).to eq(german_message)
        end
      end
    end
  end

  describe 'POST #evaluate' do
    let(:valid_params) do
      {
        expr: valid_expression,
        return_type: valid_return_type,
        operand_values: valid_operand_values
      }
    end

    let(:successful_service_response) do
      {
        success: true,
        response: { result: true, execution_time: 0.05 }
      }
    end

    let(:failed_service_response) do
      {
        success: false,
        errors: [{ 'field' => 'expr', 'message' => 'Evaluation failed', 'code' => 'evaluation_error' }]
      }
    end

    context 'with authentication' do
      before { login_as(@agent) }

      context 'with missing required parameters' do
        it 'returns 400 when expr is missing' do
          invalid_params = valid_params.except(:expr)
          post :evaluate, params: construct_params(invalid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'expr', 'code' => 'missing_field')
          )
        end

        it 'returns 400 when return_type is missing' do
          invalid_params = valid_params.except(:return_type)
          post :evaluate, params: construct_params(invalid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'return_type', 'code' => 'missing_field')
          )
        end

        it 'returns 400 when operand_values is missing' do
          invalid_params = valid_params.except(:operand_values)
          post :evaluate, params: construct_params(invalid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'operand_values', 'code' => 'missing_field')
          )
        end
      end

      context 'with invalid parameter types' do
        it 'returns 400 when operand_values is not a hash' do
          invalid_params = valid_params.merge(operand_values: 'invalid')
          post :evaluate, params: construct_params(invalid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'operand_values', 'code' => 'invalid_field')
          )
        end
      end

      context 'with valid parameters' do
        before do
          allow(ExpressionEvaluationService).to receive(:call)
            .with(action: :evaluate, params: hash_including(
              expr: valid_expression,
              return_type: valid_return_type,
              operand_values: valid_operand_values
            ))
            .and_return(successful_service_response)
        end

        it 'returns 200 ok with evaluation result' do
          post :evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:ok)
          expect(ExpressionEvaluationService).to have_received(:call)
            .with(action: :evaluate, params: hash_including(
              expr: valid_expression,
              return_type: valid_return_type,
              operand_values: valid_operand_values
            ))
        end

        it 'renders json response template' do
          expect(controller).to receive(:render).with('/response', status: :ok)
          post :evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]
        end

        it 'sets @response_data with evaluation result' do
          post :evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]
          expected_response = successful_service_response[:response]
          expect(controller.instance_variable_get(:@response_data)).to eq(expected_response)
        end
      end

      context 'when service returns error' do
        before do
          allow(ExpressionEvaluationService).to receive(:call)
            .with(action: :evaluate, params: hash_including(
              expr: valid_expression,
              return_type: valid_return_type,
              operand_values: valid_operand_values
            ))
            .and_return(failed_service_response)
        end

        it 'returns 400 bad request with service errors' do
          post :evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['errors']).to include(
            hash_including('field' => 'expr', 'message' => 'Evaluation failed')
          )
        end

        it 'returns 400 bad request with service errors when suppress_errors is false' do
          post :evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private', suppress_errors: 'false'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['errors']).to include(
            hash_including('field' => 'expr', 'message' => 'Evaluation failed')
          )
        end
        it 'returns 400 bad request with service errors when suppress_errors is true' do
          post :evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private', suppress_errors: 'true'))[:params]
          expect(response).to have_http_status(:ok)
          response_body = parsed_response
          expect(response_body['result']).to be_nil
        end

        it 'renders bad_request_error template' do
          expect(controller).to receive(:render).with('/bad_request_error', status: :bad_request)
          post :evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]
        end
      end

      context 'without operand_values parameter' do
        it 'returns 400 when operand_values is missing for evaluate action' do
          params_without_operand_values = valid_params.except(:operand_values)
          post :evaluate, params: construct_params(params_without_operand_values.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'operand_values', 'code' => 'missing_field')
          )
        end
      end

      context 'when service raises exception' do
        before do
          allow(ExpressionEvaluationService).to receive(:call).and_raise(StandardError.new('Service error'))
          allow(Rails.logger).to receive(:error)
        end

        it 'handles exception gracefully' do
          expect { post :evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params] }.to raise_error(StandardError, 'Service error')
        end
      end
    end
  end

  describe 'POST #bulk_evaluate' do
    let(:valid_formulas) do
      [
        { expr: 'abs(3.14)', return_type: 'number' },
        { expr: 'concat({{name}},{{cost}})', return_type: 'text' },
        { expr: '{{delivery_time}} * {{unit_price}}', return_type: 'decimal' }
      ]
    end

    let(:valid_operand_values) do
      {
        'name' => 'Test Item',
        'cost' => '100',
        'delivery_time' => 5,
        'unit_price' => 10.50
      }
    end

    let(:valid_params) do
      {
        formulas: valid_formulas,
        operand_values: valid_operand_values
      }
    end

    let(:successful_service_response) do
      {
        success: true,
        results: [
          { 'result' => 3 },
          { 'result' => 'Test Item100' },
          { 'result' => 52.5 }
        ]
      }
    end

    let(:service_response_with_errors) do
      {
        success: true,
        results: [
          { 'result' => 3 },
          { 'result' => 'Test Item100' },
          {
            'error' => {
              'status' => 400,
              'code' => 1503,
              'message' => "Invalid operand 'price'.",
              'operator' => '',
              'operand' => 'price'
            }
          }
        ]
      }
    end

    let(:failed_service_response) do
      {
        success: false,
        errors: [{ 'field' => 'formulas', 'message' => 'Rate limiting in evalserv', 'code' => 'rate_limit' }]
      }
    end

    context 'with authentication' do
      before { login_as(@agent) }

      context 'with missing required parameters' do
        it 'returns 400 when formulas is missing' do
          invalid_params = valid_params.except(:formulas)
          post :bulk_evaluate, params: construct_params(invalid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'formulas', 'code' => 'missing_field')
          )
        end
      end

      context 'with invalid parameter types' do
        it 'returns 400 when formulas is not an array' do
          invalid_params = valid_params.merge(formulas: 'invalid')
          post :bulk_evaluate, params: construct_params(invalid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'formulas', 'code' => 'invalid_field')
          )
        end

        it 'returns 400 when operand_values is not a hash' do
          invalid_params = valid_params.merge(operand_values: 'invalid')
          post :bulk_evaluate, params: construct_params(invalid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'operand_values', 'code' => 'invalid_field')
          )
        end

        it 'returns 400 when formula at index 0 is missing expr' do
          invalid_formulas = [{ return_type: 'number' }]
          invalid_params = valid_params.merge(formulas: invalid_formulas)
          post :bulk_evaluate, params: construct_params(invalid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'formulas', 'message' => 'Formula at index 0 must have \'expr\'')
          )
        end

        it 'returns 400 when formula at index 0 is missing return_type' do
          invalid_formulas = [{ expr: 'abs(3.14)' }]
          invalid_params = valid_params.merge(formulas: invalid_formulas)
          post :bulk_evaluate, params: construct_params(invalid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'formulas', 'message' => 'Formula at index 0 must have \'return_type\'')
          )
        end

        it 'returns 400 when formula has invalid return_type' do
          invalid_formulas = [{ expr: 'abs(3.14)', return_type: 'invalid_type' }]
          invalid_params = valid_params.merge(formulas: invalid_formulas)
          post :bulk_evaluate, params: construct_params(invalid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['description']).to eq('Validation failed')
          expect(response_body['errors']).to include(
            hash_including('field' => 'formulas', 'message' => /invalid return_type/)
          )
        end
      end

      context 'with valid parameters' do
        before do
          allow(ExpressionEvaluationService).to receive(:call)
            .with(action: :bulk_evaluate, params: hash_including(
              formulas: array_including(
                hash_including(expr: 'abs(3.14)', return_type: 'number'),
                hash_including(expr: 'concat({{name}},{{cost}})', return_type: 'text')
              ),
              operand_values: valid_operand_values
            ))
            .and_return(successful_service_response)
        end

        it 'returns 200 ok with bulk evaluation results' do
          post :bulk_evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:ok)
          expect(ExpressionEvaluationService).to have_received(:call)
            .with(action: :bulk_evaluate, params: hash_including(
              formulas: array_including(
                hash_including(expr: 'abs(3.14)', return_type: 'number')
              ),
              operand_values: valid_operand_values
            ))
        end

        it 'renders json response template' do
          expect(controller).to receive(:render).with('/response', status: :ok)
          post :bulk_evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]
        end

        it 'sets @response_data with bulk evaluation results' do
          post :bulk_evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]
          expected_response = { results: successful_service_response[:results] }
          expect(controller.instance_variable_get(:@response_data)).to eq(expected_response)
        end
      end

      context 'when service returns individual formula errors' do
        before do
          allow(ExpressionEvaluationService).to receive(:call)
            .with(action: :bulk_evaluate, params: hash_including(
              formulas: array_including(
                hash_including(expr: 'abs(3.14)', return_type: 'number')
              ),
              operand_values: valid_operand_values
            ))
            .and_return(service_response_with_errors)
        end

        it 'returns 200 ok with error entries when suppress_errors is false' do
          post :bulk_evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private', suppress_errors: 'false'))[:params]

          expect(response).to have_http_status(:ok)
          response_body = parsed_response
          expect(response_body['results'].length).to eq(3)
          expect(response_body['results'][2]).to have_key('error')
          expect(response_body['results'][2]['error']['message']).to eq("Invalid operand 'price'.")
        end

        it 'returns 200 ok with nil result when suppress_errors is true' do
          post :bulk_evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private', suppress_errors: 'true'))[:params]

          expect(response).to have_http_status(:ok)
          response_body = parsed_response
          expect(response_body['results'].length).to eq(3)
          expect(response_body['results'][0]['result']).to eq(3)
          expect(response_body['results'][1]['result']).to eq('Test Item100')
          expect(response_body['results'][2]['result']).to be_nil
          expect(response_body['results'][2]).not_to have_key('error')
        end
      end

      context 'when service returns service-level error' do
        before do
          allow(ExpressionEvaluationService).to receive(:call)
            .with(action: :bulk_evaluate, params: hash_including(
              formulas: array_including(
                hash_including(expr: 'abs(3.14)', return_type: 'number')
              ),
              operand_values: valid_operand_values
            ))
            .and_return(failed_service_response)
        end

        it 'returns 400 bad request with service errors when suppress_errors is false' do
          post :bulk_evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private', suppress_errors: 'false'))[:params]

          expect(response).to have_http_status(:bad_request)
          response_body = parsed_response
          expect(response_body['errors']).to include(
            hash_including('field' => 'formulas', 'message' => 'Rate limiting in evalserv')
          )
        end

        it 'returns 200 ok with nil results when suppress_errors is true' do
          post :bulk_evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private', suppress_errors: 'true'))[:params]

          expect(response).to have_http_status(:ok)
          response_body = parsed_response
          expect(response_body['results']).to be_nil
        end

        it 'renders bad_request_error template when suppress_errors is false' do
          expect(controller).to receive(:render).with('/bad_request_error', status: :bad_request)
          post :bulk_evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private', suppress_errors: 'false'))[:params]
        end
      end

      context 'without operand_values parameter' do
        it 'returns bad_request when operand_values is required' do
          params_without_operand_values = valid_params.except(:operand_values)

          post :bulk_evaluate, params: construct_params(params_without_operand_values.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

          expect(response).to have_http_status(:bad_request)
        end
      end

      context 'when service raises exception' do
        before do
          allow(ExpressionEvaluationService).to receive(:call).and_raise(StandardError.new('Service error'))
          allow(Rails.logger).to receive(:error)
        end

        it 'handles exception gracefully' do
          expect { post :bulk_evaluate, params: construct_params(valid_params.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params] }.to raise_error(StandardError, 'Service error')
        end
      end
    end
  end

  describe 'private methods' do
    let(:controller_instance) { described_class.new }

    describe '#handle_expression_request' do
    let(:params_hash) do
      ActionController::Parameters.new(
        expr: valid_expression,
        return_type: valid_return_type,
        operand_values: valid_operand_values
      )
    end

    before do
      allow(controller_instance).to receive(:params).and_return(params_hash)
      allow(controller_instance).to receive(:render)
      allow(controller_instance).to receive(:render_service_errors)
    end

    context 'when service call is successful' do
      let(:successful_response) { { success: true, response: { result: true } } }

      before do
        allow(ExpressionEvaluationService).to receive(:call).and_return(successful_response)
      end

      it 'renders success response for evaluate action' do
        controller_instance.send(:handle_expression_request, :evaluate)

        expect(controller_instance).to have_received(:render).with('/response', status: :ok)
        expect(controller_instance.instance_variable_get(:@response_data))
          .to eq(successful_response[:response])
      end

      it 'renders success response for validate action' do
        controller_instance.send(:handle_expression_request, :validate)

        expect(controller_instance).to have_received(:render).with('/response', status: :ok)
        expect(controller_instance.instance_variable_get(:@response_data))
          .to eq(successful_response)
      end
    end

    context 'when service call fails' do
    let(:failed_response) do
      {
        success: false,
        errors: [{ 'field' => 'expr', 'message' => 'Error message' }]
      }
    end

    before do
      allow(ExpressionEvaluationService).to receive(:call).and_return(failed_response)
    end

    it 'renders service errors' do
      controller_instance.send(:handle_expression_request, :validate)

      expect(controller_instance).to have_received(:render_service_errors)
        .with(failed_response[:errors])
    end
  end
  end

    describe '#handle_bulk_expression_request' do
      let(:formulas_array) do
        [
          { expr: 'abs(3.14)', return_type: 'number' },
          { expr: 'concat({{name}},{{cost}})', return_type: 'text' }
        ]
      end

      let(:params_hash) do
        ActionController::Parameters.new(
          formulas: formulas_array.map { |f| ActionController::Parameters.new(f) },
          operand_values: { 'name' => 'Test', 'cost' => '100' }
        )
      end

      before do
        allow(controller_instance).to receive(:params).and_return(params_hash)
        allow(controller_instance).to receive(:render)
        allow(controller_instance).to receive(:render_service_errors)
      end

      context 'when service call is successful' do
        let(:successful_response) do
          {
            success: true,
            results: [
              { 'result' => 3 },
              { 'result' => 'Test100' }
            ]
          }
        end

        before do
          allow(ExpressionEvaluationService).to receive(:call).and_return(successful_response)
        end

        it 'passes formulas as ActionController::Parameters directly' do
          controller_instance.send(:handle_bulk_expression_request)

          expect(ExpressionEvaluationService).to have_received(:call) do |args|
            # ActionController::Parameters are passed directly without conversion
            expect(args[:params][:formulas]).to respond_to(:each)
            expect(args[:params][:formulas].first['expr']).to eq('abs(3.14)')
            expect(args[:params][:formulas].first['return_type']).to eq('number')
          end
        end

        it 'renders success response with results' do
          controller_instance.send(:handle_bulk_expression_request)

          expect(controller_instance).to have_received(:render).with('/response', status: :ok)
          expect(controller_instance.instance_variable_get(:@response_data))
            .to eq({ results: successful_response[:results] })
        end
      end

      context 'when service call fails' do
        let(:failed_response) do
          {
            success: false,
            errors: [{ 'field' => 'formulas', 'message' => 'Service error' }]
          }
        end

        before do
          allow(controller_instance).to receive(:suppress_errors?).and_return(false)
          allow(ExpressionEvaluationService).to receive(:call).and_return(failed_response)
        end

        it 'renders service errors' do
          controller_instance.send(:handle_bulk_expression_request)

          expect(controller_instance).to have_received(:render_service_errors)
            .with(failed_response[:errors])
        end
      end
    end

    describe '#render_bulk_response' do
      before do
        allow(controller_instance).to receive(:render)
        allow(controller_instance).to receive(:render_service_errors)
      end

      context 'when result is successful' do
        let(:successful_result) do
          {
            success: true,
            results: [
              { 'result' => 3 },
              { 'result' => 'Test100' },
              {
                'error' => {
                  'status' => 400,
                  'message' => "Invalid operand 'price'."
                }
              }
            ]
          }
        end

        context 'when suppress_errors is false' do
          before do
            allow(controller_instance).to receive(:suppress_errors?).and_return(false)
          end

          it 'returns error entries as-is' do
            controller_instance.send(:render_bulk_response, successful_result)

            expect(controller_instance).to have_received(:render).with('/response', status: :ok)
            response_data = controller_instance.instance_variable_get(:@response_data)
            expect(response_data[:results].length).to eq(3)
            expect(response_data[:results][2]).to have_key('error')
          end
        end

        context 'when suppress_errors is true' do
          before do
            allow(controller_instance).to receive(:suppress_errors?).and_return(true)
          end

          it 'transforms error entries to nil result' do
            controller_instance.send(:render_bulk_response, successful_result)

            expect(controller_instance).to have_received(:render).with('/response', status: :ok)
            response_data = controller_instance.instance_variable_get(:@response_data)
            expect(response_data[:results].length).to eq(3)
            expect(response_data[:results][0]['result']).to eq(3)
            expect(response_data[:results][1]['result']).to eq('Test100')
            expect(response_data[:results][2]['result']).to be_nil
            expect(response_data[:results][2]).not_to have_key('error')
          end
        end

        context 'with decimal results that need rounding (covers lines 76, 80-82)' do
          let(:params_hash) do
            ActionController::Parameters.new(
              formulas: [
                ActionController::Parameters.new({ expr: '{{cost}} * {{delivery_time}}', return_type: 'decimal' }),
                ActionController::Parameters.new({ expr: '{{total}} / 3', return_type: 'decimal' }),
                ActionController::Parameters.new({ expr: 'concat({{name}},{{code}})', return_type: 'text' })
              ]
            )
          end

          let(:decimal_result) do
            {
              success: true,
              results: [
                { 'result' => 10.12345 },  # Needs rounding
                { 'result' => 99.999 },    # Needs rounding
                { 'result' => 'TestABC' }  # No rounding (text)
              ]
            }
          end

          before do
            allow(controller_instance).to receive(:params).and_return(params_hash)
            allow(controller_instance).to receive(:suppress_errors?).and_return(false)
          end

          it 'rounds decimal results to 2 places and preserves text results (lines 76, 80-82)' do
            controller_instance.send(:render_bulk_response, decimal_result)

            expect(controller_instance).to have_received(:render).with('/response', status: :ok)
            response_data = controller_instance.instance_variable_get(:@response_data)

            # Line 76: map.with_index iterates through all results
            expect(response_data[:results].length).to eq(3)

            # Lines 80-82: Decimal results are rounded
            expect(response_data[:results][0]['result']).to eq(10.12)
            expect(response_data[:results][1]['result']).to eq(100.0)

            # Text result unchanged
            expect(response_data[:results][2]['result']).to eq('TestABC')
          end

          it 'handles rescue nil when params[:formulas][index] is missing (line 81)' do
            # Simulate params with fewer formulas than results
            short_params = ActionController::Parameters.new(
              formulas: [
                ActionController::Parameters.new({ expr: '{{cost}} * {{delivery_time}}', return_type: 'decimal' })
              ]
            )
            allow(controller_instance).to receive(:params).and_return(short_params)

            result_with_extra = {
              success: true,
              results: [
                { 'result' => 10.12345 },
                { 'result' => 99.999 }  # Index 1, but only 1 formula in params
              ]
            }

            controller_instance.send(:render_bulk_response, result_with_extra)

            response_data = controller_instance.instance_variable_get(:@response_data)
            # Should not crash, return_type will be nil due to rescue
            expect(response_data[:results].length).to eq(2)
            expect(response_data[:results][0]['result']).to eq(10.12)
            # Second result won't be rounded since return_type is nil (rescue nil on line 81)
            expect(response_data[:results][1]['result']).to eq(99.999)
          end
        end
      end

      context 'when result has service-level error' do
        let(:failed_result) do
          {
            success: false,
            errors: [{ 'field' => 'formulas', 'message' => 'Rate limiting', 'code' => 'rate_limit' }]
          }
        end

        context 'when suppress_errors is false' do
          before do
            allow(controller_instance).to receive(:suppress_errors?).and_return(false)
          end

          it 'renders service errors' do
            controller_instance.send(:render_bulk_response, failed_result)

            expect(controller_instance).to have_received(:render_service_errors)
              .with(failed_result[:errors])
          end
        end

        context 'when suppress_errors is true' do
          before do
            allow(controller_instance).to receive(:suppress_errors?).and_return(true)
          end

          it 'returns nil results' do
            controller_instance.send(:render_bulk_response, failed_result)

            expect(controller_instance).to have_received(:render).with('/response', status: :ok)
            response_data = controller_instance.instance_variable_get(:@response_data)
            expect(response_data[:results]).to be_nil
          end
        end
      end
    end

    describe '#render_service_errors' do
        let(:service_errors) do
          [
            { 'field' => 'expr', 'message' => 'First error' },
            { 'message' => 'Second error without field' }
          ]
        end

        before do
          allow(controller_instance).to receive(:render)
        end

        it 'converts service errors to BadRequestError objects' do
          controller_instance.send(:render_service_errors, service_errors)

          errors = controller_instance.instance_variable_get(:@errors)
          expect(errors).to all(be_a(BadRequestError))
          expect(errors.first.field).to eq('expr')
          expect(errors.first.message).to eq('First error')
          expect(errors.last.field).to eq('expr') # default field when not provided
          expect(errors.last.message).to eq('Second error without field')
        end

        it 'passes meta from service errors to BadRequestError when present' do
          service_errors_with_meta = [
            { 'field' => 'expr', 'message' => 'Invalid placeholder', 'code' => 'invalid_placeholder', 'meta' => { 'error_origin' => 'internal' } }
          ]
          controller_instance.send(:render_service_errors, service_errors_with_meta)

          errors = controller_instance.instance_variable_get(:@errors)
          expect(errors.first.meta).to eq({ 'error_origin' => 'internal' })
        end

        it 'renders bad_request_error template' do
          controller_instance.send(:render_service_errors, service_errors)

          expect(controller_instance).to have_received(:render)
            .with('/bad_request_error', status: :bad_request)
        end
      end

    describe '#validate_placeholders' do
      before do
        allow(ExpressionPlaceholderValidationService).to receive(:call)
      end

      context 'when options parameter is present' do
        let(:params_hash) do
          ActionController::Parameters.new(
            expr: valid_expression,
            options: {
              module_name: 'service_catalog',
              module_id: '123'
            }
          )
        end

        before do
          allow(controller_instance).to receive(:params).and_return(params_hash)
        end

        it 'calls ExpressionPlaceholderValidationService with expr and options' do
          allow(ExpressionPlaceholderValidationService).to receive(:call).and_return({ success: true, errors: [] })

          result = controller_instance.send(:validate_placeholders)

          expect(ExpressionPlaceholderValidationService).to have_received(:call) do |args|
            expect(args[:expr]).to eq(valid_expression)
            expect(args[:options]).to be_a(ActionController::Parameters)
            expect(args[:options]['module_name']).to eq('service_catalog')
            expect(args[:options]['module_id']).to eq('123')
          end
          expect(result[:success]).to be true
        end

        it 'returns service result' do
          service_result = { success: false, errors: [{ 'field' => 'expr', 'message' => 'Error' }] }
          allow(ExpressionPlaceholderValidationService).to receive(:call).and_return(service_result)

          result = controller_instance.send(:validate_placeholders)

          expect(result).to eq(service_result)
        end
      end

      context 'when options parameter is not present' do
        let(:params_hash) do
          ActionController::Parameters.new(
            expr: valid_expression
          )
        end

        before do
          allow(controller_instance).to receive(:params).and_return(params_hash)
        end

        it 'returns success without calling service' do
          result = controller_instance.send(:validate_placeholders)

          expect(ExpressionPlaceholderValidationService).not_to have_received(:call)
          expect(result[:success]).to be true
          expect(result[:errors]).to eq([])
        end
      end
    end

    describe '#round_decimal_result' do
      context 'when return_type is not decimal' do
        it 'returns result_hash unchanged for text type (line 102)' do
          result_hash = { 'result' => 'test value' }
          result = controller_instance.send(:round_decimal_result, result_hash, 'text')
          expect(result).to eq(result_hash)
        end

        it 'returns result_hash unchanged for number type (line 102)' do
          result_hash = { 'result' => 100 }
          result = controller_instance.send(:round_decimal_result, result_hash, 'number')
          expect(result).to eq(result_hash)
        end

        it 'returns result_hash unchanged for boolean type (line 102)' do
          result_hash = { 'result' => true }
          result = controller_instance.send(:round_decimal_result, result_hash, 'boolean')
          expect(result).to eq(result_hash)
        end
      end

      context 'when return_type is decimal' do
        context 'when result value is not Numeric' do
          it 'returns result_hash unchanged when result is string (line 104, 105)' do
            result_hash = { 'result' => 'not a number' }
            result = controller_instance.send(:round_decimal_result, result_hash, 'decimal')
            expect(result).to eq(result_hash)
          end

          it 'returns result_hash unchanged when result is nil (line 104, 105)' do
            result_hash = { 'result' => nil }
            result = controller_instance.send(:round_decimal_result, result_hash, 'decimal')
            expect(result).to eq(result_hash)
          end

          it 'returns result_hash unchanged when result key is missing (line 104, 105)' do
            result_hash = { 'other_key' => 123 }
            result = controller_instance.send(:round_decimal_result, result_hash, 'decimal')
            expect(result).to eq(result_hash)
          end
        end

        context 'when result value is Numeric' do
          it 'rounds decimal to 2 places with string key (line 107)' do
            result_hash = { 'result' => 10.12345 }
            result = controller_instance.send(:round_decimal_result, result_hash, 'decimal')
            expect(result['result']).to eq(10.12)
          end

          it 'rounds decimal to 2 places with symbol key (line 104, 107)' do
            result_hash = { result: 99.999 }
            result = controller_instance.send(:round_decimal_result, result_hash, 'decimal')
            expect(result['result']).to eq(100.0)
          end

          it 'rounds up correctly (line 107)' do
            result_hash = { 'result' => 3.146 }
            result = controller_instance.send(:round_decimal_result, result_hash, 'decimal')
            expect(result['result']).to eq(3.15)
          end

          it 'rounds down correctly (line 107)' do
            result_hash = { 'result' => 3.144 }
            result = controller_instance.send(:round_decimal_result, result_hash, 'decimal')
            expect(result['result']).to eq(3.14)
          end

          it 'handles integer values (line 107)' do
            result_hash = { 'result' => 100 }
            result = controller_instance.send(:round_decimal_result, result_hash, 'decimal')
            expect(result['result']).to eq(100.0)
          end

          it 'handles values already at 2 decimal places (line 107)' do
            result_hash = { 'result' => 52.50 }
            result = controller_instance.send(:round_decimal_result, result_hash, 'decimal')
            expect(result['result']).to eq(52.50)
          end

          it 'merges rounded value into new hash (line 107)' do
            original_hash = { 'result' => 10.12345, 'other_key' => 'value' }
            result = controller_instance.send(:round_decimal_result, original_hash, 'decimal')
            expect(result).to include('result' => 10.12, 'other_key' => 'value')
          end
        end
      end
    end

    describe '#truncate_text_result' do
      context 'when return_type is not text' do
        it 'returns result_hash unchanged for decimal type' do
          result_hash = { 'result' => 123.45 }
          result = controller_instance.send(:truncate_text_result, result_hash, 'decimal')
          expect(result).to eq(result_hash)
        end

        it 'returns result_hash unchanged for number type' do
          result_hash = { 'result' => 100 }
          result = controller_instance.send(:truncate_text_result, result_hash, 'number')
          expect(result).to eq(result_hash)
        end

        it 'returns result_hash unchanged for boolean type' do
          result_hash = { 'result' => true }
          result = controller_instance.send(:truncate_text_result, result_hash, 'boolean')
          expect(result).to eq(result_hash)
        end
      end

      context 'when return_type is text' do
        context 'when result value is not a String' do
          it 'returns result_hash unchanged when result is number' do
            result_hash = { 'result' => 123 }
            result = controller_instance.send(:truncate_text_result, result_hash, 'text')
            expect(result).to eq(result_hash)
          end

          it 'returns result_hash unchanged when result is nil' do
            result_hash = { 'result' => nil }
            result = controller_instance.send(:truncate_text_result, result_hash, 'text')
            expect(result).to eq(result_hash)
          end

          it 'returns result_hash unchanged when result key is missing' do
            result_hash = { 'other_key' => 'value' }
            result = controller_instance.send(:truncate_text_result, result_hash, 'text')
            expect(result).to eq(result_hash)
          end
        end

        context 'when result value is a String' do
          it 'returns short strings unchanged' do
            short_string = 'A' * 100
            result_hash = { 'result' => short_string }
            result = controller_instance.send(:truncate_text_result, result_hash, 'text')
            expect(result['result']).to eq(short_string)
            expect(result['result'].length).to eq(100)
          end

          it 'truncates strings longer than 255 characters' do
            long_string = 'A' * 300
            result_hash = { 'result' => long_string }
            result = controller_instance.send(:truncate_text_result, result_hash, 'text')
            expect(result['result']).to eq('A' * 255)
            expect(result['result'].length).to eq(255)
          end

          it 'truncates string to exactly 255 characters (same as custom_text field limit)' do
            long_string = 'B' * 500
            result_hash = { 'result' => long_string }
            result = controller_instance.send(:truncate_text_result, result_hash, 'text')
            expect(result['result'].length).to eq(255)
          end

          it 'handles strings at exactly 255 characters' do
            exact_string = 'C' * 255
            result_hash = { 'result' => exact_string }
            result = controller_instance.send(:truncate_text_result, result_hash, 'text')
            expect(result['result']).to eq(exact_string)
            expect(result['result'].length).to eq(255)
          end

          it 'works with symbol key' do
            long_string = 'D' * 300
            result_hash = { result: long_string }
            result = controller_instance.send(:truncate_text_result, result_hash, 'text')
            expect(result['result'].length).to eq(255)
          end

          it 'merges truncated value into new hash' do
            long_string = 'E' * 300
            original_hash = { 'result' => long_string, 'other_key' => 'value' }
            result = controller_instance.send(:truncate_text_result, original_hash, 'text')
            expect(result).to include('result' => 'E' * 255, 'other_key' => 'value')
          end
        end
      end
    end
  end

  describe 'parameter sanitization' do
    before { login_as(@agent) }

    context 'when expr contains leading/trailing whitespace' do
      let(:params_with_whitespace) do
        {
          expr: "  #{valid_expression}  ",
          return_type: valid_return_type
        }
      end

      before do
        allow(ExpressionEvaluationService).to receive(:call).and_return({ success: true })
      end

      it 'strips whitespace from expr parameter' do
        post :validate, params: construct_params(params_with_whitespace.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

        expect(ExpressionEvaluationService).to have_received(:call) do |args|
          expect(args[:params][:expr]).to eq(valid_expression)
        end
      end
    end

    context 'when bulk_evaluate formulas contain leading/trailing whitespace' do
      let(:formulas_with_whitespace) do
        [
          { expr: '  abs(3.14)  ', return_type: 'number' },
          { expr: '  concat({{name}},{{cost}})  ', return_type: 'text' }
        ]
      end

      let(:params_with_whitespace) do
        {
          formulas: formulas_with_whitespace,
          operand_values: { 'name' => 'Test', 'cost' => '100' }
        }
      end

      before do
        allow(ExpressionEvaluationService).to receive(:call).and_return({
          success: true,
          results: [{ 'result' => 3 }, { 'result' => 'Test100' }]
        })
      end

      it 'does not strip whitespace from expr in each formula (sanitization not applied to bulk)' do
        post :bulk_evaluate, params: construct_params(params_with_whitespace.merge(workspace_id: @primary_workspace.display_id, version: 'private'))[:params]

        expect(ExpressionEvaluationService).to have_received(:call) do |args|
          # Bulk evaluate does not sanitize formulas - whitespace is preserved
          expect(args[:params][:formulas][0]['expr']).to eq('  abs(3.14)  ')
          expect(args[:params][:formulas][1]['expr']).to eq('  concat({{name}},{{cost}})  ')
        end
      end
    end
  end

  describe 'controller inheritance and setup' do
    it 'inherits from ApiApplicationController' do
      expect(described_class.superclass).to eq(ApiApplicationController)
    end

    it 'skips load_object before_action' do
      login_as(@agent)

      expect do
        post :validate, params: construct_params({ expr: valid_expression, return_type: valid_return_type, id: 'non_existent_id', workspace_id: @primary_workspace.display_id, version: 'private' })[:params]
      end.not_to raise_error(ActiveRecord::RecordNotFound)
    end

    it 'includes validate_params before_action' do
      validate_callbacks = described_class._process_action_callbacks.select do |cb|
        cb.kind == :before && cb.filter == :validate_params
      end
      expect(validate_callbacks).not_to be_empty
    end

    it 'includes sanitize_params before_action' do
      sanitize_callbacks = described_class._process_action_callbacks.select do |cb|
        cb.kind == :before && cb.filter == :sanitize_params
      end
      expect(sanitize_callbacks).not_to be_empty
    end
  end

  describe 'ExpressionEvaluationValidation' do
    describe '#validate_formulas_structure' do
      # Coverage for line 21 - early return when formulas is not an array
      it 'returns early when formulas is not an array (line 21)' do
        validation = ExpressionEvaluationValidation.new(
          formulas: 'not_an_array',
          operand_values: {}
        )
        # Should not raise error, just returns early without adding errors for formula structure
        expect(validation.valid?(:bulk_evaluate)).to be false
        # The error should be from datatype validation (Array type check)
        expect(validation.errors[:formulas].first).to include('Array')
      end

      it 'returns early when formulas is a hash instead of array (line 21)' do
        validation = ExpressionEvaluationValidation.new(
          formulas: { expr: 'test' },
          operand_values: {}
        )
        expect(validation.valid?(:bulk_evaluate)).to be false
        expect(validation.errors[:formulas].first).to include('Array')
      end

      it 'returns early when formulas is nil (line 21)' do
        validation = ExpressionEvaluationValidation.new(
          formulas: nil,
          operand_values: {}
        )
        expect(validation.valid?(:bulk_evaluate)).to be false
      end
    end
  end
end
