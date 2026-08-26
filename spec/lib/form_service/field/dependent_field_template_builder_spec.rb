# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ::FormService::Field::DependentFieldTemplateBuilder, type: :feature do
  let(:overriden_field) { nil }
  let(:config_override) { {} }

  describe '#build' do
    context 'with a simple dependent field (no sub-levels)' do
      let(:field_config) do
        {
          name: 'category', label: 'Category', type_key: :custom_dropdown,
          dependent: true, choices: [], fields: nil
        }
      end

      subject(:builder) do
        described_class.new(
          overriden_field: overriden_field,
          field_config: field_config,
          config_override: config_override
        )
      end

      it 'returns a FormService::Field::Template' do
        result = builder.build
        expect(result).to be_a(::FormService::Field::Template)
      end

      it 'sets the field name from config' do
        result = builder.build
        expect(result.name).to eq('category')
      end
    end

    context 'with nested sub-levels (category > sub_category > item_category)' do
      let(:field_config) do
        {
          name: 'category', label: 'Category', type_key: :custom_dropdown,
          dependent: true, choices: [],
          fields: [
            {
              name: 'sub_category', label: 'Sub-Category', type_key: :custom_dropdown,
              dependent: true, choices: [],
              fields: [
                {
                  name: 'item_category', label: 'Item', type_key: :custom_dropdown,
                  dependent: true, choices: []
                }
              ]
            }
          ]
        }
      end

      let(:config_override) do
        {
          first_level: { position: 11, description: 'Category' },
          second_level: { description: 'Sub Category' },
          third_level: { description: 'Item' }
        }
      end

      subject(:builder) do
        described_class.new(
          overriden_field: overriden_field,
          field_config: field_config,
          config_override: config_override
        )
      end

      it 'builds nested fields recursively' do
        result = builder.build
        expect(result).to be_a(::FormService::Field::Template)
        expect(result.name).to eq('category')
        expect(result.fields).to be_an(Array)
        expect(result.fields.length).to eq(1)
      end

      it 'builds the second level field' do
        result = builder.build
        second_level = result.fields.first
        expect(second_level).to be_a(::FormService::Field::Template)
        expect(second_level.name).to eq('sub_category')
      end

      it 'builds the third level field' do
        result = builder.build
        third_level = result.fields.first.fields.first
        expect(third_level).to be_a(::FormService::Field::Template)
        expect(third_level.name).to eq('item_category')
      end

      it 'applies config overrides to each level' do
        result = builder.build
        expect(result.description).to eq('Category')

        second_level = result.fields.first
        expect(second_level.description).to eq('Sub Category')

        third_level = second_level.fields.first
        expect(third_level.description).to eq('Item')
      end
    end

    context 'with an overriden_field that has second and third level fields' do
      let(:field_config) do
        {
          name: 'category', label: 'Category', type_key: :custom_dropdown,
          dependent: true, choices: [],
          fields: [
            {
              name: 'sub_category', label: 'Sub-Category', type_key: :custom_dropdown,
              dependent: true, choices: [],
              fields: [
                { name: 'item_category', label: 'Item', type_key: :custom_dropdown, dependent: true, choices: [] }
              ]
            }
          ]
        }
      end

      let(:second_level_record) { double('SecondLevelRecord', id: 201) }
      let(:third_level_record) { double('ThirdLevelRecord', id: 301) }

      let(:overriden_field) do
        double('OverridenField',
               id: 100, choices: [],
               second_level_field: second_level_record,
               third_level_field: third_level_record)
      end

      subject(:builder) do
        described_class.new(
          overriden_field: overriden_field,
          field_config: field_config,
          config_override: { first_level: {}, second_level: {}, third_level: {} }
        )
      end

      it 'sets the id on the top-level template from the override' do
        result = builder.build
        expect(result.id).to eq(100)
      end
    end

    context 'when overriden_field is nil' do
      let(:field_config) do
        {
          name: 'category', label: 'Category', type_key: :custom_dropdown,
          dependent: true, choices: [],
          fields: [
            {
              name: 'sub_category', label: 'Sub-Category', type_key: :custom_dropdown,
              dependent: true, choices: [],
              fields: [
                { name: 'item_category', label: 'Item', type_key: :custom_dropdown, dependent: true, choices: [] }
              ]
            }
          ]
        }
      end

      subject(:builder) do
        described_class.new(
          overriden_field: nil,
          field_config: field_config,
          config_override: {}
        )
      end

      it 'builds without errors using nil-safe try calls' do
        result = builder.build
        expect(result).to be_a(::FormService::Field::Template)
        expect(result.name).to eq('category')
      end
    end
  end
end
