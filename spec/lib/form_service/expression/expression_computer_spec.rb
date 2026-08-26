# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FormService::Expression::ExpressionComputer, type: :unit do
  describe '.call' do
    it 'delegates to instance #call and returns raw service response' do
      raw_response = { success: true, results: [{ 'result' => true }] }
      allow(ExpressionEvaluationService).to receive(:call).and_return(raw_response)

      result = described_class.call(
        formulas: [{ expr: '{{x}} > 0', return_type: 'boolean' }],
        operand_values: { 'x' => 5 }
      )

      expect(result).to eq(raw_response)
    end
  end

  describe '#call' do
    context 'when formulas are blank' do
      it 'returns success with empty results without calling ExpressionEvaluationService' do
        expect(ExpressionEvaluationService).not_to receive(:call)

        result = described_class.call(formulas: [], operand_values: { 'x' => 1 })

        expect(result).to eq({ success: true, results: [] })
      end

      it 'returns success with empty results when formulas is nil' do
        expect(ExpressionEvaluationService).not_to receive(:call)

        result = described_class.call(formulas: nil, operand_values: {})

        expect(result).to eq({ success: true, results: [] })
      end
    end

    context 'when formulas are present' do
      it 'calls ExpressionEvaluationService with action :bulk_evaluate and normalized params' do
        formulas = [{ expr: '{{a}} + {{b}}', return_type: 'number' }]
        operand_values = { 'a' => 1, 'b' => 2 }

        allow(ExpressionEvaluationService).to receive(:call).and_return(
          { success: true, results: [{ 'result' => 3 }] }
        )

        described_class.call(formulas: formulas, operand_values: operand_values)

        expect(ExpressionEvaluationService).to have_received(:call).with(
          action: :bulk_evaluate,
          params: { cast_operand_types: false, formulas: formulas, operand_values: { 'a' => 1, 'b' => 2 } }
        )
      end

      it 'normalizes operand values by converting blank strings to nil' do
        formulas = [{ expr: '{{name}}', return_type: 'string' }]
        operand_values = { 'name' => '  ', 'other' => '' }

        allow(ExpressionEvaluationService).to receive(:call) do |args|
          expect(args[:params][:operand_values]).to eq({ 'name' => nil, 'other' => nil })
          { success: true, results: [{ 'result' => nil }] }
        end

        described_class.call(formulas: formulas, operand_values: operand_values)
      end

      it 'leaves non-string and non-blank values unchanged in normalized operands' do
        formulas = [{ expr: '{{n}}', return_type: 'number' }]
        operand_values = { 'n' => 10, 's' => 'hello', 'empty' => '' }

        allow(ExpressionEvaluationService).to receive(:call) do |args|
          expect(args[:params][:operand_values]['n']).to eq(10)
          expect(args[:params][:operand_values]['s']).to eq('hello')
          expect(args[:params][:operand_values]['empty']).to be_nil
          { success: true, results: [{ 'result' => 10 }] }
        end

        described_class.call(formulas: formulas, operand_values: operand_values)
      end

      it 'returns raw service response when service succeeds' do
        raw_response = {
          success: true,
          results: [
            { 'result' => true },
            { 'result' => 42 },
            { 'result' => 'ok' }
          ]
        }
        allow(ExpressionEvaluationService).to receive(:call).and_return(raw_response)

        result = described_class.call(
          formulas: [
            { expr: '{{x}} > 0', return_type: 'boolean' },
            { expr: '{{y}}', return_type: 'number' },
            { expr: '{{z}}', return_type: 'string' }
          ],
          operand_values: { 'x' => 1, 'y' => 42, 'z' => 'ok' }
        )

        expect(result).to eq(raw_response)
        expect(result[:success]).to be true
        expect(result[:results].map { |r| r['result'] }).to eq([true, 42, 'ok'])
      end

      it 'returns raw service response when service fails' do
        raw_response = {
          success: false,
          errors: [{ 'field' => 'expr', 'message' => 'Invalid expression', 'code' => 1512 }]
        }
        allow(ExpressionEvaluationService).to receive(:call).and_return(raw_response)

        result = described_class.call(
          formulas: [{ expr: '{{x}}', return_type: 'number' }],
          operand_values: { 'x' => 1 }
        )

        expect(result).to eq(raw_response)
        expect(result[:success]).to be false
        expect(result[:errors].first['message']).to eq('Invalid expression')
      end
    end
  end
end
