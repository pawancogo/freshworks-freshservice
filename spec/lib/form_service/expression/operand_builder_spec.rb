# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FormService::Expression::OperandBuilder, type: :unit do
  let(:adapter) { double('adapter') }
  let(:attributes) { {} }

  before do
    allow(adapter).to receive(:add_default_operands_for_custom_fields!)
  end

  describe '.call' do
    it 'delegates to instance #call' do
      allow(adapter).to receive(:default_operands_for_custom_validation).and_return({})
      allow(adapter).to receive(:account_id).and_return('1')
      allow(adapter).to receive(:find_field_by_name).and_return(nil)

      result = described_class.call(adapter: adapter, attributes: attributes)

      expect(result).to eq({})
    end
  end

  describe '#call' do
    context 'with default operands only' do
      it 'returns a copy of default_operands_for_custom_validation when attributes are empty' do
        defaults = { 'name' => 'Item', 'cost' => 10, 'category_name' => 'General' }
        allow(adapter).to receive(:default_operands_for_custom_validation).and_return(defaults)
        allow(adapter).to receive(:account_id).and_return('1')

        result = described_class.call(adapter: adapter, attributes: {})

        expect(result).to eq(defaults)
        expect(result).not_to be(defaults)
      end
    end

    context 'with attributes' do
      before do
        allow(adapter).to receive(:default_operands_for_custom_validation).and_return({})
        allow(adapter).to receive(:account_id).and_return('1')
        allow(adapter).to receive(:value_for_operand) { |_field, value| value }
      end

      it 'strips account_id suffix from attribute keys to build operand key' do
        field = double('field')
        allow(adapter).to receive(:find_field_by_name).with('cf_quantity_1').and_return(field)

        result = described_class.call(
          adapter: adapter,
          attributes: { 'cf_quantity_1' => 5 }
        )

        expect(result).to eq('cf_quantity' => 5)
      end

      it 'skips attributes whose operand_key is already in default operands' do
        allow(adapter).to receive(:default_operands_for_custom_validation).and_return('name' => 'Default Name')
        allow(adapter).to receive(:find_field_by_name).with('name_1').and_return(double('field'))

        result = described_class.call(
          adapter: adapter,
          attributes: { 'name_1' => 'Overridden' }
        )

        expect(result['name']).to eq('Default Name')
      end

      it 'skips attributes when find_field_by_name returns nil' do
        allow(adapter).to receive(:find_field_by_name).with('cf_unknown_1').and_return(nil)

        result = described_class.call(
          adapter: adapter,
          attributes: { 'cf_unknown_1' => 99 }
        )

        expect(result).to eq({})
      end

      it 'uses attribute value as operand value (no display resolution)' do
        field = double('field')
        allow(adapter).to receive(:find_field_by_name).with('cf_quantity_1').and_return(field)

        result = described_class.call(
          adapter: adapter,
          attributes: { 'cf_quantity_1' => 10 }
        )

        expect(result).to eq('cf_quantity' => 10)
      end

      it 'merges default operands with attribute values' do
        allow(adapter).to receive(:default_operands_for_custom_validation).and_return('name' => 'Item')
        field = double('field')
        allow(adapter).to receive(:find_field_by_name).with('cf_quantity_1').and_return(field)

        result = described_class.call(
          adapter: adapter,
          attributes: { 'cf_quantity_1' => 3 }
        )

        expect(result).to eq('name' => 'Item', 'cf_quantity' => 3)
      end

      it 'handles symbol keys in attributes by converting to string' do
        field = double('field')
        allow(adapter).to receive(:find_field_by_name).with('cf_quantity_1').and_return(field)

        result = described_class.call(
          adapter: adapter,
          attributes: { 'cf_quantity_1' => 7 }
        )

        expect(result).to eq('cf_quantity' => 7)
      end

      it 'handles adapter with multi-digit account_id in suffix' do
        allow(adapter).to receive(:default_operands_for_custom_validation).and_return({})
        allow(adapter).to receive(:account_id).and_return('42')
        field = double('field')
        allow(adapter).to receive(:find_field_by_name).with('multi_one_42').and_return(field)

        result = described_class.call(
          adapter: adapter,
          attributes: { 'multi_one_42' => 'a,b' }
        )

        expect(result).to eq('multi_one' => 'a,b')
      end

      it 'calls add_default_operands_for_custom_fields! with operand_values after merging attributes' do
        allow(adapter).to receive(:default_operands_for_custom_validation).and_return('name' => 'Item')
        field = double('field')
        allow(adapter).to receive(:find_field_by_name).with('cf_quantity_1').and_return(field)
        attrs = { 'cf_quantity_1' => 3 }

        expect(adapter).to receive(:add_default_operands_for_custom_fields!) do |ops|
          expect(ops).to eq('name' => 'Item', 'cf_quantity' => 3)
        end

        described_class.call(adapter: adapter, attributes: attrs)
      end
    end
  end
end
