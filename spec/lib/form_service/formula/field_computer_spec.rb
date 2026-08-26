# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FormService::Formula::FieldComputer, type: :unit do
  include ::Catalog::ItemHelper

  let(:category) { create_service_category }

  # Helper to create adapter from catalog item
  def create_adapter(item)
    FormService::Formula::Adapters::CatalogItemAdapter.new(item)
  end

  before do
    # Stub feature flags for formula fields
    allow_any_instance_of(Account).to receive(:features_included?).and_call_original
    allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
    allow_any_instance_of(Account).to receive(:feature_flag_list).and_call_original
    allow_any_instance_of(Account).to receive(:feature_flag_list).and_return(['itsm_sr_new_fields'])
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  describe '#compute_with_operands' do
    context 'with text formula field' do
      let(:catalog_item) do
        item = create_catalog_item(category, name: 'Test Item')
        add_text_formula_field(item, "concat({{name}}, ' - Item')")
        item.reload
        item
      end

      it 'computes formula and returns result' do
        operand_values = { 'name' => 'Test Item' }

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: true, results: [{ 'result' => 'Test Item - Item' }] }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: operand_values
        )

        results = computer.compute_with_operands
        expect(results).to be_a(Hash)

        formula_field = catalog_item.flat_fields.find(&:formula_field?)
        expect(results[formula_field.column_name]).to eq('Test Item - Item')
      end

      it 'truncates text formula result to 255 characters' do
        long_string = 'A' * 300 # 300 characters
        operand_values = { 'name' => long_string }

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: true, results: [{ 'result' => long_string }] }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: operand_values
        )

        results = computer.compute_with_operands
        formula_field = catalog_item.flat_fields.find(&:formula_field?)

        # Should be truncated to 255 characters (same as custom_text field limit)
        expect(results[formula_field.column_name]).to eq('A' * 255)
        expect(results[formula_field.column_name].length).to eq(255)
      end
    end

    context 'with decimal formula field' do
      let(:catalog_item) do
        item = create_catalog_item(category)
        add_number_field(item, 'quantity')
        add_number_field(item, 'price')
        add_decimal_formula_field(item, "{{cf_quantity}} * {{cf_price}}")
        item.reload
        item
      end

      it 'computes decimal formula correctly' do
        operand_values = { 'cf_quantity' => 5, 'cf_price' => 10.5 }

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: true, results: [{ 'result' => 52.5 }] }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: operand_values
        )

        results = computer.compute_with_operands
        expect(results).to be_a(Hash)

        formula_field = catalog_item.flat_fields.find(&:formula_field?)
        expect(results[formula_field.column_name]).to eq(52.5)
      end
    end

    context 'with boolean formula field' do
      let(:catalog_item) do
        item = create_catalog_item(category)
        add_number_field(item, 'age')
        add_boolean_formula_field(item, "{{cf_age}} > 18")
        item.reload
        item
      end

      it 'computes boolean formula correctly' do
        operand_values = { 'cf_age' => 25 }

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: true, results: [{ 'result' => true }] }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: operand_values
        )

        results = computer.compute_with_operands
        expect(results).to be_a(Hash)

        formula_field = catalog_item.flat_fields.find(&:formula_field?)
        expect(results[formula_field.column_name]).to be true
      end
    end

    context 'with date formula field (date_only: true)' do
      let(:catalog_item) do
        item = create_catalog_item(category)
        add_date_formula_field(item, "'2024-09-10'")
        item.reload
        item
      end

      it 'computes date formula with date return type' do
        operand_values = {}

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: hash_including(formulas: array_including(hash_including(return_type: 'date')))
        ).and_return(
          { success: true, results: [{ 'result' => '2024-09-10' }] }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: operand_values
        )

        results = computer.compute_with_operands
        expect(results).to be_a(Hash)

        formula_field = catalog_item.flat_fields.find(&:formula_field?)
        expect(results[formula_field.column_name]).to eq('2024-09-10')
      end
    end

    context 'with datetime formula field (date_only not set)' do
      let(:catalog_item) do
        item = create_catalog_item(category)
        add_datetime_formula_field(item, "'2024-09-10T10:30:00Z'")
        item.reload
        item
      end

      it 'computes datetime formula with date_time return type' do
        operand_values = {}

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: hash_including(formulas: array_including(hash_including(return_type: 'date_time')))
        ).and_return(
          { success: true, results: [{ 'result' => '2024-09-10T10:30:00Z' }] }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: operand_values
        )

        results = computer.compute_with_operands
        expect(results).to be_a(Hash)

        formula_field = catalog_item.flat_fields.find(&:formula_field?)
        expect(results[formula_field.column_name]).to eq('2024-09-10T10:30:00Z')
      end
    end

    context 'with item field operands' do
      let(:catalog_item) do
        item = create_catalog_item(category, cost: 100.0)
        add_number_field(item, 'quantity')
        add_decimal_formula_field(item, "{{cf_quantity}} * {{cost}}")
        item.reload
        item
      end

      it 'resolves item fields correctly' do
        operand_values = { 'cf_quantity' => 3, 'cost' => 100.0 }

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: true, results: [{ 'result' => 300.0 }] }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: operand_values
        )

        results = computer.compute_with_operands
        expect(results).to be_a(Hash)

        formula_field = catalog_item.flat_fields.find(&:formula_field?)
        expect(results[formula_field.column_name]).to eq(300.0)
      end
    end

    context 'with multiple formula fields' do
      let(:catalog_item) do
        item = create_catalog_item(category)
        add_text_field(item, 'city')
        add_text_formula_field(item, "concat({{name}}, ' from ', {{cf_city}})")
        add_text_formula_field(item, "concat({{cost}}, ' - Item')")
        item.reload
        item
      end

      it 'computes all formula fields' do
        operand_values = { 'name' => 'Test Item', 'cf_city' => 'New York', 'cost' => '0.0' }

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: true, results: [
            { 'result' => 'Test Item from New York' },
            { 'result' => '0.0 - Item' }
          ]}
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: operand_values
        )

        results = computer.compute_with_operands
        expect(results).to be_a(Hash)

        formula_fields = catalog_item.flat_fields.select(&:formula_field?)
        expect(formula_fields.length).to eq(2)
        expect(results[formula_fields[0].column_name]).to eq('Test Item from New York')
        expect(results[formula_fields[1].column_name]).to eq('0.0 - Item')
      end
    end

    context 'when formula computation fails' do
      let(:catalog_item) do
        item = create_catalog_item(category)
        add_text_formula_field(item, "{{invalid}}")
        item.reload
        item
      end

      it 'returns nil for failed formula' do
        operand_values = {}

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: true, results: [{ 'error' => 'Unknown operand' }] }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: operand_values
        )

        results = computer.compute_with_operands
        expect(results).to be_a(Hash)

        formula_field = catalog_item.flat_fields.find(&:formula_field?)
        expect(results[formula_field.column_name]).to be_nil
      end
    end

    context 'when expression evaluation service fails' do
      let(:catalog_item) do
        item = create_catalog_item(category, name: 'Test Item')
        add_text_formula_field(item, "{{name}}")
        item.reload
        item
      end

      it 'handles service errors with errors array and stores nil' do
        operand_values = { 'name' => 'Test Item' }

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: false, errors: [{ 'message' => 'Service unavailable' }] }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: operand_values
        )

        results = computer.compute_with_operands
        expect(results).to be_a(Hash)

        formula_field = catalog_item.flat_fields.find(&:formula_field?)
        expect(results[formula_field.column_name]).to be_nil
      end

      it 'handles service errors with error key and stores nil' do
        operand_values = { 'name' => 'Test Item' }

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: false, error: 'Connection timeout' }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: operand_values
        )

        expect(Rails.logger).to receive(:warn).with(/Connection timeout/)

        results = computer.compute_with_operands
        expect(results).to be_a(Hash)

        formula_field = catalog_item.flat_fields.find(&:formula_field?)
        expect(results[formula_field.column_name]).to be_nil
      end

      it 'handles service errors with unknown error and stores nil' do
        operand_values = { 'name' => 'Test Item' }

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: false }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: operand_values
        )

        expect(Rails.logger).to receive(:warn).with(/Unknown error/)

        results = computer.compute_with_operands
        expect(results).to be_a(Hash)

        formula_field = catalog_item.flat_fields.find(&:formula_field?)
        expect(results[formula_field.column_name]).to be_nil
      end
    end

    context 'with no formula fields' do
      let(:catalog_item) do
        item = create_catalog_item(category)
        add_text_field(item, 'description')
        item.reload
        item
      end

      it 'returns empty hash without computation' do
        operand_values = { 'description' => 'Some text' }

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: operand_values
        )

        results = computer.compute_with_operands
        expect(results).to eq({})
      end
    end

    context 'when an exception occurs' do
      let(:catalog_item) do
        item = create_catalog_item(category, name: 'Error Test Item')
        add_text_formula_field(item, "concat({{name}}, ' - test')")
        item.reload
        item
      end

      it 'returns empty hash and logs error' do
        operand_values = { 'name' => 'Test' }

        adapter = create_adapter(catalog_item)
        computer = described_class.new(
          adapter: adapter,
          operand_values: operand_values
        )

        # Stub adapter.formula_fields to raise error
        allow(adapter).to receive(:formula_fields).and_raise(StandardError.new('Test error'))
        expect(Rails.logger).to receive(:error).twice

        result = computer.compute_with_operands
        expect(result).to eq({})
      end
    end
  end

  describe '#rate_limited? and #retry_after_seconds' do
    let(:catalog_item) do
      item = create_catalog_item(category, name: 'Rate Limit Test')
      add_text_formula_field(item, "{{name}}")
      item.reload
      item
    end

    it 'defaults rate_limited? to false' do
      computer = described_class.new(
        adapter: create_adapter(catalog_item),
        operand_values: { 'name' => 'Test' }
      )

      expect(computer.rate_limited?).to be false
    end

    it 'defaults retry_after_seconds to nil' do
      computer = described_class.new(
        adapter: create_adapter(catalog_item),
        operand_values: { 'name' => 'Test' }
      )

      expect(computer.retry_after_seconds).to be_nil
    end

    context 'when ExpressionEvaluationService returns rate_limit error with string key' do
      it 'sets rate_limited? to true and retry_after_seconds' do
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

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: { 'name' => 'Test' }
        )

        computer.compute_with_operands

        expect(computer.rate_limited?).to be true
        expect(computer.retry_after_seconds).to eq(30)
      end
    end

    context 'when ExpressionEvaluationService returns rate_limit error with symbol key' do
      it 'sets rate_limited? to true and retry_after_seconds' do
        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          {
            success: false,
            errors: [{ code: 'rate_limit', message: 'Too many requests' }],
            retry_after_seconds: 45
          }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: { 'name' => 'Test' }
        )

        computer.compute_with_operands

        expect(computer.rate_limited?).to be true
        expect(computer.retry_after_seconds).to eq(45)
      end
    end

    context 'when ExpressionEvaluationService returns non-rate-limit error' do
      it 'does not set rate_limited?' do
        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: false, errors: [{ 'code' => 'internal_error', 'message' => 'Server error' }] }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: { 'name' => 'Test' }
        )

        computer.compute_with_operands

        expect(computer.rate_limited?).to be false
        expect(computer.retry_after_seconds).to be_nil
      end
    end

    context 'when ExpressionEvaluationService returns success' do
      it 'does not set rate_limited?' do
        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: true, results: [{ 'result' => 'computed' }] }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: { 'name' => 'Test' }
        )

        computer.compute_with_operands

        expect(computer.rate_limited?).to be false
        expect(computer.retry_after_seconds).to be_nil
      end
    end

    context 'when errors array is empty' do
      it 'does not set rate_limited?' do
        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: false, errors: [] }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: { 'name' => 'Test' }
        )

        computer.compute_with_operands

        expect(computer.rate_limited?).to be false
        expect(computer.retry_after_seconds).to be_nil
      end
    end

    context 'when result has no errors key' do
      it 'does not set rate_limited?' do
        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: false, error: 'Connection timeout' }
        )

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: { 'name' => 'Test' }
        )

        expect(Rails.logger).to receive(:warn).with(/Connection timeout/)

        computer.compute_with_operands

        expect(computer.rate_limited?).to be false
        expect(computer.retry_after_seconds).to be_nil
      end
    end
  end

  describe '#rate_limited_response?' do
    let(:catalog_item) { create_catalog_item(category) }

    it 'returns false when result is blank' do
      computer = described_class.new(
        adapter: create_adapter(catalog_item),
        operand_values: {}
      )

      expect(computer.send(:rate_limited_response?, nil)).to be false
      expect(computer.send(:rate_limited_response?, {})).to be false
    end

    it 'returns true when errors contain rate_limit code as string key' do
      computer = described_class.new(
        adapter: create_adapter(catalog_item),
        operand_values: {}
      )

      result = { errors: [{ 'code' => 'rate_limit' }] }
      expect(computer.send(:rate_limited_response?, result)).to be true
    end

    it 'returns true when errors contain rate_limit code as symbol key' do
      computer = described_class.new(
        adapter: create_adapter(catalog_item),
        operand_values: {}
      )

      result = { errors: [{ code: 'rate_limit' }] }
      expect(computer.send(:rate_limited_response?, result)).to be true
    end

    it 'returns true when errors key is a string' do
      computer = described_class.new(
        adapter: create_adapter(catalog_item),
        operand_values: {}
      )

      result = { 'errors' => [{ 'code' => 'rate_limit' }] }
      expect(computer.send(:rate_limited_response?, result)).to be true
    end

    it 'returns false when errors contain non-rate-limit code' do
      computer = described_class.new(
        adapter: create_adapter(catalog_item),
        operand_values: {}
      )

      result = { errors: [{ 'code' => 'validation_error' }] }
      expect(computer.send(:rate_limited_response?, result)).to be false
    end

    it 'returns false when errors array is empty' do
      computer = described_class.new(
        adapter: create_adapter(catalog_item),
        operand_values: {}
      )

      result = { errors: [] }
      expect(computer.send(:rate_limited_response?, result)).to be false
    end

    it 'returns false when error entry is not a hash' do
      computer = described_class.new(
        adapter: create_adapter(catalog_item),
        operand_values: {}
      )

      result = { errors: ['some string error'] }
      expect(computer.send(:rate_limited_response?, result)).to be false
    end

    it 'returns true when at least one error in array is rate_limit' do
      computer = described_class.new(
        adapter: create_adapter(catalog_item),
        operand_values: {}
      )

      result = { errors: [{ 'code' => 'validation_error' }, { 'code' => 'rate_limit' }] }
      expect(computer.send(:rate_limited_response?, result)).to be true
    end
  end

  describe '#normalize_operand_values' do
    let(:catalog_item) { create_catalog_item(category) }

    context 'when operand_values is blank' do
      it 'returns empty hash when nil' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result = computer.send(:normalize_operand_values, nil)
        expect(result).to eq({})
      end

      it 'returns empty hash when empty hash' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result = computer.send(:normalize_operand_values, {})
        expect(result).to eq({})
      end
    end

    context 'when operand_values has empty strings' do
      it 'converts empty string to nil (line 98)' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result = computer.send(:normalize_operand_values, { 'field1' => '' })
        expect(result['field1']).to be_nil
      end

      it 'converts whitespace-only string to nil (line 98)' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result = computer.send(:normalize_operand_values, { 'field1' => '   ' })
        expect(result['field1']).to be_nil
      end

      it 'keeps non-empty string values (line 98)' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result = computer.send(:normalize_operand_values, { 'field1' => 'value' })
        expect(result['field1']).to eq('value')
      end

      it 'keeps numeric values unchanged (line 98)' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result = computer.send(:normalize_operand_values, { 'field1' => 123, 'field2' => 0 })
        expect(result['field1']).to eq(123)
        expect(result['field2']).to eq(0)
      end

      it 'keeps boolean values unchanged (line 98)' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result = computer.send(:normalize_operand_values, { 'field1' => true, 'field2' => false })
        expect(result['field1']).to be true
        expect(result['field2']).to be false
      end

      it 'handles mixed values (line 98)' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result = computer.send(:normalize_operand_values, {
          'empty' => '',
          'whitespace' => '  ',
          'valid_string' => 'test',
          'number' => 100,
          'zero' => 0,
          'nil_value' => nil
        })

        expect(result['empty']).to be_nil
        expect(result['whitespace']).to be_nil
        expect(result['valid_string']).to eq('test')
        expect(result['number']).to eq(100)
        expect(result['zero']).to eq(0)
        expect(result['nil_value']).to be_nil
      end
    end
  end

  describe '#extract_computed_value_from_bulk' do
    let(:catalog_item) { create_catalog_item(category) }

    context 'when result_data is nil' do
      it 'returns nil' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result = computer.send(:extract_computed_value_from_bulk, nil, 'text')
        expect(result).to be_nil
      end
    end

    context 'when return_type is decimal' do
      it 'converts string to float and rounds to 2 decimal places (line 159)' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result_data = { 'result' => '99.555' }
        result = computer.send(:extract_computed_value_from_bulk, result_data, 'decimal')
        expect(result).to eq(99.56)
      end

      it 'rounds numeric value to 2 decimal places (line 159)' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result_data = { 'result' => 99.999 }
        result = computer.send(:extract_computed_value_from_bulk, result_data, 'decimal')
        expect(result).to eq(100.0)
      end

      it 'handles integer values (line 159)' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result_data = { 'result' => 50 }
        result = computer.send(:extract_computed_value_from_bulk, result_data, 'decimal')
        expect(result).to eq(50.0)
      end

      it 'converts non-numeric string to 0.0 (line 159)' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result_data = { 'result' => 'not a number' }
        result = computer.send(:extract_computed_value_from_bulk, result_data, 'decimal')
        expect(result).to eq(0.0) # Ruby's .to_f converts non-numeric strings to 0.0
      end

      it 'handles nil result value (line 159)' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result_data = { 'result' => nil }
        result = computer.send(:extract_computed_value_from_bulk, result_data, 'decimal')
        expect(result).to be_nil # nil is not a String, so stays nil; nil is not Numeric, so returns nil
      end
    end

    context 'when return_type is boolean' do
      it 'converts truthy values to true' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result_data = { 'result' => 'true' }
        result = computer.send(:extract_computed_value_from_bulk, result_data, 'boolean')
        expect(result).to be true
      end

      it 'converts falsy values to false' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result_data = { 'result' => nil }
        result = computer.send(:extract_computed_value_from_bulk, result_data, 'boolean')
        expect(result).to be false
      end
    end

    context 'when return_type is date or date_time' do
      it 'returns string value' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result_data = { 'result' => '2024-01-15T10:30:00Z' }
        result = computer.send(:extract_computed_value_from_bulk, result_data, 'date_time')
        expect(result).to eq('2024-01-15T10:30:00Z')
      end

      it 'converts non-string to string' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        date_obj = Date.new(2024, 1, 15)
        result_data = { 'result' => date_obj }
        result = computer.send(:extract_computed_value_from_bulk, result_data, 'date')
        expect(result).to eq('2024-01-15')
      end
    end

    context 'when return_type is text (default)' do
      it 'returns result value as-is' do
        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        result_data = { 'result' => 'Hello World' }
        result = computer.send(:extract_computed_value_from_bulk, result_data, 'text')
        expect(result).to eq('Hello World')
      end
    end
  end

  describe '#process_single_result' do
    let(:catalog_item) do
      item = create_catalog_item(category, name: 'Result Test Item')
      add_text_formula_field(item, "{{name}}")
      item.reload
      item
    end

    context 'when result_data is nil or has no result key' do
      it 'logs warning and stores nil' do
        formula_field = catalog_item.flat_fields.find(&:formula_field?)

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        formula_data = { field: formula_field, return_type: 'text' }
        formula_results = {}

        expect(Rails.logger).to receive(:warn).with(/Formula field computation failed/)

        computer.send(:process_single_result, formula_data, nil, formula_results)
        expect(formula_results[formula_field.column_name]).to be_nil
      end

      it 'handles result_data without result key' do
        formula_field = catalog_item.flat_fields.find(&:formula_field?)

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        formula_data = { field: formula_field, return_type: 'text' }
        formula_results = {}
        result_data = { 'error' => 'Some error' }

        expect(Rails.logger).to receive(:warn)

        computer.send(:process_single_result, formula_data, result_data, formula_results)
        expect(formula_results[formula_field.column_name]).to be_nil
      end
    end

    context 'when result_data has result' do
      it 'stores the computed value' do
        formula_field = catalog_item.flat_fields.find(&:formula_field?)

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        formula_data = { field: formula_field, return_type: 'text' }
        formula_results = {}
        result_data = { 'result' => 'Computed Value' }

        computer.send(:process_single_result, formula_data, result_data, formula_results)
        expect(formula_results[formula_field.column_name]).to eq('Computed Value')
      end

      it 'stores boolean false without treating it as missing' do
        formula_field = catalog_item.flat_fields.find(&:formula_field?)

        computer = described_class.new(
          adapter: create_adapter(catalog_item),
          operand_values: {}
        )

        formula_data = { field: formula_field, return_type: 'boolean' }
        formula_results = {}
        result_data = { 'result' => false }

        computer.send(:process_single_result, formula_data, result_data, formula_results)
        expect(formula_results[formula_field.column_name]).to be false
      end
    end
  end

  describe '#prepare_formulas_with_operands' do
    let(:catalog_item) do
      item = create_catalog_item(category, name: 'Bulk Test Item')
      add_text_formula_field(item, "{{name}}")
      item.reload
      item
    end

    it 'prepares formula data without operand_values (passed separately to service)' do
      operand_values = { 'name' => 'Test Value', 'cf_other' => 'Other Value' }
      formula_field = catalog_item.flat_fields.find(&:formula_field?)

      computer = described_class.new(
        adapter: create_adapter(catalog_item),
        operand_values: operand_values
      )

      formulas = computer.send(:prepare_formulas_with_operands, [formula_field])
      expect(formulas.first[:field]).to eq(formula_field)
      expect(formulas.first[:expr]).to be_present
      expect(formulas.first[:return_type]).to be_present
      # operand_values is NOT included in each formula (passed separately to service)
      expect(formulas.first).not_to have_key(:operand_values)
    end
  end

  # Helper methods
  def create_catalog_item(category, options = {})
    create_service_item(category.id, options)
  end

  def add_text_field(item, field_name)
    field = get_field({ type: :custom_text, label: field_name.titleize })
    existing_fields = item.fields.as_json || []
    item.fields = (existing_fields + [field])
    item.save!
    item.reload
    item.flat_fields.last
  end

  def add_number_field(item, field_name)
    field = get_field({ type: :custom_number, label: field_name.titleize })
    existing_fields = item.fields.as_json || []
    item.fields = (existing_fields + [field])
    item.save!
    item.reload
    item.flat_fields.last
  end

  def add_text_formula_field(item, expression)
    formula_count = item.flat_fields.count(&:formula_field?)
    label = "Formula Text #{formula_count + 1}"

    field_hash = get_field({ type: :custom_text, formula: true, expression: expression, label: label })
    existing_fields = item.fields.as_json || []
    item.fields = (existing_fields + [field_hash])
    item.save!
    item.reload
    item.flat_fields.reverse.find(&:formula_field?)
  end

  def add_decimal_formula_field(item, expression)
    field_hash = get_field({ type: :custom_decimal, formula: true, expression: expression, label: 'Formula Decimal' })
    existing_fields = item.fields.as_json || []
    item.fields = (existing_fields + [field_hash])
    item.save!
    item.reload
    item.flat_fields.reverse.find(&:formula_field?)
  end

  def add_boolean_formula_field(item, expression)
    field_hash = get_field({ type: :custom_checkbox, formula: true, expression: expression, label: 'Formula Boolean' })
    existing_fields = item.fields.as_json || []
    item.fields = (existing_fields + [field_hash])
    item.save!
    item.reload
    item.flat_fields.reverse.find(&:formula_field?)
  end

  def add_date_formula_field(item, expression)
    field_hash = get_field({ type: :custom_date_time, formula: true, expression: expression, label: 'Formula Date', date_only: 'true' })
    existing_fields = item.fields.as_json || []
    item.fields = (existing_fields + [field_hash])
    item.save!
    item.reload
    item.flat_fields.reverse.find(&:formula_field?)
  end

  def add_datetime_formula_field(item, expression)
    field_hash = get_field({ type: :custom_date_time, formula: true, expression: expression, label: 'Formula DateTime' })
    existing_fields = item.fields.as_json || []
    item.fields = (existing_fields + [field_hash])
    item.save!
    item.reload
    item.flat_fields.reverse.find(&:formula_field?)
  end
end
