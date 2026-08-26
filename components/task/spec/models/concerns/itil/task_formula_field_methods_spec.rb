# frozen_string_literal: true

require 'spec_helper'

# Tests for the Itil::TaskFormulaFieldMethods concern in isolation.
# Behaviour when included in Itil::ItTaskFormField is covered by
# spec/models/itil/it_task_form_field_spec.rb.
RSpec.describe Itil::TaskFormulaFieldMethods, type: :unit do
  # Build a minimal host class that includes both the shared FieldMethods and
  # this concern so we can exercise method resolution order.
  let(:host_class) do
    klass = Class.new do
      extend ActiveModel::Callbacks
      define_model_callbacks :save

      include Formserv::Formula::FieldMethods
      include Itil::TaskFormulaFieldMethods
    end
    klass.const_set(:DEFAULT_FORMULA_OPERANDS, %w[title due_date].freeze)
    klass
  end

  subject(:obj) { host_class.new }

  # ---------------------------------------------------------------------------
  # Constants
  # ---------------------------------------------------------------------------

  describe 'TASK_FORMULA_PREFIXES' do
    it 'covers all supported formula output types' do
      expected_keys = %w[text decimal number boolean date date_time]
      expect(described_class::TASK_FORMULA_PREFIXES.keys).to match_array(expected_keys)
    end

    it 'uses the gf_formula_ naming convention for every entry' do
      described_class::TASK_FORMULA_PREFIXES.each_value do |prefix|
        expect(prefix).to start_with('gf_formula_')
      end
    end

    it 'does not contain _ri_ (which is catalog-specific)' do
      described_class::TASK_FORMULA_PREFIXES.each_value do |prefix|
        expect(prefix).not_to include('_ri_')
      end
    end
  end

  describe 'TASK_FORMULA_COLUMN_SLOT_REGEX' do
    subject(:regex) { described_class::TASK_FORMULA_COLUMN_SLOT_REGEX }

    it 'matches a task formula column name and captures the slot' do
      %w[gf_formula_str_01 gf_formula_num_05 gf_formula_date_time_03].each do |col|
        expect(col).to match(regex)
        expect(col.match(regex)[1]).to match(/^\d+$/)
      end
    end

    it 'does not require _ri_ before the digits' do
      expect('gf_formula_bool_02'.match(regex)[1]).to eq('02')
    end
  end

  # ---------------------------------------------------------------------------
  # Instance methods
  # ---------------------------------------------------------------------------

  describe '#has_section?' do
    it 'returns false unconditionally' do
      expect(obj.has_section?).to eq(false)
    end
  end

  describe '#formula_prefixes_mapping' do
    it 'returns TASK_FORMULA_PREFIXES' do
      expect(obj.send(:formula_prefixes_mapping)).to eq(described_class::TASK_FORMULA_PREFIXES)
    end

    it 'overrides the catalog FORMULA_PREFIXES from Formserv::Formula::FieldMethods' do
      expect(obj.send(:formula_prefixes_mapping)).not_to eq(Formserv::Formula::FieldMethods::FORMULA_PREFIXES)
    end
  end

  describe '#generate_formula_column_name' do
    it 'concatenates prefix and zero-padded slot (no _ri_ segment)' do
      expect(obj.send(:generate_formula_column_name, 'gf_formula_str_', 1)).to eq('gf_formula_str_01')
      expect(obj.send(:generate_formula_column_name, 'gf_formula_bool_', 5)).to eq('gf_formula_bool_05')
    end

    it 'differs from the catalog default which would embed _ri_' do
      # Catalog default: "formula_str_ri_01"
      catalog_field = Catalog::ItemFormField.new
      task_result   = obj.send(:generate_formula_column_name, 'gf_formula_str_', 1)
      catalog_result = catalog_field.send(:generate_formula_column_name, 'formula_str_', 1)
      expect(task_result).not_to eq(catalog_result)
      expect(task_result).not_to include('_ri_')
      expect(catalog_result).to include('_ri_')
    end
  end

  describe '#formula_column_slot_regex' do
    it 'returns TASK_FORMULA_COLUMN_SLOT_REGEX' do
      expect(obj.send(:formula_column_slot_regex)).to eq(described_class::TASK_FORMULA_COLUMN_SLOT_REGEX)
    end

    it 'extracts the slot number from a task column name' do
      regex = obj.send(:formula_column_slot_regex)
      expect('gf_formula_dec_04'.match(regex)[1]).to eq('04')
    end

    it 'differs from the catalog constant which requires _ri_' do
      expect(obj.send(:formula_column_slot_regex)).not_to eq(
        FormService::Formula::FieldConstants::FORMULA_COLUMN_SLOT_REGEX
      )
    end
  end

  describe '#formula_default_operands' do
    it 'returns the host class DEFAULT_FORMULA_OPERANDS' do
      expect(obj.send(:formula_default_operands)).to eq(%w[title due_date])
    end

    it 'picks up operands from the concrete class, not the concern itself' do
      another_class = Class.new do
        extend ActiveModel::Callbacks
        define_model_callbacks :save

        include Formserv::Formula::FieldMethods
        include Itil::TaskFormulaFieldMethods
      end
      another_class.const_set(:DEFAULT_FORMULA_OPERANDS, %w[custom_op].freeze)
      expect(another_class.new.send(:formula_default_operands)).to eq(%w[custom_op])
    end
  end

  describe '#formula_entity_key' do
    it 'returns :task' do
      expect(obj.send(:formula_entity_key)).to eq(:task)
    end

    it 'overrides the catalog default of :item' do
      catalog_field = Catalog::ItemFormField.new
      expect(catalog_field.send(:formula_entity_key)).to eq(:item)
      expect(obj.send(:formula_entity_key)).not_to eq(catalog_field.send(:formula_entity_key))
    end
  end

  describe '#process_formula_operands' do
    it 'puts all operands (default + custom) into form_fields' do
      expression = 'concat({{title}}, {{cf_text_field}})'
      operands   = %w[title cf_text_field]

      _ui_expr, item_fields, form_fields = obj.send(:process_formula_operands, expression, operands)

      expect(form_fields).to match_array(%w[title cf_text_field])
      expect(item_fields).to eq([])
    end

    it 'preserves the expression without transformation' do
      expression = 'concat({{title}}, {{cf_text_field}})'
      operands   = %w[title cf_text_field]

      ui_expr, _item_fields, _form_fields = obj.send(:process_formula_operands, expression, operands)

      expect(ui_expr).to eq(expression)
    end

    it 'ignores the strip parameter (no stripping for tasks)' do
      expression = '{{cf_url_field}}'
      operands   = %w[cf_url_field]

      ui_strip, _, fields_strip = obj.send(:process_formula_operands, expression, operands, strip: true)
      ui_no_strip, _, fields_no_strip = obj.send(:process_formula_operands, expression, operands, strip: false)

      expect(ui_strip).to eq(ui_no_strip)
      expect(fields_strip).to eq(fields_no_strip)
      expect(fields_strip).to eq(%w[cf_url_field])
    end

    it 'differs from catalog which separates default operands into item_fields' do
      catalog_field = Catalog::ItemFormField.new
      expression = 'concat({{name}}, {{cf_text_field}})'
      operands   = %w[name cf_text_field]

      _, catalog_item_fields, catalog_form_fields = catalog_field.send(:process_formula_operands, expression, operands)

      expect(catalog_item_fields).to include('name')
      expect(catalog_form_fields).not_to include('name')
    end
  end
end
