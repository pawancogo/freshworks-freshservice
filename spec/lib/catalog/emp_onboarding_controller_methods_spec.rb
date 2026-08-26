# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Catalog::EmpOnboardingControllerMethods, type: :helper do
  subject(:host) { Object.new.extend(described_class) }

  describe '#get_ci_custom_fields_data' do
    let(:kept_child) do
      double('CatalogField',
        name: 'cf_kept',
        label: 'Kept',
        lookup_field?: false,
        multi_lookup_field?: false,
        field_type: 'custom_text',
        skip_field_type?: false,
        fields: nil,
        field_options: {},
        multi_select_field?: false,
        picklist_values: [],
        nested_level_json: nil)
    end

    let(:skipped_child) do
      double('NewTypeField',
        name: 'cf_formula_in_section',
        label: 'Formula',
        lookup_field?: false,
        multi_lookup_field?: false,
        field_type: 'custom_text',
        skip_field_type?: true,
        fields: nil,
        field_options: {},
        multi_select_field?: false,
        picklist_values: [],
        nested_level_json: nil)
    end

    let(:section_field) do
      double('SectionField',
        name: 'cf_section',
        label: 'Section',
        lookup_field?: false,
        multi_lookup_field?: false,
        field_type: 'custom_dropdown',
        skip_field_type?: false,
        fields: [skipped_child, kept_child],
        field_options: { dependent: false },
        multi_select_field?: false,
        picklist_values: [],
        nested_level_json: nil)
    end

    let(:catalog_item) { instance_double('Catalog::Item') }

    before do
      allow(catalog_item).to receive(:fetch_fields).and_return([section_field])
      allow(host).to receive(:get_ci_custom_field_choices).and_return([])
      allow(I18n).to receive(:t).and_call_original
      allow(I18n).to receive(:t).with('support.employee_onboarding.prefill_as', anything).and_return('Prefill')
    end

    it 'skips skip_field_type? children inside dynamic sections for EOB catalog_item_fields payload' do
      rows = host.send(:get_ci_custom_fields_data, catalog_item)
      section_row = rows.find { |r| r[:name] == 'cf_section' }
      expect(section_row[:dynamic_fields_mapping]).to eq(['cf_kept'])
      expect(rows.map { |r| r[:name] }).not_to include('cf_formula_in_section')
    end
  end
end
