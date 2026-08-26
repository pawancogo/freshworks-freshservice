# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FormService::Formula::Adapters::BaseAdapter, type: :unit do
  let(:source_object) { double('source') }
  let(:adapter) { described_class.new(source_object) }

  describe '#initialize' do
    it 'stores the source object' do
      expect(adapter.source).to eq(source_object)
    end
  end

  describe 'included modules' do
    it 'includes ChoiceResolver for field value resolution' do
      expect(described_class.included_modules).to include(FormService::Formula::ChoiceResolver)
    end
  end

  describe 'abstract methods' do
    describe '#formula_fields' do
      it 'raises NotImplementedError' do
        expect { adapter.formula_fields }.to raise_error(
          NotImplementedError,
          "#{described_class} must implement #formula_fields"
        )
      end
    end

    describe '#validation_fields' do
      it 'raises NotImplementedError' do
        expect { adapter.validation_fields }.to raise_error(
          NotImplementedError,
          "#{described_class} must implement #validation_fields"
        )
      end
    end

    describe '#features_enabled?' do
      it 'raises NotImplementedError' do
        expect { adapter.features_enabled? }.to raise_error(
          NotImplementedError,
          "#{described_class} must implement #features_enabled?"
        )
      end
    end

    describe '#validation_enabled?' do
      it 'raises NotImplementedError' do
        expect { adapter.validation_enabled? }.to raise_error(
          NotImplementedError,
          "#{described_class} must implement #features_enabled?"
        )
      end
    end

    describe '#default_operands' do
      it 'raises NotImplementedError' do
        expect { adapter.default_operands }.to raise_error(
          NotImplementedError,
          "#{described_class} must implement #default_operands"
        )
      end
    end

    describe '#default_operands_for_custom_validation' do
      it 'raises NotImplementedError' do
        expect { adapter.default_operands_for_custom_validation }.to raise_error(
          NotImplementedError,
          "#{described_class} must implement #default_operands"
        )
      end
    end

    describe '#find_field_by_name' do
      it 'raises NotImplementedError' do
        expect { adapter.find_field_by_name('field_name') }.to raise_error(
          NotImplementedError,
          "#{described_class} must implement #find_field_by_name"
        )
      end
    end
  end

  describe '#formula_fields?' do
    it 'returns true when formula_fields is present' do
      allow(adapter).to receive(:formula_fields).and_return([double('field')])
      expect(adapter.formula_fields?).to be true
    end

    it 'returns false when formula_fields is empty' do
      allow(adapter).to receive(:formula_fields).and_return([])
      expect(adapter.formula_fields?).to be false
    end
  end

  describe '#account_id' do
    it 'returns current account id as string' do
      expect(adapter.account_id).to eq(Account.current.id.to_s)
    end
  end

  describe '#supports_nested_fields?' do
    it 'returns false so non-catalog adapters keep stripped request names as operand keys' do
      expect(adapter.supports_nested_fields?).to be false
    end
  end

  describe '#value_for_operand' do
    it 'returns value unchanged by default' do
      field = double('field')
      expect(adapter.value_for_operand(field, 'any value')).to eq('any value')
    end

    it 'returns nil when value is nil' do
      field = double('field')
      expect(adapter.value_for_operand(field, nil)).to be_nil
    end

    it 'returns datetime string unchanged (no date formatting)' do
      field = double('field')
      value = '2026-03-18T00:00:00+05:30'
      expect(adapter.value_for_operand(field, value)).to eq(value)
    end

    it 'returns Date object unchanged' do
      field = double('field')
      value = Date.parse('2026-03-18')
      expect(adapter.value_for_operand(field, value)).to eq(value)
    end
  end

  describe '#add_default_operands_for_custom_fields!' do
    it 'returns nil and does not mutate operand_values' do
      operand_values = { 'name' => 'x' }
      expect(adapter.add_default_operands_for_custom_fields!(operand_values)).to be_nil
      expect(operand_values).to eq('name' => 'x')
    end
  end

  describe 'LookupResolver methods (inherited)' do
    # Detailed tests are in lookup_resolver_spec.rb
    # These are integration tests to verify inheritance works

    describe '#resolve_multi_select_dropdown_values' do
      let(:multi_select_field) do
        double('MultiSelectField',
          choices: [
            double('Choice', id: 'uuid-1', value: 'Option A')
          ]
        )
      end

      it 'resolves choice IDs to display values' do
        result = adapter.resolve_multi_select_dropdown_values(multi_select_field, ['uuid-1'])
        expect(result).to eq('Option A')
      end
    end

    describe '#resolve_multi_lookup_values' do
      let(:multi_lookup_field) do
        double('MultiLookupField',
          bo_lookup?: false,
          data_source: 1
        )
      end

      it 'resolves IDs to names using ViewHandler' do
        allow(LookupFields::ViewHandler).to receive(:get_datasource_value)
          .with(1, %w[1 2])
          .and_return([[1, 'John'], [2, 'Jane']])

        result = adapter.resolve_multi_lookup_values(multi_lookup_field, [1, 2])
        expect(result).to eq('John, Jane')
      end
    end

    describe '#resolve_single_lookup_value' do
      let(:lookup_field) do
        double('LookupField',
          bo_lookup?: false,
          data_source: 1
        )
      end

      it 'resolves single ID to name' do
        allow(LookupFields::ViewHandler).to receive(:get_datasource_value)
          .with(1, %w[42])
          .and_return([[42, 'John Doe']])

        result = adapter.resolve_single_lookup_value(lookup_field, 42)
        expect(result).to eq('John Doe')
      end
    end

    describe '#resolve_field_display_value' do
      let(:regular_field) do
        double('RegularField',
          multi_select_dropdown?: false,
          multi_lookup_field?: false,
          lookup_field?: false
        )
      end

      it 'returns original value for regular fields' do
        result = adapter.resolve_field_display_value(regular_field, 'Hello')
        expect(result).to eq('Hello')
      end
    end
  end
end
