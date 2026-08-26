# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FormService::Formula::ChoiceResolver, type: :unit do
  # Create a test class that includes the module
  let(:test_class) do
    Class.new do
      include FormService::Formula::ChoiceResolver
    end
  end

  let(:resolver) { test_class.new }

  describe '#resolve_multi_select_dropdown_values' do
    let(:multi_select_dropdown) do
      double('MultiSelectDropdown',
        choices: [
          double('Choice1', id: 'uuid-1', value: 'Option A'),
          double('Choice2', id: 'uuid-2', value: 'Option B'),
          double('Choice3', id: 'uuid-3', value: 'Option C')
        ]
      )
    end

    it 'resolves choice IDs to display values' do
      result = resolver.resolve_multi_select_dropdown_values(multi_select_dropdown, %w[uuid-1 uuid-3])
      expect(result).to eq('Option A, Option C')
    end

    it 'returns empty string for empty IDs' do
      result = resolver.resolve_multi_select_dropdown_values(multi_select_dropdown, [])
      expect(result).to eq('')
    end

    it 'returns empty string for nil IDs' do
      result = resolver.resolve_multi_select_dropdown_values(multi_select_dropdown, nil)
      expect(result).to eq('')
    end

    # Covers line 43: return '' if ids.empty? (after normalize_choice_ids)
    it 'returns empty string when IDs become empty after normalization' do
      result = resolver.resolve_multi_select_dropdown_values(multi_select_dropdown, [nil, '', nil])
      expect(result).to eq('')
    end

    it 'handles integer IDs' do
      int_field = double('IntField',
        choices: [
          double('Choice1', id: 1, value: 'First'),
          double('Choice2', id: 2, value: 'Second')
        ]
      )

      result = resolver.resolve_multi_select_dropdown_values(int_field, [1, 2])
      expect(result).to eq('First, Second')
    end

    it 'returns empty string when error occurs' do
      allow(multi_select_dropdown).to receive(:choices).and_raise(StandardError.new('Test error'))

      result = resolver.resolve_multi_select_dropdown_values(multi_select_dropdown, ['uuid-1'])
      expect(result).to eq('')
    end
  end

  describe '#resolve_multi_lookup_values' do
    context 'with data source lookup' do
      let(:multi_lookup_field) do
        double('MultiLookupField',
          bo_lookup?: false,
          data_source: 1
        )
      end

      it 'resolves IDs to names from data source' do
        allow(LookupFields::ViewHandler).to receive(:get_datasource_value)
          .with(1, %w[42 87])
          .and_return([[42, 'John Doe'], [87, 'Jane Smith']])

        result = resolver.resolve_multi_lookup_values(multi_lookup_field, [42, 87])
        expect(result).to eq('John Doe, Jane Smith')
      end

      it 'returns empty string for empty IDs' do
        result = resolver.resolve_multi_lookup_values(multi_lookup_field, [])
        expect(result).to eq('')
      end

      it 'returns empty string for nil IDs' do
        result = resolver.resolve_multi_lookup_values(multi_lookup_field, nil)
        expect(result).to eq('')
      end

      # Covers line 63: return '' if ids.empty? (after normalize_choice_ids)
      it 'returns empty string when IDs become empty after normalization' do
        result = resolver.resolve_multi_lookup_values(multi_lookup_field, [nil, '', nil])
        expect(result).to eq('')
      end

      # Covers line 152: return '' if values.blank? in fetch_datasource_names
      it 'returns empty string when ViewHandler returns blank' do
        allow(LookupFields::ViewHandler).to receive(:get_datasource_value)
          .with(1, %w[42])
          .and_return(nil)

        result = resolver.resolve_multi_lookup_values(multi_lookup_field, [42])
        expect(result).to eq('')
      end

      it 'returns empty string when lookup fails' do
        allow(LookupFields::ViewHandler).to receive(:get_datasource_value)
          .and_raise(StandardError.new('Lookup failed'))

        result = resolver.resolve_multi_lookup_values(multi_lookup_field, [42])
        expect(result).to eq('')
      end
    end

    context 'with business object lookup' do
      let(:bo_lookup_field) do
        double('BOLookupField',
          bo_lookup?: true,
          bo_id: 123
        )
      end

      it 'resolves IDs to names using bo_source_values' do
        allow(resolver).to receive(:bo_source_values)
          .with(123, %w[1 2])
          .and_return([['1', 'Server A'], ['2', 'Server B']])

        result = resolver.resolve_multi_lookup_values(bo_lookup_field, [1, 2])
        expect(result).to eq('Server A, Server B')
      end

      it 'returns empty string when bo_source_values returns blank' do
        allow(resolver).to receive(:bo_source_values)
          .with(123, %w[1])
          .and_return([])

        result = resolver.resolve_multi_lookup_values(bo_lookup_field, [1])
        expect(result).to eq('')
      end
    end
  end

  describe '#resolve_single_lookup_value' do
    context 'with data source lookup' do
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

        result = resolver.resolve_single_lookup_value(lookup_field, 42)
        expect(result).to eq('John Doe')
      end

      it 'returns empty string for blank ID' do
        result = resolver.resolve_single_lookup_value(lookup_field, nil)
        expect(result).to eq('')
      end

      it 'returns empty string when lookup fails' do
        allow(LookupFields::ViewHandler).to receive(:get_datasource_value)
          .and_raise(StandardError.new('Lookup failed'))

        result = resolver.resolve_single_lookup_value(lookup_field, 42)
        expect(result).to eq('')
      end
    end

    context 'with business object lookup' do
      let(:bo_lookup_field) do
        double('BOLookupField',
          bo_lookup?: true,
          bo_id: 123
        )
      end

      it 'resolves single ID to name using bo_source_values' do
        allow(resolver).to receive(:bo_source_values)
          .with(123, %w[1])
          .and_return([['1', 'Server A']])

        result = resolver.resolve_single_lookup_value(bo_lookup_field, 1)
        expect(result).to eq('Server A')
      end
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

    let(:multi_select_field) do
      double('MultiSelectField',
        multi_select_dropdown?: true,
        choices: [
          double('Choice1', id: 'uuid-1', value: 'Option A')
        ]
      )
    end

    let(:multi_lookup_field) do
      double('MultiLookupField',
        multi_select_dropdown?: false,
        multi_lookup_field?: true,
        lookup_field?: false,
        bo_lookup?: false,
        data_source: 1
      )
    end

    let(:single_lookup_field) do
      double('SingleLookupField',
        multi_select_dropdown?: false,
        multi_lookup_field?: false,
        lookup_field?: true,
        bo_lookup?: false,
        data_source: 1
      )
    end

    # Single dropdown sends display value directly (no resolution needed)
    let(:single_dropdown_field) do
      double('SingleDropdownField',
        multi_select_dropdown?: false,
        multi_lookup_field?: false,
        lookup_field?: false
      )
    end

    it 'returns original value for regular fields' do
      result = resolver.resolve_field_display_value(regular_field, 'Hello World')
      expect(result).to eq('Hello World')
    end

    it 'returns original value when field is nil' do
      result = resolver.resolve_field_display_value(nil, 'Hello World')
      expect(result).to eq('Hello World')
    end

    it 'returns empty string when value is blank' do
      result = resolver.resolve_field_display_value(regular_field, nil)
      expect(result).to eq('')
    end

    it 'resolves multi-select dropdown values' do
      result = resolver.resolve_field_display_value(multi_select_field, ['uuid-1'])
      expect(result).to eq('Option A')
    end

    it 'resolves multi-lookup values' do
      allow(LookupFields::ViewHandler).to receive(:get_datasource_value)
        .with(1, %w[42])
        .and_return([[42, 'John Doe']])

      result = resolver.resolve_field_display_value(multi_lookup_field, [42])
      expect(result).to eq('John Doe')
    end

    it 'resolves single lookup values' do
      allow(LookupFields::ViewHandler).to receive(:get_datasource_value)
        .with(1, %w[42])
        .and_return([[42, 'John Doe']])

      result = resolver.resolve_field_display_value(single_lookup_field, 42)
      expect(result).to eq('John Doe')
    end

    it 'returns single dropdown value as-is (UI sends display value)' do
      result = resolver.resolve_field_display_value(single_dropdown_field, 'Option B')
      expect(result).to eq('Option B')
    end
  end

  describe '#normalize_choice_ids (protected)' do
    it 'converts array of integers to array of strings' do
      result = resolver.send(:normalize_choice_ids, [1, 2, 3])
      expect(result).to eq(%w[1 2 3])
    end

    it 'handles UUIDs' do
      result = resolver.send(:normalize_choice_ids, %w[uuid-1 uuid-2])
      expect(result).to eq(%w[uuid-1 uuid-2])
    end

    it 'removes blank values' do
      result = resolver.send(:normalize_choice_ids, [1, nil, '', 2])
      expect(result).to eq(%w[1 2])
    end

    it 'handles single value wrapped in Array()' do
      result = resolver.send(:normalize_choice_ids, 42)
      expect(result).to eq(%w[42])
    end

    it 'splits comma-separated string into array of strings (covers line 114)' do
      result = resolver.send(:normalize_choice_ids, '1,2,3')
      expect(result).to eq(%w[1 2 3])
    end

    it 'normalizes comma-separated string with spaces and trims to strings' do
      result = resolver.send(:normalize_choice_ids, 'uuid-a,uuid-b,uuid-c')
      expect(result).to eq(%w[uuid-a uuid-b uuid-c])
    end
  end
end
