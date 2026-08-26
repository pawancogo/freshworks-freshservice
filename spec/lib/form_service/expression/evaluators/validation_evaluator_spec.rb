# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FormService::Expression::Evaluators::ValidationEvaluator, type: :unit do
  # Use double (not instance_double) so we can stub validation_fields? which is defined on
  # CatalogItemAdapter rather than BaseAdapter.
  let(:adapter) { double('adapter') }
  let(:attributes) { { 'name' => 'Test', 'cf_quantity_1' => 5 } }

  describe '.call' do
    it 'delegates to instance #call' do
      allow(adapter).to receive(:validation_enabled?).and_return(false)
      allow(adapter).to receive(:validation_fields?).and_return(false)

      result = described_class.call(adapter: adapter, attributes: attributes)

      expect(result).to eq([])
    end
  end

  describe '#call' do
    context 'when should_validate? is false' do
      it 'returns empty array when custom validation is disabled' do
        allow(adapter).to receive(:validation_enabled?).and_return(false)
        allow(adapter).to receive(:validation_fields?).and_return(true)

        result = described_class.call(adapter: adapter, attributes: attributes)

        expect(result).to eq([])
      end

      it 'returns empty array when there are no validation fields' do
        allow(adapter).to receive(:validation_enabled?).and_return(true)
        allow(adapter).to receive(:validation_fields?).and_return(false)

        result = described_class.call(adapter: adapter, attributes: attributes)

        expect(result).to eq([])
      end

      it 'does not call OperandBuilder or ExpressionComputer' do
        allow(adapter).to receive(:validation_enabled?).and_return(false)
        allow(adapter).to receive(:validation_fields?).and_return(false)

        expect(FormService::Expression::OperandBuilder).not_to receive(:call)
        expect(FormService::Expression::ExpressionComputer).not_to receive(:call)

        described_class.call(adapter: adapter, attributes: attributes)
      end
    end

    context 'when should_validate? is true' do
      let(:field_with_constraint) do
        double(
          'field',
          id: 1,
          label: 'Quantity',
          api_name: 'cf_quantity',
          field_options: {
            'validation_constraint' => '{{cf_quantity}} > 0',
            'validation_error_message' => 'Quantity must be greater than 0'
          }
        )
      end

      let(:field_with_blank_constraint) do
        double(
          'field',
          label: 'Optional',
          name: 'cf_optional_1',
          api_name: 'cf_optional',
          field_options: { 'validation_constraint' => '', 'validation_error_message' => 'Optional error' }
        )
      end

      # Expression with no {{placeholder}} - operand_names_from_expr will be empty (lines 65-67)
      let(:field_with_no_placeholders) do
        double(
          'field',
          label: 'Static',
          name: 'cf_static_1',
          api_name: 'cf_static',
          field_options: { 'validation_constraint' => '1 > 0', 'validation_error_message' => 'Static expr' }
        )
      end

      # Expression with operands but operand_values missing one - all_operands_present? false (lines 71-74)
      let(:field_with_missing_operand) do
        double(
          'field',
          label: 'Multi',
          name: 'cf_multi_1',
          api_name: 'cf_multi',
          field_options: { 'validation_constraint' => '{{cf_a}} + {{cf_b}} > 0', 'validation_error_message' => 'Both required' }
        )
      end

      before do
        allow(adapter).to receive(:validation_enabled?).and_return(true)
        allow(adapter).to receive(:validation_fields?).and_return(true)
        allow(adapter).to receive(:validation_fields).and_return([field_with_constraint])
      end

      it 'calls OperandBuilder with adapter and attributes' do
        operand_values = { 'cf_quantity' => 5, 'name' => 'Test' }
        allow(FormService::Expression::OperandBuilder).to receive(:call)
          .with(adapter: adapter, attributes: attributes)
          .and_return(operand_values)
        allow(FormService::Expression::ExpressionComputer).to receive(:call).and_return(
          { success: true, results: [{ 'result' => true }] }
        )

        described_class.call(adapter: adapter, attributes: attributes)

        expect(FormService::Expression::OperandBuilder).to have_received(:call)
          .with(adapter: adapter, attributes: attributes)
      end

      it 'returns success when all validations pass' do
        operand_values = { 'cf_quantity' => 5 }
        allow(FormService::Expression::OperandBuilder).to receive(:call).and_return(operand_values)
        allow(FormService::Expression::ExpressionComputer).to receive(:call).and_return(
          { success: true, results: [{ 'result' => true }] }
        )

        result = described_class.call(adapter: adapter, attributes: attributes)

        expect(result).to eq([])
      end

      it 'returns failure with field errors when a validation fails' do
        operand_values = { 'cf_quantity' => 0 }
        allow(FormService::Expression::OperandBuilder).to receive(:call).and_return(operand_values)
        allow(FormService::Expression::ExpressionComputer).to receive(:call).and_return(
          { success: true, results: [{ 'result' => false }] }
        )

        result = described_class.call(adapter: adapter, attributes: attributes)

        expect(result.size).to eq(1)
        expect(result.first).to eq(field_with_constraint)
      end

      it 'returns empty array when ExpressionComputer fails' do
        # Operand values must include operands used in validation_constraint so the formula is not skipped
        allow(FormService::Expression::OperandBuilder).to receive(:call).and_return('cf_quantity' => 5)
        allow(FormService::Expression::ExpressionComputer).to receive(:call).and_return(
          { success: false, errors: [{ 'message' => 'Evaluation service unavailable' }] }
        )

        result = described_class.call(adapter: adapter, attributes: attributes)

        expect(result).to eq([])
      end

      it 'skips fields with blank validation_constraint' do
        allow(adapter).to receive(:validation_fields).and_return([
          field_with_constraint,
          field_with_blank_constraint
        ])
        # Operand values must include cf_quantity so the non-blank formula is included (not skipped by all_operands_present?)
        allow(FormService::Expression::OperandBuilder).to receive(:call).and_return('cf_quantity' => 1)
        allow(FormService::Expression::ExpressionComputer).to receive(:call) do |args|
          # Only one formula (non-blank constraint)
          expect(args[:formulas].size).to eq(1)
          expect(args[:formulas].first[:expr]).to eq('{{cf_quantity}} > 0')
          { success: true, results: [{ 'result' => true }] }
        end

        result = described_class.call(adapter: adapter, attributes: attributes)

        expect(result).to eq([])
      end

      it 'passes formulas with return_type boolean to ExpressionComputer' do
        # Operand values must include cf_quantity so the formula is not skipped by all_operands_present?
        allow(FormService::Expression::OperandBuilder).to receive(:call).and_return('cf_quantity' => 5)
        allow(FormService::Expression::ExpressionComputer).to receive(:call) do |args|
          expect(args[:formulas]).to eq([{ expr: '{{cf_quantity}} > 0', return_type: 'boolean' }])
          { success: true, results: [{ 'result' => true }] }
        end

        described_class.call(adapter: adapter, attributes: attributes)
      end

      it 'returns success without calling ExpressionComputer when all formulas are skipped (missing operands)' do
        allow(FormService::Expression::OperandBuilder).to receive(:call).and_return({})
        expect(FormService::Expression::ExpressionComputer).not_to receive(:call)

        result = described_class.call(adapter: adapter, attributes: attributes)

        expect(result).to eq([])
      end

      it 'skips validation when expression has no placeholders' do
        allow(adapter).to receive(:validation_fields).and_return([field_with_no_placeholders])
        allow(FormService::Expression::OperandBuilder).to receive(:call).and_return({})
        expect(FormService::Expression::ExpressionComputer).not_to receive(:call)

        result = described_class.call(adapter: adapter, attributes: attributes)

        expect(result).to eq([])
      end

      it 'skips validation when not all operands present in operand_values' do
        allow(adapter).to receive(:validation_fields).and_return([field_with_missing_operand])
        allow(FormService::Expression::OperandBuilder).to receive(:call).and_return('cf_a' => 1) # cf_b missing
        expect(FormService::Expression::ExpressionComputer).not_to receive(:call)

        result = described_class.call(adapter: adapter, attributes: attributes)

        expect(result).to eq([])
      end

      it 'skips validation when operand value is empty string' do
        field_empty_val = double(
          'field',
          label: 'Empty',
          name: 'cf_empty_1',
          api_name: 'cf_empty',
          field_options: { 'validation_constraint' => '{{cf_empty}} > 0', 'validation_error_message' => 'Required' }
        )
        allow(adapter).to receive(:validation_fields).and_return([field_empty_val])
        allow(FormService::Expression::OperandBuilder).to receive(:call).and_return('cf_empty' => '')
        expect(FormService::Expression::ExpressionComputer).not_to receive(:call)

        result = described_class.call(adapter: adapter, attributes: attributes)

        expect(result).to eq([])
      end

      it 'skips validation when operand value is whitespace-only string' do
        field_ws = double(
          'field',
          label: 'Whitespace',
          name: 'cf_ws_1',
          api_name: 'cf_ws',
          field_options: { 'validation_constraint' => '{{cf_ws}} > 0', 'validation_error_message' => 'Required' }
        )
        allow(adapter).to receive(:validation_fields).and_return([field_ws])
        allow(FormService::Expression::OperandBuilder).to receive(:call).and_return('cf_ws' => '   ')
        expect(FormService::Expression::ExpressionComputer).not_to receive(:call)

        result = described_class.call(adapter: adapter, attributes: attributes)

        expect(result).to eq([])
      end

      it 'skips the validation when its expression evaluation fails due to invalid expression' do
        field2 = double(
          'field2',
          id: 2,
          label: 'Other',
          api_name: 'cf_other',
          field_options: {
            'validation_constraint' => '{{cf_quantity}} - {{cf_other}}',
            'validation_error_message' => 'Must be valid'
          }
        )
        allow(adapter).to receive(:validation_fields).and_return([field_with_constraint, field2])
        allow(FormService::Expression::OperandBuilder).to receive(:call).and_return(
          'cf_quantity' => 0, 'cf_other' => 'abc'
        )
        allow(FormService::Expression::ExpressionComputer).to receive(:call).and_return(
          success: true,
          results: [
            { 'result' => false },
            { 'error' => { 'status' => 400, 'code' => 1505, 'message' => "Operator '-' : One of its operands is invalid.", 'operator' => '-', 'operand' => '', 'link' => '', 'requestId' => 'Self=1-69935c63-6135acaa1e12b45b65f84d68;Root=1-69935c63-53524bcf29e3cde52cceef81' } }
          ]
        )

        result = described_class.call(adapter: adapter, attributes: attributes)

        expect(result.size).to eq(1)
        expect(result).to eq([field_with_constraint])
      end

      it 'aggregates errors for multiple failing validations' do
        field2 = double(
          'field2',
          api_name: 'cf_price',
          field_options: {
            'validation_constraint' => '{{cf_price}} > 0',
            'validation_error_message' => 'Price must be positive'
          }
        )
        allow(adapter).to receive(:validation_fields).and_return([field_with_constraint, field2])
        # Operand values must include all operands used in validation_constraints so formulas are not skipped
        allow(FormService::Expression::OperandBuilder).to receive(:call).and_return(
          'cf_quantity' => 0, 'cf_price' => 0
        )
        allow(FormService::Expression::ExpressionComputer).to receive(:call).and_return(
          { success: true, results: [{ 'result' => false }, { 'result' => false }] }
        )

        result = described_class.call(adapter: adapter, attributes: attributes)

        expect(result.size).to eq(2)
        expect(result).to contain_exactly(field_with_constraint, field2)
      end
    end
  end

  describe '#adapter and #attributes' do
    it 'exposes adapter and attributes readers' do
      evaluator = described_class.new(adapter: adapter, attributes: attributes)

      expect(evaluator.adapter).to eq(adapter)
      expect(evaluator.attributes).to eq(attributes)
    end
  end
end
