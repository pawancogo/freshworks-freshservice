# frozen_string_literal: true

require 'spec_helper'
RSpec.describe ExpressionEvaluationService, type: :service do
  let(:service) { described_class.new }
  let(:valid_expression) { "field('subject') == 'Test'" }
  let(:valid_return_type) { 'boolean' }
  let(:valid_operand_values) { { 'subject' => 'Test' } }
  let(:base_validate_url) { Formserv::Config.evalserv_validate_url }
  let(:base_evaluate_url) { Formserv::Config.evalserv_evaluate_url }
  let(:validate_url_weak) { "#{base_validate_url}?type=weak" }
  let(:validate_url_strict) { base_validate_url }
  let(:evaluate_url) { base_evaluate_url }

  before do
    allow(Rails.logger).to receive(:error)
  end

  describe '.call' do
    context 'with validate action' do
      let(:params) { { expr: valid_expression, return_type: valid_return_type } }

      it 'creates new instance and calls instance method' do
        expect_any_instance_of(described_class).to receive(:call).with(action: :validate, params: params)
        described_class.call(action: :validate, params: params)
      end
    end

    context 'with evaluate action' do
      let(:params) { { expr: valid_expression, return_type: valid_return_type, operand_values: valid_operand_values } }

      it 'creates new instance and calls instance method' do
        expect_any_instance_of(described_class).to receive(:call).with(action: :evaluate, params: params)
        described_class.call(action: :evaluate, params: params)
      end
    end

    context 'with invalid action' do
      let(:params) { { expr: valid_expression, return_type: valid_return_type } }

      it 'raises ArgumentError for unknown action' do
        expect { described_class.call(action: :unknown_action, params: params) }.to raise_error(ArgumentError, 'Unknown action: unknown_action')
      end
    end
  end

  describe '#call' do
    let(:params) { { expr: valid_expression, return_type: valid_return_type } }

    context 'with valid actions' do
      [:validate, :evaluate].each do |action|
        context "when action is #{action}" do
          it 'calls execute_expression_request' do
            expect(service).to receive(:execute_expression_request).with(action, params)
            service.call(action: action, params: params)
          end
        end
      end
    end

    context 'with invalid action' do
      it 'raises ArgumentError for unknown action' do
        expect { service.call(action: :invalid, params: params) }.to raise_error(ArgumentError, 'Unknown action: invalid')
      end

      it 'raises ArgumentError for nil action' do
        expect { service.call(action: nil, params: params) }.to raise_error(ArgumentError, 'Unknown action: ')
      end

      it 'raises ArgumentError for unknown_action symbol' do
        expect { service.call(action: :unknown_action, params: params) }.to raise_error(ArgumentError, 'Unknown action: unknown_action')
      end

      it 'raises ArgumentError for string action' do
        expect { service.call(action: 'delete', params: params) }.to raise_error(ArgumentError, 'Unknown action: delete')
      end
    end
  end

  describe '#execute_expression_request' do
    let(:params) { { expr: valid_expression, return_type: valid_return_type } }
    let(:prepared_data) { { expr: valid_expression, return_type: valid_return_type } }
    let(:mock_response) { double('response', status: 200, body: '{"result": true}') }

    before do
      allow(service).to receive(:prepare_formserv_data).with(params).and_return(prepared_data)
      allow(service).to receive(:evalserv_post_method).and_return(mock_response)
    end

    context 'for validate action' do
      it 'prepares data, gets URL, makes request and handles response' do
        expect(service).to receive(:prepare_formserv_data).with(params)
        expect(service).to receive(:get_endpoint_url).with(:validate, prepared_data)
        expect(service).to receive(:evalserv_post_method)
        expect(service).to receive(:handle_response).with(mock_response, :validate, valid_return_type)

        service.send(:execute_expression_request, :validate, params)
      end
    end

    context 'for evaluate action' do
      it 'prepares data, gets URL, makes request and handles response' do
        expect(service).to receive(:prepare_formserv_data).with(params)
        expect(service).to receive(:get_endpoint_url).with(:evaluate, prepared_data)
        expect(service).to receive(:evalserv_post_method)
        expect(service).to receive(:handle_response).with(mock_response, :evaluate, valid_return_type)

        service.send(:execute_expression_request, :evaluate, params)
      end
    end

    context 'when exception occurs' do
      let(:error) { StandardError.new('Service error') }

      before do
        allow(service).to receive(:prepare_formserv_data).and_raise(error)
      end

      it 'logs error and calls handle_service_exception for validate action' do
        expect(Rails.logger).to receive(:error).with('Error in ExpressionEvaluationService for action:: validate, err:: Service error')
        result = service.send(:execute_expression_request, :validate, params)
        expect(result).to eq({
          success: false,
          errors: [{ field: 'expr', message: 'Internal server error', code: 'internal_error' }]
        })
      end

      it 'logs error and calls handle_service_exception for evaluate action' do
        expect(Rails.logger).to receive(:error).with('Error in ExpressionEvaluationService for action:: evaluate, err:: Service error')
        result = service.send(:execute_expression_request, :evaluate, params)
        expect(result).to eq({
          success: false,
          errors: [{ field: 'expr', message: 'Internal server error', code: 'internal_error' }]
        })
      end

      it 'handles different exception types' do
        allow(service).to receive(:prepare_formserv_data).and_raise(RuntimeError.new('Runtime error'))
        expect(Rails.logger).to receive(:error).with('Error in ExpressionEvaluationService for action:: validate, err:: Runtime error')
        result = service.send(:execute_expression_request, :validate, params)
        expect(result).to eq({
          success: false,
          errors: [{ field: 'expr', message: 'Internal server error', code: 'internal_error' }]
        })
      end

      it 'handles exception when evalserv_post_method fails' do
        allow(service).to receive(:prepare_formserv_data).and_return({ expr: 'test', return_type: 'boolean' })
        allow(service).to receive(:get_endpoint_url).and_return(validate_url_weak)
        allow(service).to receive(:evalserv_post_method).and_raise(Faraday::ConnectionFailed.new('Connection failed'))
        expect(Rails.logger).to receive(:error).with('Error in ExpressionEvaluationService for action:: validate, err:: Connection failed')
        result = service.send(:execute_expression_request, :validate, params)
        expect(result).to eq({
          success: false,
          errors: [{ field: 'expr', message: 'Internal server error', code: 'internal_error' }]
        })
      end
    end
  end

  describe '#get_endpoint_url' do
    context 'for validate action' do
      it 'returns validate URL with type=weak when operand_data_types are not sent (lenient typing)' do
        result = service.send(:get_endpoint_url, :validate, { expr: '1', return_type: 'boolean' })
        expect(result).to eq(validate_url_weak)
      end

      it 'returns validate URL without type=weak when operand_data_types is present (strict typing)' do
        payload = { expr: '1', return_type: 'boolean', operand_data_types: { 'cost' => 'decimal' } }
        result = service.send(:get_endpoint_url, :validate, payload)
        expect(result).to eq(validate_url_strict)
      end

      it 'returns weak URL when payload is nil' do
        expect(service.send(:get_endpoint_url, :validate, nil)).to eq(validate_url_weak)
      end
    end

    context 'for evaluate action' do
      it 'returns evaluate URL' do
        result = service.send(:get_endpoint_url, :evaluate)
        expect(result).to eq(evaluate_url)
      end
    end

    context 'for unknown action' do
      it 'returns nil when action is not recognized' do
        result = service.send(:get_endpoint_url, :unknown)
        expect(result).to be_nil
      end

      it 'returns nil for invalid action' do
        result = service.send(:get_endpoint_url, :invalid_action)
        expect(result).to be_nil
      end

      it 'returns nil for nil action' do
        result = service.send(:get_endpoint_url, nil)
        expect(result).to be_nil
      end

      it 'returns nil for string action' do
        result = service.send(:get_endpoint_url, 'validate')
        expect(result).to be_nil
      end
    end
  end

  describe '#handle_service_exception' do
    context 'for validate action' do
      it 'returns error response with internal_error code' do
        result = service.send(:handle_service_exception, :validate)
        expect(result).to eq({
          success: false,
          errors: [{ field: 'expr', message: 'Internal server error', code: 'internal_error' }]
        })
      end
    end

    context 'for evaluate action' do
      it 'returns error response with internal_error code' do
        result = service.send(:handle_service_exception, :evaluate)
        expect(result).to eq({
          success: false,
          errors: [{ field: 'expr', message: 'Internal server error', code: 'internal_error' }]
        })
      end
    end
  end

  describe '#handle_response' do
    context 'when response status is 429 (rate limited)' do
      let(:response) { double('response', status: 429, body: '{}') }

      it 'returns rate limit error for validate action' do
        result = service.send(:handle_response, response, :validate)
        expect(result).to eq({
          success: false,
          errors: [{ field: 'expr', message: 'Rate limiting in evalserv', code: 'rate_limit' }]
        })
      end

      it 'returns rate limit error for evaluate action' do
        result = service.send(:handle_response, response, :evaluate)
        expect(result).to eq({
          success: false,
          errors: [{ field: 'expr', message: 'Rate limiting in evalserv', code: 'rate_limit' }]
        })
      end

      it 'returns early without parsing body when status is 429' do
        response_with_body = double('response', status: 429, body: '{"some": "data"}')
        expect(JSON).not_to receive(:parse)
        result = service.send(:handle_response, response_with_body, :validate)
        expect(result[:success]).to be false
        expect(result[:errors][0][:code]).to eq('rate_limit')
      end
    end

    context 'when response status is not 429' do
      it 'continues processing for status 200' do
        response = double('response', status: 200, body: '{"result": true}')
        result = service.send(:handle_response, response, :validate)
        expect(result[:success]).to be true
      end

      it 'continues processing for status 400' do
        response = double('response', status: 400, body: '{"code": 1001, "field": "expr", "message": "Bad request"}')
        result = service.send(:handle_response, response, :validate)
        expect(result[:success]).to be false
        expect(result[:errors].first['field']).to eq('expr')
        expect(result[:errors].first['code']).to eq(1001)
      end

      it 'continues processing for status 500' do
        response = double('response', status: 500, body: '{"code": 5001, "field": "expr", "message": "Server error"}')
        result = service.send(:handle_response, response, :validate)
        expect(result[:success]).to be false
        expect(result[:errors].first['field']).to eq('expr')
        expect(result[:errors].first['code']).to eq(5001)
      end
    end

    context 'when response status is 200 (success)' do
      let(:response_body) { '{"result": true, "execution_time": 0.05}' }
      let(:response) { double('response', status: 200, body: response_body) }

      context 'for validate action' do
        it 'returns success response' do
          result = service.send(:handle_response, response, :validate)
          expect(result).to eq({ success: true })
        end
      end

      context 'for evaluate action' do
        it 'returns success response with result data' do
          result = service.send(:handle_response, response, :evaluate)
          expect(result).to eq({
            success: true,
            response: { 'result' => true, 'execution_time' => 0.05 }
          })
        end
      end
    end

    context 'when response status is not 200' do
      let(:error_body) { '{"code": 1001, "field": "expr", "message": "Invalid expression"}' }
      let(:response) { double('response', status: 400, body: error_body) }

      it 'returns transformed error response' do
        result = service.send(:handle_response, response, :validate)
        expect(result[:success]).to be false
        expect(result[:errors].first['field']).to eq('expr')
        expect(result[:errors].first['code']).to eq(1001)
        expect(result[:errors].first['message']).to be_present
      end
    end

    context 'when response body is invalid JSON' do
      let(:response) { double('response', status: 200, body: 'invalid json') }

      it 'handles JSON parse error gracefully' do
        result = service.send(:handle_response, response, :validate)
        expect(result).to eq({ success: true })
      end
    end
  end

  describe '#transform_formserv_error' do
    context 'when error code is 1512 and return_type is boolean' do
      let(:error) { { 'code' => 1512, 'field' => 'expr', 'message' => 'Original message' } }

      it 'returns translated message for invalid return type boolean' do
        result = service.send(:transform_formserv_error, error, 'boolean')

        expect(result['field']).to eq('expr')
        expect(result['code']).to eq(1512)
        expect(result['message']).to eq(I18n.t('catalog.category.item.custom_validation.invalid_return_type_boolean'))
      end
    end

    context 'when error code is 1512 but return_type is not boolean' do
      let(:error) { { 'code' => 1512, 'field' => 'expr', 'message' => 'Original message' } }

      it 'returns translated message based on error code' do
        result = service.send(:transform_formserv_error, error, 'text')

        expect(result['field']).to eq('expr')
        expect(result['code']).to eq(1512)
        expect(result['message']).not_to eq(I18n.t('catalog.category.item.custom_validation.invalid_return_type_boolean'))
      end
    end

    context 'when error code is different from 1512' do
      let(:error) { { 'code' => 1001, 'field' => 'expr', 'message' => 'Some error' } }

      it 'returns translated message based on error code' do
        result = service.send(:transform_formserv_error, error, 'boolean')

        expect(result['field']).to eq('expr')
        expect(result['code']).to eq(1001)
        expect(result['message']).not_to eq(I18n.t('catalog.category.item.custom_validation.invalid_return_type_boolean'))
      end
    end

    context 'when field is not present in error' do
      let(:error) { { 'code' => 1001, 'message' => 'Some error' } }

      it 'defaults field to expr' do
        result = service.send(:transform_formserv_error, error, 'boolean')

        expect(result['field']).to eq('expr')
      end
    end
  end

  describe '#boolean_return_type_error?' do
    it 'returns true when error code is 1512 and return_type is boolean' do
      result = service.send(:boolean_return_type_error?, 1512, 'boolean')
      expect(result).to be true
    end

    it 'returns false when error code is 1512 but return_type is not boolean' do
      result = service.send(:boolean_return_type_error?, 1512, 'text')
      expect(result).to be false
    end

    it 'returns false when error code is not 1512 but return_type is boolean' do
      result = service.send(:boolean_return_type_error?, 1001, 'boolean')
      expect(result).to be false
    end

    it 'returns false when both error code and return_type do not match' do
      result = service.send(:boolean_return_type_error?, 1001, 'text')
      expect(result).to be false
    end

    it 'returns false when return_type is nil' do
      result = service.send(:boolean_return_type_error?, 1512, nil)
      expect(result).to be false
    end
  end

  describe '#prepare_formserv_data' do
    let(:params) do
      {
        expr: "  field('subject') == 'Test'  ",
        return_type: valid_return_type,
        operand_values: { 'subject' => 'Test Value', 'normal_key' => 'Normal Value' }
      }
    end

    before do
      allow(service).to receive(:sanitize_expression).and_call_original
      allow(service).to receive(:resolve_operand_placeholders).and_call_original
      allow(service).to receive(:convert_placeholder_format).and_call_original
    end

    it 'prepares data with sanitized expression and return type' do
      result = service.send(:prepare_formserv_data, params)

      expect(result[:expr]).to be_present
      expect(result[:return_type]).to eq(valid_return_type)
      expect(result[:operand_values]).to be_present
    end

    it 'calls sanitize_expression on expr' do
      expect(service).to receive(:sanitize_expression).with(params[:expr])
      service.send(:prepare_formserv_data, params)
    end

    it 'calls resolve_operand_placeholders when operand_values present' do
      expect(service).to receive(:resolve_operand_placeholders).with(params[:expr], params[:operand_values])
      service.send(:prepare_formserv_data, params)
    end

    it 'calls convert_placeholder_format on the data' do
      expect(service).to receive(:convert_placeholder_format)
      service.send(:prepare_formserv_data, params)
    end

    context 'when operand_values is not present' do
      let(:params_without_operands) { { expr: valid_expression, return_type: valid_return_type } }

      it 'does not include operand_values in result' do
        result = service.send(:prepare_formserv_data, params_without_operands)
        expect(result).not_to have_key(:operand_values)
      end
    end

    context 'when operand_data_types is present' do
      let(:params_with_types) do
        {
          expr: valid_expression,
          return_type: valid_return_type,
          operand_data_types: { 'n1' => 'number', 'n2' => 'text' }
        }
      end

      it 'includes operand_data_types in prepared payload' do
        result = service.send(:prepare_formserv_data, params_with_types)
        expect(result[:operand_data_types]).to eq({ 'n1' => 'number', 'n2' => 'text' })
      end
    end

    context 'when cast_operand_types is explicitly false (controller disables casting)' do
      let(:params_without_cast) do
        {
          expr: valid_expression,
          return_type: valid_return_type,
          cast_operand_types: false
        }
      end

      it 'does not include cast_operand_types in payload' do
        result = service.send(:prepare_formserv_data, params_without_cast)
        expect(result).not_to have_key(:cast_operand_types)
      end
    end

    context 'when cast_operand_types is passed explicitly' do
      let(:params_with_cast) do
        {
          expr: valid_expression,
          return_type: valid_return_type,
          cast_operand_types: { 'text' => %w[number boolean] }
        }
      end

      it 'includes the given cast_operand_types' do
        result = service.send(:prepare_formserv_data, params_with_cast)
        expect(result[:cast_operand_types]).to eq({ 'text' => %w[number boolean] })
      end
    end

    context 'when cast_operand_types key is omitted' do
      let(:params_no_cast_key) do
        { expr: valid_expression, return_type: valid_return_type }
      end

      it 'defaults to DEFAULT_CAST_OPERAND_TYPES' do
        result = service.send(:prepare_formserv_data, params_no_cast_key)
        expect(result[:cast_operand_types]).to eq(described_class::DEFAULT_CAST_OPERAND_TYPES)
      end
    end
  end

  describe '#resolve_operand_placeholders' do
    let(:expr) { "field('{{subject}}') == '{{priority}}'" }
    let(:operand_values) do
      {
        '{{subject}}' => 'Test Subject',
        '{{priority}}' => 'High',
        'normal_key' => 'Normal Value'
      }
    end

    it 'removes braces from keys with braces' do
      result = service.send(:resolve_operand_placeholders, expr, operand_values)

      expect(result).to eq({
        'subject' => 'Test Subject',
        'priority' => 'High',
        'normal_key' => 'Normal Value'
      })
    end

    it 'handles keys without braces' do
      operand_values_mixed = { 'subject' => 'Test', 'priority' => 'High' }
      result = service.send(:resolve_operand_placeholders, expr, operand_values_mixed)

      expect(result).to eq({
        'subject' => 'Test',
        'priority' => 'High'
      })
    end

    it 'handles ticket field placeholders correctly' do
      ticket_expr = 'concat({{ticket.id}}, {{ticket.subject}})'
      ticket_operands = {
        '{{ticket.id}}' => '123',
        '{{ticket.subject}}' => 'test'
      }
      result = service.send(:resolve_operand_placeholders, ticket_expr, ticket_operands)

      expect(result).to eq({
        'ticket.id' => '123',
        'ticket.subject' => 'test'
      })
    end
  end

  describe '#convert_placeholder_format' do
    let(:data) do
      {
        expr: +"field('{{subject}}') == '{{priority}}' && '{{description}}' contains 'test'",
        return_type: 'boolean'
      }
    end

    it 'converts all placeholder formats according to REPLACE_BRACES' do
      service.send(:convert_placeholder_format, data)
      expect(data[:expr]).to include('#{')
      expect(data[:expr]).to include('}')
      expect(data[:expr]).not_to include('{{')
      expect(data[:expr]).not_to include('}}')
    end

    it 'handles quoted braces' do
      data[:expr] = +"field('{{subject}}') == 'test'"
      service.send(:convert_placeholder_format, data)
      expect(data[:expr]).to eq("field(\#{subject}) == 'test'")
    end

    it 'handles frozen strings by creating a duplicate' do
      frozen_data = {
        expr: "field('{{subject}}') == 'test'".freeze, # Explicitly freeze the string
        return_type: 'boolean'
      }
      expect(frozen_data[:expr]).to be_frozen
      expect { service.send(:convert_placeholder_format, frozen_data) }.not_to raise_error
      expect(frozen_data[:expr]).to eq("field(\#{subject}) == 'test'")
      expect(frozen_data[:expr]).not_to be_frozen
    end

    context 'when data[:expr] is nil' do
      it 'returns early without processing' do
        data_without_expr = { return_type: 'boolean' }
        result = service.send(:convert_placeholder_format, data_without_expr)
        expect(result).to be_nil
        expect(data_without_expr[:expr]).to be_nil
      end
    end

    context 'when data[:expr] is empty string' do
      it 'processes empty string' do
        data_with_empty_expr = { expr: '', return_type: 'boolean' }
        expect { service.send(:convert_placeholder_format, data_with_empty_expr) }.not_to raise_error
        expect(data_with_empty_expr[:expr]).to eq('')
      end
    end

    context 'when data[:expr] is blank' do
      it 'processes blank string' do
        data_with_blank_expr = { expr: '   ', return_type: 'boolean' }
        expect { service.send(:convert_placeholder_format, data_with_blank_expr) }.not_to raise_error
        expect(data_with_blank_expr[:expr]).to eq('   ')
      end
    end
  end

  describe '#sanitize_expression' do
    context 'when expression is blank' do
      it 'returns nil unchanged when expression is nil' do
        result = service.send(:sanitize_expression, nil)
        expect(result).to be_nil
      end

      it 'returns empty string unchanged when expression is empty' do
        result = service.send(:sanitize_expression, '')
        expect(result).to eq('')
      end

      it 'returns whitespace string unchanged when expression is only spaces' do
        result = service.send(:sanitize_expression, '   ')
        expect(result).to eq('   ')
      end

      it 'returns tab string unchanged when expression is only tabs' do
        result = service.send(:sanitize_expression, "\t\t")
        expect(result).to eq("\t\t")
      end

      it 'returns newline string unchanged when expression is only newlines' do
        result = service.send(:sanitize_expression, "\n\n")
        expect(result).to eq("\n\n")
      end

      it 'does not process blank expressions' do
        # Verify that escape_quotes is not called for blank values
        expect(service).not_to receive(:escape_quotes)
        service.send(:sanitize_expression, nil)
      end
    end

    context 'when expression contains special characters' do
      let(:expression_with_quotes) { %Q{field('subject') == "Test's value" && 1 < 2 & 3 > 1} }

      it 'escapes quotes and HTML entities' do
        result = service.send(:sanitize_expression, expression_with_quotes)
        expect(result).not_to include('"')
        expect(result).to include("'")
      end
    end

    context 'when expression contains HTML entities' do
      let(:expression_with_entities) { "field('subject') == '&lt;Test&gt;' &amp;&amp; 1 &lt; 2" }

      it 'processes HTML entities correctly' do
        result = service.send(:sanitize_expression, expression_with_entities)
        expect(result).to include('&lt;Test&gt;')
        expect(result).to include('&amp;&amp;')
        expect(result).to include('1 &lt; 2')
      end
    end
  end

  describe '#escape_quotes' do
    let(:expression) { %Q{field('test') == "value" && 1 < 2 & 3 > 1} }

    it 'escapes special characters according to allowed_attrs mapping' do
      result = service.send(:escape_quotes, expression)
      expect(result).to include('&apos;') # single quote
      expect(result).to include('&quot;') # double quote
      expect(result).to include('&lt;')   # less than
      expect(result).to include('&gt;')   # greater than
      expect(result).to include('&amp;')  # ampersand
    end
  end

  describe 'integration with external service' do
    let(:params) { { expr: valid_expression, return_type: valid_return_type } }

    context 'when evalserv responds successfully' do
      before do
        stub_request(:post, validate_url_weak)
          .to_return(status: 200, body: '{"valid": true}', headers: { 'Content-Type' => 'application/json' })
      end

      it 'makes actual HTTP request and returns success' do
        result = described_class.call(action: :validate, params: params)
        expect(result[:success]).to be true
      end

      it 'posts to strict validate URL (no type=weak) when operand_data_types is present' do
        stub_request(:post, validate_url_strict)
          .to_return(status: 200, body: '{"valid": true}', headers: { 'Content-Type' => 'application/json' })
        strict_params = params.merge(operand_data_types: { 'n' => 'number' })
        result = described_class.call(action: :validate, params: strict_params)
        expect(result[:success]).to be true
      end
    end

    context 'when evalserv responds with error' do
      before do
        stub_request(:post, validate_url_weak)
          .to_return(status: 400, body: '{"code": 1001, "field": "expr", "message": "Invalid expression syntax"}', headers: { 'Content-Type' => 'application/json' })
      end

      it 'makes actual HTTP request and returns transformed error' do
        result = described_class.call(action: :validate, params: params)
        expect(result[:success]).to be false
        expect(result[:errors].first['field']).to eq('expr')
        expect(result[:errors].first['code']).to eq(1001)
        expect(result[:errors].first['message']).to be_present
      end
    end

    context 'when evalserv responds with rate limit' do
      before do
        stub_request(:post, validate_url_weak)
          .to_return(status: 429, body: '{}', headers: { 'Content-Type' => 'application/json' })
      end

      it 'handles rate limiting correctly' do
        result = described_class.call(action: :validate, params: params)
        expect(result[:success]).to be false
        expect(result[:errors]).to include({ field: 'expr', message: 'Rate limiting in evalserv', code: 'rate_limit' })
      end
    end

    context 'with complex expression validation' do
      let(:complex_validate_params) do
        {
          expr: 'concat({{ticket.id}}, {{ticket.subject}})',
          return_type: 'text'
        }
      end

      before do
        stub_request(:post, validate_url_weak)
          .to_return(status: 200, body: '{"valid": true}', headers: { 'Content-Type' => 'application/json' })
      end

      it 'validates complex expressions with placeholders correctly' do
        result = described_class.call(action: :validate, params: complex_validate_params)

        expect(result[:success]).to be true
      end

      it 'transforms expression for validation request' do
        request_body = nil
        stub_request(:post, validate_url_weak)
          .with { |request| request_body = JSON.parse(request.body); true }
          .to_return(status: 200, body: '{"valid": true}', headers: { 'Content-Type' => 'application/json' })

        described_class.call(action: :validate, params: complex_validate_params)

        expect(request_body['expr']).to eq("concat(\#{ticket.id}, \#{ticket.subject})")
        expect(request_body['return_type']).to eq('text')
        expect(request_body).not_to have_key('operand_values') # Not needed for validation
      end
    end

    context 'when evalserv is unreachable' do
      before do
        stub_request(:post, validate_url_weak).to_raise(Faraday::ConnectionFailed.new('Connection failed'))
      end

      it 'handles connection errors gracefully' do
        result = described_class.call(action: :validate, params: params)
        expect(result[:success]).to be false
        expect(result[:errors]).to include({ field: 'expr', message: 'Internal server error', code: 'internal_error' })
      end
    end

    context 'when evalserv times out' do
      before do
        stub_request(:post, validate_url_weak).to_raise(Faraday::TimeoutError.new('Request timeout'))
      end

      it 'handles timeout errors gracefully' do
        result = described_class.call(action: :validate, params: params)
        expect(result[:success]).to be false
        expect(result[:errors]).to include({ field: 'expr', message: 'Internal server error', code: 'internal_error' })
      end
    end
  end

  describe 'evaluate action integration' do
    let(:params) { { expr: valid_expression, return_type: valid_return_type, operand_values: valid_operand_values } }
    let(:evaluation_result) { { 'result' => true, 'execution_time' => 0.05 } }

    context 'when evalserv evaluates successfully' do
      before do
        stub_request(:post, evaluate_url)
          .to_return(status: 200, body: evaluation_result.to_json, headers: { 'Content-Type' => 'application/json' })
      end

      it 'returns evaluation result' do
        result = described_class.call(action: :evaluate, params: params)
        expect(result[:success]).to be true
        expect(result[:response]).to eq(evaluation_result)
      end
    end

    context 'when evalserv evaluation fails' do
      before do
        stub_request(:post, evaluate_url)
          .to_return(status: 400, body: '{"code": 1002, "field": "expr", "message": "Evaluation failed"}', headers: { 'Content-Type' => 'application/json' })
      end

      it 'returns transformed evaluation error' do
        result = described_class.call(action: :evaluate, params: params)
        expect(result[:success]).to be false
        expect(result[:errors].first['field']).to eq('expr')
        expect(result[:errors].first['code']).to eq(1002)
        expect(result[:errors].first['message']).to be_present
      end
    end

    context 'with complex expression and operand values' do
      let(:complex_params) do
        {
          expr: 'concat({{ticket.id}}, {{ticket.subject}})',
          return_type: 'text',
          operand_values: {
            '{{ticket.id}}' => '123',
            '{{ticket.subject}}' => 'test'
          }
        }
      end
      let(:complex_evaluation_result) { { 'result' => '123test', 'execution_time' => 0.03 } }

      before do
        stub_request(:post, evaluate_url)
          .to_return(status: 200, body: complex_evaluation_result.to_json, headers: { 'Content-Type' => 'application/json' })
      end

      it 'processes complex expressions with placeholder operands correctly' do
        result = described_class.call(action: :evaluate, params: complex_params)

        expect(result[:success]).to be true
        expect(result[:response]).to eq(complex_evaluation_result)
      end

      it 'transforms expression placeholders and operand keys correctly' do
        service = described_class.new
        prepared_data = service.send(:prepare_formserv_data, complex_params)

        expect(prepared_data[:expr]).to eq("concat(\#{ticket.id}, \#{ticket.subject})")
        expect(prepared_data[:return_type]).to eq('text')

        expect(prepared_data[:operand_values]).to eq({
          'ticket.id' => '123',
          'ticket.subject' => 'test'
        })
      end

      it 'makes correct HTTP request with transformed data' do
        request_body = nil
        stub_request(:post, evaluate_url)
          .with { |request| request_body = JSON.parse(request.body); true }
          .to_return(status: 200, body: complex_evaluation_result.to_json, headers: { 'Content-Type' => 'application/json' })

        described_class.call(action: :evaluate, params: complex_params)

        expect(request_body['expr']).to eq("concat(\#{ticket.id}, \#{ticket.subject})")
        expect(request_body['return_type']).to eq('text')
        expect(request_body['operand_values']).to eq({
          'ticket.id' => '123',
          'ticket.subject' => 'test'
        })
      end
    end
  end

  describe 'constants and includes' do
    it 'includes required modules' do
      expect(described_class.included_modules).to include(ActsAs::Form::EvalservHttpMethods)
      expect(described_class.included_modules).to include(Formserv::Common::ServiceHelperMethods)
    end

    it 'defines REPLACE_BRACES constant' do
      expect(described_class::REPLACE_BRACES).to eq({
        "'{{" => '#{',
        "}}'" => '}',
        '{{' => '#{',
        '}}' => '}'
      })
    end
  end

  describe 'edge cases and error handling' do
    context 'when prepare_formserv_data receives nil params' do
      it 'handles nil gracefully' do
        result = service.send(:prepare_formserv_data, {})
        expect(result).to have_key(:expr)
        expect(result).to have_key(:return_type)
      end
    end

    context 'when resolve_operand_placeholders receives empty values' do
      it 'handles empty operand_values' do
        result = service.send(:resolve_operand_placeholders, 'expr', {})
        expect(result).to eq({})
      end
    end

    context 'when convert_placeholder_format receives malformed expression' do
      let(:data) { { expr: +'malformed{{expression', return_type: 'text' } }

      it 'handles malformed expressions without error' do
        expect { service.send(:convert_placeholder_format, data) }.not_to raise_error
      end
    end

    context 'when sanitize_expression receives very long expression' do
      let(:long_expression) { 'field(subject) == ' + 'a' * 10000 }

      it 'handles long expressions' do
        result = service.send(:sanitize_expression, long_expression)
        expect(result).to be_a(String)
        expect(result.length).to be > 1000
      end
    end
  end

  describe 'bulk_evaluate action' do
    let(:bulk_evaluate_url) { Formserv::Config.evalserv_bulk_evaluate_url }
    let(:formulas) do
      [
        {
          expr: '{{cf_quantity}} * {{cost}}',
          return_type: 'decimal'
        },
        {
          expr: 'concat({{name}}, " - Item")',
          return_type: 'text'
        }
      ]
    end
    let(:operand_values) { { 'cf_quantity' => 5, 'cost' => 100.0, 'name' => 'Laptop' } }
    let(:bulk_params) { { formulas: formulas, operand_values: operand_values } }

    describe '#call with bulk_evaluate action' do
      it 'calls execute_bulk_evaluate_request' do
        expect(service).to receive(:execute_bulk_evaluate_request).with(bulk_params)
        service.call(action: :bulk_evaluate, params: bulk_params)
      end
    end

    describe '#execute_bulk_evaluate_request' do
      let(:prepared_data) do
        {
          formulas: [
            { expression: '#{cf_quantity} * #{cost}', return_type: 'decimal' },
            { expression: 'concat(#{name}, " - Item")', return_type: 'text' }
          ],
          inputs: [{ 'cf_quantity' => 5, 'cost' => 100.0, 'name' => 'Laptop' }],
          cast_operand_types: {}
        }
      end
      let(:mock_response) { double('response', status: 200, body: '{"results": [[{"result": 500.0}, {"result": "Laptop - Item"}]]}') }

      before do
        allow(service).to receive(:prepare_bulk_formserv_data).with(bulk_params).and_return(prepared_data)
        allow(service).to receive(:evalserv_post_method).and_return(mock_response)
      end

      it 'prepares data, gets URL, makes request and handles response' do
        expect(service).to receive(:prepare_bulk_formserv_data).with(bulk_params)
        expect(service).to receive(:get_endpoint_url).with(:bulk_evaluate).and_return(bulk_evaluate_url)
        expect(service).to receive(:evalserv_post_method).with(bulk_evaluate_url, prepared_data)
        expect(service).to receive(:handle_bulk_response).with(mock_response)

        service.send(:execute_bulk_evaluate_request, bulk_params)
      end

      context 'when exception occurs' do
        before do
          allow(service).to receive(:prepare_bulk_formserv_data).and_raise(StandardError, 'Test error')
        end

        it 'handles exception and returns error response' do
          result = service.send(:execute_bulk_evaluate_request, bulk_params)
          expect(result[:success]).to be false
          expect(result[:errors]).to include({ field: 'expr', message: 'Internal server error', code: 'internal_error' })
        end
      end
    end

    describe '#prepare_bulk_formserv_data' do
      it 'transforms formulas into evalserv format' do
        result = service.send(:prepare_bulk_formserv_data, bulk_params)

        expect(result[:formulas]).to be_an(Array)
        expect(result[:formulas].length).to eq(2)
        expect(result[:formulas][0]).to eq({ expression: '#{cf_quantity} * #{cost}', return_type: 'decimal' })
        expect(result[:formulas][1]).to eq({ expression: "concat(\#{name}, ' - Item')", return_type: 'text' })
      end

      it 'uses operand_values from params as input' do
        result = service.send(:prepare_bulk_formserv_data, bulk_params)

        expect(result[:inputs]).to be_an(Array)
        expect(result[:inputs].length).to eq(1)
        expect(result[:inputs][0]).to eq(operand_values)
      end

      it 'includes cast_operand_types for text conversion' do
        result = service.send(:prepare_bulk_formserv_data, bulk_params)

        expect(result[:cast_operand_types]).to eq({ 'text' => %w[number boolean] })
      end

      context 'with empty formulas' do
        it 'returns empty formulas with operand_values as input' do
          params = { formulas: [], operand_values: { 'cost' => 50.0 } }
          result = service.send(:prepare_bulk_formserv_data, params)

          expect(result[:formulas]).to eq([])
          expect(result[:inputs]).to eq([{ 'cost' => 50.0 }])
        end
      end

      context 'with no operand_values' do
        it 'returns empty hash as input' do
          params = { formulas: formulas }
          result = service.send(:prepare_bulk_formserv_data, params)

          expect(result[:formulas].length).to eq(2)
          expect(result[:inputs]).to eq([{}])
        end
      end

      context 'when cast_operand_types is explicitly false (caller suppresses casting)' do
        it 'omits cast_operand_types from the bulk payload (covers the unless-cast.nil? else branch)' do
          params = bulk_params.merge(cast_operand_types: false)
          result = service.send(:prepare_bulk_formserv_data, params)

          expect(result).not_to have_key(:cast_operand_types)
          expect(result[:formulas].length).to eq(2)
          expect(result[:inputs]).to eq([operand_values])
        end
      end

      context 'when cast_operand_types is provided explicitly' do
        it 'echoes the supplied cast_operand_types back into the payload' do
          custom_cast = { 'text' => %w[number] }
          result = service.send(:prepare_bulk_formserv_data, bulk_params.merge(cast_operand_types: custom_cast))
          expect(result[:cast_operand_types]).to eq(custom_cast)
        end
      end
    end

    describe '#handle_bulk_response' do
      context 'with successful response' do
        let(:response_body) { '{"results": [[{"result": 500.0}, {"result": "Laptop - Item"}]]}' }
        let(:response) { double('response', status: 200, body: response_body) }

        it 'returns success with flattened results' do
          result = service.send(:handle_bulk_response, response)

          expect(result[:success]).to be true
          expect(result[:results]).to eq([{ 'result' => 500.0 }, { 'result' => 'Laptop - Item' }])
        end
      end

      context 'with rate limiting response' do
        let(:headers) { { 'retry-after' => '30' } }
        let(:response) { double('response', status: 429, body: '{}', headers: headers) }

        it 'returns rate limit error' do
          result = service.send(:handle_bulk_response, response)

          expect(result[:success]).to be false
          expect(result[:errors]).to include({ field: 'expr', message: 'Rate limiting in evalserv', code: 'rate_limit' })
        end

        it 'returns retry_after_seconds from Retry-After header' do
          result = service.send(:handle_bulk_response, response)

          expect(result[:retry_after_seconds]).to eq(30)
        end

        context 'when Retry-After header is absent' do
          let(:headers) { {} }

          it 'returns nil for retry_after_seconds' do
            result = service.send(:handle_bulk_response, response)

            expect(result[:retry_after_seconds]).to be_nil
          end
        end
      end

      context 'with error response' do
        let(:response_body) { '{"error": "Invalid formula"}' }
        let(:response) { double('response', status: 400, body: response_body) }

        it 'returns error' do
          result = service.send(:handle_bulk_response, response)

          expect(result[:success]).to be false
          expect(result[:errors]).to include({ 'error' => 'Invalid formula' })
        end
      end

      context 'with malformed JSON response' do
        let(:response) { double('response', status: 200, body: 'invalid json') }

        it 'handles parse error gracefully' do
          result = service.send(:handle_bulk_response, response)

          expect(result[:success]).to be false
        end
      end

      context 'with empty results' do
        let(:response_body) { '{"results": []}' }
        let(:response) { double('response', status: 200, body: response_body) }

        it 'returns empty array' do
          result = service.send(:handle_bulk_response, response)

          expect(result[:success]).to be true
          expect(result[:results]).to eq([])
        end
      end
    end
  end

  describe 'bulk_evaluate action integration' do
    let(:bulk_evaluate_url) { Formserv::Config.evalserv_bulk_evaluate_url }
    let(:formulas) do
      [
        {
          expr: '{{cf_quantity}} * {{cost}}',
          return_type: 'decimal'
        },
        {
          expr: 'concat({{name}}, " - ", {{category_name}})',
          return_type: 'text'
        }
      ]
    end
    let(:operand_values) { { 'cf_quantity' => 3, 'cost' => 100.0, 'name' => 'Laptop', 'category_name' => 'Hardware' } }
    let(:bulk_params) { { formulas: formulas, operand_values: operand_values } }
    let(:bulk_result) do
      {
        'results' => [
          [
            { 'result' => 300.0 },
            { 'result' => 'Laptop - Hardware' }
          ]
        ]
      }
    end

    context 'when evalserv evaluates successfully' do
      before do
        stub_request(:post, bulk_evaluate_url)
          .to_return(status: 200, body: bulk_result.to_json, headers: { 'Content-Type' => 'application/json' })
      end

      it 'returns bulk evaluation results' do
        result = described_class.call(action: :bulk_evaluate, params: bulk_params)
        expect(result[:success]).to be true
        expect(result[:results]).to eq([
          { 'result' => 300.0 },
          { 'result' => 'Laptop - Hardware' }
        ])
      end

      it 'sends correctly formatted request to evalserv' do
        request_body = nil
        stub_request(:post, bulk_evaluate_url)
          .with { |request| request_body = JSON.parse(request.body); true }
          .to_return(status: 200, body: bulk_result.to_json, headers: { 'Content-Type' => 'application/json' })

        described_class.call(action: :bulk_evaluate, params: bulk_params)

        expect(request_body['formulas']).to be_an(Array)
        expect(request_body['formulas'].length).to eq(2)
        expect(request_body['formulas'][0]['expression']).to eq('#{cf_quantity} * #{cost}')
        expect(request_body['formulas'][1]['expression']).to eq("concat(\#{name}, ' - ', \#{category_name})")
        expect(request_body['inputs']).to eq([
          { 'cf_quantity' => 3, 'cost' => 100.0, 'name' => 'Laptop', 'category_name' => 'Hardware' }
        ])
        expect(request_body['cast_operand_types']).to eq({ 'text' => %w[number boolean] })
      end
    end

    context 'when evalserv responds with error' do
      before do
        stub_request(:post, bulk_evaluate_url)
          .to_return(status: 400, body: '{"error": "Invalid expression"}', headers: { 'Content-Type' => 'application/json' })
      end

      it 'returns error response' do
        result = described_class.call(action: :bulk_evaluate, params: bulk_params)
        expect(result[:success]).to be false
        expect(result[:errors]).to include({ 'error' => 'Invalid expression' })
      end
    end

    context 'when evalserv responds with rate limit' do
      before do
        stub_request(:post, bulk_evaluate_url)
          .to_return(status: 429, body: '{}', headers: { 'Content-Type' => 'application/json', 'Retry-After' => '45' })
      end

      it 'handles rate limiting correctly' do
        result = described_class.call(action: :bulk_evaluate, params: bulk_params)
        expect(result[:success]).to be false
        expect(result[:errors]).to include({ field: 'expr', message: 'Rate limiting in evalserv', code: 'rate_limit' })
      end

      it 'returns retry_after_seconds from the Retry-After header' do
        result = described_class.call(action: :bulk_evaluate, params: bulk_params)
        expect(result[:retry_after_seconds]).to eq(45)
      end
    end

    context 'when evalserv is unreachable' do
      before do
        stub_request(:post, bulk_evaluate_url).to_raise(Faraday::ConnectionFailed.new('Connection failed'))
      end

      it 'handles connection errors gracefully' do
        result = described_class.call(action: :bulk_evaluate, params: bulk_params)
        expect(result[:success]).to be false
        expect(result[:errors]).to include({ field: 'expr', message: 'Internal server error', code: 'internal_error' })
      end
    end

    context 'with single formula' do
      let(:single_formula) do
        [
          {
            expr: '{{cf_quantity}} > 5',
            return_type: 'boolean'
          }
        ]
      end
      let(:single_operand_values) { { 'cf_quantity' => 10 } }
      let(:single_result) { { 'results' => [[{ 'result' => true }]] } }

      before do
        stub_request(:post, bulk_evaluate_url)
          .to_return(status: 200, body: single_result.to_json, headers: { 'Content-Type' => 'application/json' })
      end

      it 'handles single formula correctly' do
        result = described_class.call(action: :bulk_evaluate, params: { formulas: single_formula, operand_values: single_operand_values })
        expect(result[:success]).to be true
        expect(result[:results]).to eq([{ 'result' => true }])
      end
    end

    context 'with many formulas (5+)' do
      let(:many_formulas) do
        Array.new(5) do |i|
          {
            expr: "{{value}} + #{i}",
            return_type: 'decimal'
          }
        end
      end
      let(:many_operand_values) { { 'value' => 10 } }
      let(:many_results) do
        {
          'results' => [
            Array.new(5) { |i| { 'result' => 10 + i } }
          ]
        }
      end

      before do
        stub_request(:post, bulk_evaluate_url)
          .to_return(status: 200, body: many_results.to_json, headers: { 'Content-Type' => 'application/json' })
      end

      it 'handles multiple formulas efficiently' do
        result = described_class.call(action: :bulk_evaluate, params: { formulas: many_formulas, operand_values: many_operand_values })
        expect(result[:success]).to be true
        expect(result[:results].length).to eq(5)
        expect(result[:results].map { |r| r['result'] }).to eq([10, 11, 12, 13, 14])
      end
    end

    context 'with nil operand_values' do
      let(:formulas_without_operands) do
        [
          { expr: '1 + 1', return_type: 'decimal' },
          { expr: '2 * 2', return_type: 'decimal' }
        ]
      end
      let(:nil_operands_results) do
        {
          'results' => [
            [{ 'result' => 2 }, { 'result' => 4 }]
          ]
        }
      end

      before do
        stub_request(:post, bulk_evaluate_url)
          .to_return(status: 200, body: nil_operands_results.to_json, headers: { 'Content-Type' => 'application/json' })
      end

      it 'handles nil operand_values gracefully' do
        result = described_class.call(action: :bulk_evaluate, params: { formulas: formulas_without_operands, operand_values: nil })
        expect(result[:success]).to be true
        expect(result[:results].length).to eq(2)
        expect(result[:results].map { |r| r['result'] }).to eq([2, 4])
      end
    end
  end
end
