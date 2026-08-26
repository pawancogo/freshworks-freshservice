# frozen_string_literal: true

require 'rails_helper'

RSpec.describe FormService::Formula::FieldHandler, type: :unit do
  include ::Catalog::ItemHelper

  let(:category) { create_service_category }

  # Helper to create adapter from catalog item
  def create_adapter(item)
    FormService::Formula::Adapters::CatalogItemAdapter.new(item)
  end

  before do
    allow_any_instance_of(Account).to receive(:features_included?).and_call_original
    allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
    allow_any_instance_of(Account).to receive(:itsm_sr_new_fields?).and_return(true)
    allow_any_instance_of(Account).to receive(:support_v2?).and_return(true)
  end

  describe '.call' do
    context 'when formula features are enabled' do
      let(:catalog_item) do
        item = create_service_item(category.id, name: 'Test Item', cost: 100.0)
        add_formula_field(item, "concat({{name}}, ' - Computed')")
        item.reload
        item
      end

      it 'computes formula values and merges into attributes' do
        attributes = { 'text_field_1' => 'Some value' }

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: true, results: [{ 'result' => 'Test Item - Computed' }] }
        )

        described_class.call(
          adapter: create_adapter(catalog_item),
          attributes: attributes
        )

        formula_field = catalog_item.flat_fields.find(&:formula_field?)
        expect(attributes[formula_field.name]).to eq('Test Item - Computed')
      end

      it 'preserves existing attributes' do
        attributes = { 'text_field_1' => 'Original value' }

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: true, results: [{ 'result' => 'Computed' }] }
        )

        described_class.call(
          adapter: create_adapter(catalog_item),
          attributes: attributes
        )

        expect(attributes['text_field_1']).to eq('Original value')
      end
    end

    context 'when formula features are disabled' do
      before do
        allow_any_instance_of(Account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
      end

      let(:catalog_item) do
        item = create_service_item(category.id, name: 'Test Item')
        add_formula_field(item, "{{name}}")
        item.reload
        item
      end

      it 'does not compute formulas' do
        attributes = {}

        expect(ExpressionEvaluationService).not_to receive(:call)

        described_class.call(
          adapter: create_adapter(catalog_item),
          attributes: attributes
        )

        expect(attributes).to be_empty
      end
    end

    context 'when catalog item has no formula fields' do
      let(:catalog_item) do
        item = create_service_item(category.id, name: 'Test Item')
        add_text_field(item, 'description')
        item.reload
        item
      end

      it 'does not compute formulas' do
        attributes = { 'description' => 'Some text' }

        expect(ExpressionEvaluationService).not_to receive(:call)

        described_class.call(
          adapter: create_adapter(catalog_item),
          attributes: attributes
        )

        expect(attributes.keys).to eq(['description'])
      end
    end

    context 'when an error occurs' do
      let(:catalog_item) do
        item = create_service_item(category.id, name: 'Test Item')
        add_formula_field(item, "{{name}}")
        item.reload
        item
      end

      it 'logs error message and backtrace and does not raise' do
        attributes = {}

        error = StandardError.new('Test error')
        error.set_backtrace(%w[line1 line2])

        # Stub FieldComputer to raise error (bypassing its own error handling)
        field_computer_double = instance_double(FormService::Formula::FieldComputer)
        allow(FormService::Formula::FieldComputer).to receive(:new).and_return(field_computer_double)
        allow(field_computer_double).to receive(:compute_with_operands).and_raise(error)

        expect(Rails.logger).to receive(:error).with(/FieldHandler.call error: Test error/)
        expect(Rails.logger).to receive(:error).with(/line1/)

        expect do
          described_class.call(
            adapter: create_adapter(catalog_item),
            attributes: attributes
          )
        end.not_to raise_error
      end

      it 'does not modify attributes when error occurs' do
        attributes = { 'existing_field' => 'value' }

        allow(ExpressionEvaluationService).to receive(:call).and_raise(StandardError.new('Test error'))
        allow(Rails.logger).to receive(:error)

        described_class.call(
          adapter: create_adapter(catalog_item),
          attributes: attributes
        )

        expect(attributes).to eq({ 'existing_field' => 'value' })
      end
    end
  end

  describe '#retry_formula_sync_after_commit? and #retry_after_seconds' do
    let(:catalog_item) do
      item = create_service_item(category.id, name: 'Test Item', cost: 100.0)
      add_formula_field(item, "concat({{name}}, ' - Computed')")
      item.reload
      item
    end

    it 'defaults retry_formula_sync_after_commit? to false' do
      handler = described_class.new(adapter: create_adapter(catalog_item), attributes: {})
      expect(handler.retry_formula_sync_after_commit?).to be false
      expect(handler.retry_formula_sync_after_commit).to be false
    end

    it 'defaults retry_after_seconds to nil' do
      handler = described_class.new(adapter: create_adapter(catalog_item), attributes: {})

      expect(handler.retry_after_seconds).to be_nil
    end

    context 'when FieldComputer reports rate limiting' do
      it 'sets retry_formula_sync_after_commit to true and retry_after_seconds' do
        attributes = { 'text_field_1' => 'Some value' }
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

        handler = described_class.call(
          adapter: create_adapter(catalog_item),
          attributes: attributes
        )

        expect(handler.retry_formula_sync_after_commit?).to be true
        expect(handler.retry_formula_sync_after_commit).to be true
        expect(handler.retry_after_seconds).to eq(30)
      end
    end

    context 'when FieldComputer is not rate limited' do
      it 'keeps retry_formula_sync_after_commit as false and retry_after_seconds as nil' do
        attributes = { 'text_field_1' => 'Some value' }

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          { success: true, results: [{ 'result' => 'Test Item - Computed' }] }
        )

        handler = described_class.call(
          adapter: create_adapter(catalog_item),
          attributes: attributes
        )

        expect(handler.retry_formula_sync_after_commit?).to be false
        expect(handler.retry_after_seconds).to be_nil
      end
    end

    context 'when rate_limit error uses symbol key' do
      it 'sets retry flags correctly with symbol code key' do
        attributes = {}

        allow(ExpressionEvaluationService).to receive(:call).with(
          action: :bulk_evaluate,
          params: anything
        ).and_return(
          {
            success: false,
            errors: [{ code: 'rate_limit', message: 'Too many requests' }],
            retry_after_seconds: 60
          }
        )

        handler = described_class.call(
          adapter: create_adapter(catalog_item),
          attributes: attributes
        )

        expect(handler.retry_formula_sync_after_commit?).to be true
        expect(handler.retry_after_seconds).to eq(60)
      end
    end

    context 'when error occurs during computation' do
      it 'does not set retry flags on non-rate-limit errors' do
        attributes = {}

        field_computer_double = instance_double(FormService::Formula::FieldComputer)
        allow(FormService::Formula::FieldComputer).to receive(:new).and_return(field_computer_double)
        allow(field_computer_double).to receive(:compute_with_operands).and_raise(StandardError.new('unexpected'))
        allow(Rails.logger).to receive(:error)

        handler = described_class.call(
          adapter: create_adapter(catalog_item),
          attributes: attributes
        )

        expect(handler.retry_formula_sync_after_commit?).to be false
        expect(handler.retry_after_seconds).to be_nil
      end
    end
  end

  describe '#build_operand_values_from_attributes' do
    let(:catalog_item) do
      item = create_service_item(category.id, name: 'Test Item', cost: 50.0)
      item.reload
      item
    end

    it 'includes default item field operands' do
      attributes = {}

      handler = described_class.new(adapter: create_adapter(catalog_item), attributes: attributes)
      result = handler.send(:build_operand_values_from_attributes)

      expect(result['name']).to eq('Test Item')
      expect(result['cost']).to eq(50.0)
    end

    it 'includes custom field values from attributes' do
      account_id = Account.current.id.to_s
      attributes = { "cf_quantity_#{account_id}" => 5, "cf_price_#{account_id}" => 10.5 }

      # Mock find_field_by_name to return non-nil for these custom fields
      # (they don't exist in the catalog_item but we want to test the logic)
      # Include all methods checked by resolve_field_display_value
      adapter = create_adapter(catalog_item)
      allow(adapter).to receive(:find_field_by_name).and_call_original
      allow(adapter).to receive(:find_field_by_name).with("cf_quantity_#{account_id}").and_return(
        double('cf_quantity',
          nested_field?: false,
          multi_select_field?: false,
          multi_select_dropdown?: false,
          multi_lookup_field?: false,
          lookup_field?: false
        )
      )
      allow(adapter).to receive(:find_field_by_name).with("cf_price_#{account_id}").and_return(
        double('cf_price',
          nested_field?: false,
          multi_select_field?: false,
          multi_select_dropdown?: false,
          multi_lookup_field?: false,
          lookup_field?: false
        )
      )

      handler = described_class.new(adapter: adapter, attributes: attributes)
      result = handler.send(:build_operand_values_from_attributes)

      expect(result['cf_quantity']).to eq(5)
      expect(result['cf_price']).to eq(10.5)
    end

    context 'with nested dependent custom fields (level 2 and level 3)' do
      # Dependent child fields use internal names like cf_02_* while api_name uses cd_* (placeholders / evalserv).
      # FieldHandler maps operands to cf_<api_name> so formulas can reference {{cf_cd_02_dep_two}} style keys.
      it 'uses cf_<api_name> as operand keys when nested_field? is true' do
        account_id = Account.current.id.to_s
        level2_full = "cf_02_dep_two_#{account_id}"
        level3_full = "cf_03_dep_three_#{account_id}"

        attributes = {
          level2_full => 'Level two choice',
          level3_full => 'Level three choice'
        }

        adapter = create_adapter(catalog_item)
        allow(adapter).to receive(:find_field_by_name).and_call_original
        allow(adapter).to receive(:find_field_by_name).with(level2_full).and_return(
          double('nested_level_2_field',
                 nested_field?: true,
                 api_name: 'cd_02_dep_two',
                 multi_select_field?: false,
                 multi_select_dropdown?: false,
                 multi_lookup_field?: false,
                 lookup_field?: false)
        )
        allow(adapter).to receive(:find_field_by_name).with(level3_full).and_return(
          double('nested_level_3_field',
                 nested_field?: true,
                 api_name: 'cd_03_dep_three',
                 multi_select_field?: false,
                 multi_select_dropdown?: false,
                 multi_lookup_field?: false,
                 lookup_field?: false)
        )

        handler = described_class.new(adapter: adapter, attributes: attributes)
        result = handler.send(:build_operand_values_from_attributes)

        expect(result['cf_cd_02_dep_two']).to eq('Level two choice')
        expect(result['cf_cd_03_dep_three']).to eq('Level three choice')
        expect(result).not_to have_key('cf_02_dep_two')
        expect(result).not_to have_key('cf_03_dep_three')
      end
    end

    # Branch: nested_field? alone is insufficient — rewrite requires field_name_str.start_with?('cf_').
    context 'when nested_field? is true but attribute key does not start with cf_' do
      it 'keeps operand_key as name with account suffix stripped (no cf_<api_name> rewrite)' do
        account_id = Account.current.id.to_s
        full_name = "nested_non_cf_field_#{account_id}"

        attributes = { full_name => 'operand value' }

        adapter = create_adapter(catalog_item)
        allow(adapter).to receive(:find_field_by_name).and_call_original
        allow(adapter).to receive(:find_field_by_name).with(full_name).and_return(
          double('nested_field_without_cf_prefix',
                 nested_field?: true,
                 api_name: 'cd_99_should_not_apply',
                 multi_select_field?: false,
                 multi_select_dropdown?: false,
                 multi_lookup_field?: false,
                 lookup_field?: false)
        )

        handler = described_class.new(adapter: adapter, attributes: attributes)
        result = handler.send(:build_operand_values_from_attributes)

        expect(result['nested_non_cf_field']).to eq('operand value')
        expect(result).not_to have_key('cf_cd_99_should_not_apply')
      end
    end

    it 'ignores non-custom field attributes' do
      attributes = { 'text_field_1' => 'Some value', 'quantity' => 10 }

      handler = described_class.new(adapter: create_adapter(catalog_item), attributes: attributes)
      result = handler.send(:build_operand_values_from_attributes)

      expect(result).not_to have_key('text_field_1')
      expect(result).not_to have_key('quantity')
      expect(result['name']).to eq('Test Item')
    end

    # Covers line 68: next if operand_values.key?(operand_key)
    # Skips custom field if its operand key matches a default operand
    it 'skips custom fields whose operand key matches a default operand' do
      account_id = Account.current.id.to_s
      # cf_name_1 -> operand_key 'cf_name', but let's test with 'name' suffix
      # Default operands include 'name', 'cost', 'category_name'
      # If a custom field's stripped name equals a default operand, it's skipped
      attributes = { "cf_name_#{account_id}" => 'Custom Name Value' }

      adapter = create_adapter(catalog_item)
      # Mock find_field_by_name to return a valid field
      allow(adapter).to receive(:find_field_by_name).and_call_original
      allow(adapter).to receive(:find_field_by_name).with("cf_name_#{account_id}").and_return(
        double('cf_name_field',
          nested_field?: false,
          multi_select_field?: false,
          multi_select_dropdown?: false,
          multi_lookup_field?: false,
          lookup_field?: false
        )
      )

      # Override default_operands to include 'cf_name' to trigger line 68
      allow(adapter).to receive(:default_operands).and_return({
        'name' => 'Test Item',
        'cost' => 50.0,
        'cf_name' => 'Default CF Name' # This makes cf_name already in operand_values
      })

      handler = described_class.new(adapter: adapter, attributes: attributes)
      result = handler.send(:build_operand_values_from_attributes)

      # cf_name should keep the default value, not be overwritten by the attribute
      expect(result['cf_name']).to eq('Default CF Name')
    end

    context 'with multi-select dropdown fields' do
      # UI sends choice IDs for multi-select dropdowns
      let(:multi_select_dropdown) do
        double('MultiSelectDropdown',
          name: "multi_one_#{Account.current.id}",
          nested_field?: false,
          multi_select_dropdown?: true,
          multi_lookup_field?: false,
          lookup_field?: false,
          choices: [
            double('Choice1', id: 'uuid-1', value: 'Choice 1'),
            double('Choice2', id: 'uuid-2', value: 'Choice 2'),
            double('Choice3', id: 'uuid-3', value: 'Choice 3')
          ]
        )
      end

      before do
        allow_any_instance_of(FormService::Formula::Adapters::CatalogItemAdapter)
          .to receive(:find_field_by_name)
          .and_return(nil)
        allow_any_instance_of(FormService::Formula::Adapters::CatalogItemAdapter)
          .to receive(:find_field_by_name)
          .with("multi_one_#{Account.current.id}")
          .and_return(multi_select_dropdown)
      end

      it 'resolves choice IDs to display values' do
        account_id = Account.current.id.to_s
        # UI sends choice IDs
        attributes = { "multi_one_#{account_id}" => %w[uuid-1 uuid-3] }

        handler = described_class.new(adapter: create_adapter(catalog_item), attributes: attributes)
        result = handler.send(:build_operand_values_from_attributes)

        expect(result['multi_one']).to eq('Choice 1, Choice 3')
      end

      it 'handles empty values' do
        account_id = Account.current.id.to_s
        attributes = { "multi_one_#{account_id}" => [] }

        handler = described_class.new(adapter: create_adapter(catalog_item), attributes: attributes)
        result = handler.send(:build_operand_values_from_attributes)

        expect(result['multi_one']).to eq('')
      end
    end

    context 'with multi-lookup fields' do
      # UI sends IDs for multi-lookup, need to resolve
      let(:multi_lookup_field) do
        double('MultiLookupField',
          name: "multi_lookup_#{Account.current.id}",
          nested_field?: false,
          multi_select_dropdown?: false,
          multi_lookup_field?: true,
          lookup_field?: false,
          bo_lookup?: false,
          data_source: 1
        )
      end

      before do
        allow_any_instance_of(FormService::Formula::Adapters::CatalogItemAdapter)
          .to receive(:find_field_by_name)
          .and_return(nil)
        allow_any_instance_of(FormService::Formula::Adapters::CatalogItemAdapter)
          .to receive(:find_field_by_name)
          .with("multi_lookup_#{Account.current.id}")
          .and_return(multi_lookup_field)
      end

      it 'resolves IDs to names' do
        allow(LookupFields::ViewHandler).to receive(:get_datasource_value)
          .with(1, %w[1 2])
          .and_return([[1, 'John Doe'], [2, 'Jane Smith']])

        account_id = Account.current.id.to_s
        attributes = { "multi_lookup_#{account_id}" => %w[1 2] }

        handler = described_class.new(adapter: create_adapter(catalog_item), attributes: attributes)
        result = handler.send(:build_operand_values_from_attributes)

        expect(result['multi_lookup']).to eq('John Doe, Jane Smith')
      end
    end

    context 'with single lookup fields' do
      let(:single_lookup_field) do
        double('SingleLookupField',
          name: "cf_lookup_#{Account.current.id}",
          nested_field?: false,
          multi_select_dropdown?: false,
          multi_lookup_field?: false,
          lookup_field?: true,
          bo_lookup?: false,
          data_source: 1
        )
      end

      before do
        allow_any_instance_of(FormService::Formula::Adapters::CatalogItemAdapter)
          .to receive(:find_field_by_name)
          .and_return(nil)
        allow_any_instance_of(FormService::Formula::Adapters::CatalogItemAdapter)
          .to receive(:find_field_by_name)
          .with("cf_lookup_#{Account.current.id}")
          .and_return(single_lookup_field)
      end

      it 'resolves single ID to name' do
        allow(LookupFields::ViewHandler).to receive(:get_datasource_value)
          .with(1, %w[42])
          .and_return([[42, 'John Doe']])

        account_id = Account.current.id.to_s
        attributes = { "cf_lookup_#{account_id}" => '42' }

        handler = described_class.new(adapter: create_adapter(catalog_item), attributes: attributes)
        result = handler.send(:build_operand_values_from_attributes)

        expect(result['cf_lookup']).to eq('John Doe')
      end
    end

    context 'with fields not in item' do
      before do
        allow_any_instance_of(FormService::Formula::Adapters::CatalogItemAdapter)
          .to receive(:find_field_by_name)
          .and_return(nil)
      end

      it 'skips fields not found in item' do
        account_id = Account.current.id.to_s
        attributes = { "unknown_field_#{account_id}" => 'some value' }

        handler = described_class.new(adapter: create_adapter(catalog_item), attributes: attributes)
        result = handler.send(:build_operand_values_from_attributes)

        expect(result).not_to have_key('unknown_field')
      end
    end
  end

  describe '#extract_operand_value_for_field' do
    let(:catalog_item) do
      item = create_service_item(category.id, name: 'Test Item')
      item.reload
      item
    end

    let(:regular_field) do
      double('RegularField',
        multi_select_dropdown?: false,
        multi_lookup_field?: false,
        lookup_field?: false
      )
    end

    let(:multi_select_dropdown) do
      double('MultiSelectDropdown',
        multi_select_dropdown?: true,
        multi_lookup_field?: false,
        lookup_field?: false,
        choices: [
          double('Choice1', id: 'uuid-1', value: 'Option A'),
          double('Choice2', id: 'uuid-2', value: 'Option B')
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

    it 'returns raw value for regular fields' do
      handler = described_class.new(adapter: create_adapter(catalog_item), attributes: {})
      result = handler.send(:extract_operand_value_for_field, regular_field, 'Hello World')

      expect(result).to eq('Hello World')
    end

    it 'resolves choice IDs to display values for multi-select dropdown' do
      handler = described_class.new(adapter: create_adapter(catalog_item), attributes: {})
      # UI sends choice IDs
      result = handler.send(:extract_operand_value_for_field, multi_select_dropdown, %w[uuid-1 uuid-2])

      expect(result).to eq('Option A, Option B')
    end

    it 'returns empty string for empty multi-select dropdown' do
      handler = described_class.new(adapter: create_adapter(catalog_item), attributes: {})
      result = handler.send(:extract_operand_value_for_field, multi_select_dropdown, [])

      expect(result).to eq('')
    end

    it 'resolves IDs for multi-lookup field' do
      allow(LookupFields::ViewHandler).to receive(:get_datasource_value)
        .with(1, %w[1 2])
        .and_return([[1, 'John Doe'], [2, 'Jane Smith']])

      handler = described_class.new(adapter: create_adapter(catalog_item), attributes: {})
      result = handler.send(:extract_operand_value_for_field, multi_lookup_field, %w[1 2])

      expect(result).to eq('John Doe, Jane Smith')
    end

    it 'resolves ID for single lookup field' do
      allow(LookupFields::ViewHandler).to receive(:get_datasource_value)
        .with(1, %w[42])
        .and_return([[42, 'John Doe']])

      handler = described_class.new(adapter: create_adapter(catalog_item), attributes: {})
      result = handler.send(:extract_operand_value_for_field, single_lookup_field, '42')

      expect(result).to eq('John Doe')
    end
  end

  describe '#map_results_to_field_names' do
    let(:catalog_item) do
      item = create_service_item(category.id, name: 'Test Item')
      add_formula_field(item, "{{name}}")
      item.reload
      item
    end

    it 'maps column_name keys to field.name keys' do
      formula_field = catalog_item.flat_fields.find(&:formula_field?)
      column_results = { formula_field.column_name => 'Computed Value' }

      handler = described_class.new(adapter: create_adapter(catalog_item), attributes: {})
      result = handler.send(:map_results_to_field_names, column_results)

      expect(result[formula_field.name]).to eq('Computed Value')
      expect(result).not_to have_key(formula_field.column_name)
    end

    it 'returns empty hash when column_results is blank' do
      handler = described_class.new(adapter: create_adapter(catalog_item), attributes: {})
      result = handler.send(:map_results_to_field_names, {})
      expect(result).to eq({})
    end

    it 'returns empty hash when column_results is nil' do
      handler = described_class.new(adapter: create_adapter(catalog_item), attributes: {})
      result = handler.send(:map_results_to_field_names, nil)
      expect(result).to eq({})
    end

    it 'only maps fields that exist in column_results' do
      column_results = { 'unknown_column' => 'Some value' }

      handler = described_class.new(adapter: create_adapter(catalog_item), attributes: {})
      result = handler.send(:map_results_to_field_names, column_results)

      expect(result).to be_empty
    end
  end

  # Helper methods
  def add_text_field(item, field_name)
    field = get_field({ type: :custom_text, label: field_name.titleize })
    existing_fields = item.fields.as_json || []
    item.fields = (existing_fields + [field])
    item.save!
    item.reload
  end

  def add_formula_field(item, expression)
    formula_count = item.flat_fields.count(&:formula_field?)
    label = "Formula Text #{formula_count + 1}"

    field_hash = get_field({ type: :custom_text, formula: true, expression: expression, label: label })
    existing_fields = item.fields.as_json || []
    item.fields = (existing_fields + [field_hash])
    item.save!
    item.reload
  end
end
