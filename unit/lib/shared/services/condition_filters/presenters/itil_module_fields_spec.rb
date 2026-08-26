# frozen_string_literal: true

# Provide minimal Base presenter constant (no methods) to satisfy inheritance at require-time
module Shared
  module Services
    module ConditionFilters
      module Presenters
        class Base; end
      end
    end
  end
end

require "#{ROOT}/lib/shared/services/condition_filters/presenters/itil_module_fields"

RSpec.describe Shared::Services::ConditionFilters::Presenters::ItilModuleFields, type: :unit do
  let(:field) { double('Field') }
  subject(:presenter) { described_class.allocate.tap { |p| p.instance_variable_set(:@field, field) } }

  before do
    # Provide the `field` reader expected by the presenter's methods
    allow(presenter).to receive(:field).and_return(field)
  end

  describe '#field_choices' do
    it 'delegates to field.choices_hash(true)' do
      expect(field).to receive(:choices_hash).with(true).and_return(%w[a b])
      expect(presenter.field_choices).to eq(%w[a b])
    end
  end

  describe '#nested_field?' do
    it 'delegates to field.dependent_field?' do
      expect(field).to receive(:dependent_field?).and_return(true)
      expect(presenter.nested_field?).to eq(true)
    end
  end

  describe '#customise_choices?' do
    it 'is true only when field_type equals custom_dropdown' do
      allow(presenter).to receive(:field_type).and_return('custom_dropdown')
      expect(presenter.customise_choices?).to eq(true)
      allow(presenter).to receive(:field_type).and_return('text')
      expect(presenter.customise_choices?).to eq(false)
    end
  end

  describe '#customised_choices' do
    it 'memoizes and returns picklist values mapping display_id -> value' do
      choice1 = double('Choice', display_id: 10, value: 'A')
      choice2 = double('Choice', display_id: 20, value: 'B')
      expect(field).to receive(:picklist_values).and_return([choice1, choice2]).once

      expect(presenter.customised_choices).to eq({ 10 => 'A', 20 => 'B' })
      expect(presenter.customised_choices).to eq({ 10 => 'A', 20 => 'B' })
    end
  end

  describe '#nested_field_info' do
    it 'adds nested choices, levels and detailed info' do
      allow(presenter).to receive(:nested_choices).and_return({ '1,2' => 'A > B' })
      allow(field).to receive(:nested_levels).and_return([{ name: 'level1' }, { name: 'level2' }])
      allow(presenter).to receive(:populate_nested_field_sub_levels).and_return([{ name: 'level2' }])

      data = presenter.send(:nested_field_info, { name: 'category' })
      expect(data[:nested_choices]).to eq({ '1,2' => 'A > B' })
      expect(data[:nested_levels]).to eq(%w[level1 level2])
      expect(data[:nested_field_detailed_info]).to eq([{ name: 'level2' }])
    end
  end

  describe 'nested choice construction' do
    it 'builds nested choices recursively' do
      fields = [
        { id: 1, value: 'A', nested_options: [
          { id: 2, value: 'B', nested_options: [] }
        ]}
      ]
      result = presenter.send(:build_choices, fields, [], [], {})
      expect(result).to eq({ '1' => 'A', '1,2' => 'A > B' })
    end
  end

  describe '#nested_choices and #dependent_field_hash' do
    it 'delegates dependent_field_hash to field.api_nested_choice_display_id and passes to build_choices' do
      fields_payload = [{ id: 1, value: 'A', nested_options: [] }]
      expect(field).to receive(:api_nested_choice_display_id).and_return(fields_payload)
      expect(presenter).to receive(:build_choices).with(fields_payload).and_return({ '1' => 'A' })
      expect(presenter.send(:nested_choices)).to eq({ '1' => 'A' })
    end
  end

  describe '#populate_nested_field_sub_levels' do
    it 'uses level2 map for first level and level3 map for subsequent levels' do
      level2_map = { 'L2K' => 'L2V' }
      level3_map = { 'L3K' => 'L3V' }
      allow(presenter).to receive(:construct_nested_field_choice_map).and_return({ level2: level2_map, level3: level3_map })
      allow(field).to receive(:translated_nested_levels).and_return([
        { name: 'L1', label: 'Level 1' },
        { name: 'L2', label: 'Level 2' }
      ])

      expect(presenter).to receive(:nested_field_data).with({ name: 'L1', label: 'Level 1' }, level2_map).ordered.and_return(:L1)
      expect(presenter).to receive(:nested_field_data).with({ name: 'L2', label: 'Level 2' }, level3_map).ordered.and_return(:L2)

      expect(presenter.send(:populate_nested_field_sub_levels)).to eq([:L1, :L2])
    end
  end

  describe '#construct_nested_field_choice_map and #nested_field_data' do
    it 'constructs level2 and level3 maps and formats nested field data' do
      # Build a chain of choices
      level3 = double('Level3', value: 'L3', translated_value: 'Level 3')
      sub_choice = double('SubChoice', value: 'L2', translated_value: 'Level 2', item_picklist_values: [level3])
      top_choice = double('TopChoice', sub_picklist_values: [sub_choice])
      allow(field).to receive(:category_field?).and_return(false)
      allow(field).to receive(:send).with(:level1_choices).and_return([top_choice])

      hsh = presenter.send(:construct_nested_field_choice_map)
      expect(hsh[:level2]).to eq({ 'L2' => 'Level 2' })
      expect(hsh[:level3]).to eq({ 'L3' => 'Level 3' })

      level_info = presenter.send(:nested_field_data, { name: 'lvl', label: 'Lvl' }, { 'K' => 'V' })
      expect(level_info).to eq({
        name: 'lvl',
        label: 'Lvl',
        field_type: 'custom_dropdown',
        dom_type: 'dropdown_blank',
        ignore_action: true,
        choices: { 'K' => 'V' }
      })
    end
  end

  describe '#level1_choices' do
    it 'fetches category_field choices when field is category_field' do
      account = double('Account')
      allow(field).to receive(:category_field?).and_return(true)
      presenter.instance_variable_set(:@current_account, account)
      expect(account).to receive(:category_field_choices).with([:sub_picklist_values]).and_return([:ok])
      expect(presenter.send(:level1_choices)).to eq([:ok])
    end

    it 'delegates to field.level1_choices otherwise' do
      allow(field).to receive(:category_field?).and_return(false)
      expect(field).to receive(:send).with(:level1_choices).and_return([:ok])
      expect(presenter.send(:level1_choices)).to eq([:ok])
    end
  end
end
