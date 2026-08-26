# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ::FormService::Field::TemplateBuilder, type: :feature do
  let(:field_config) do
    { name: 'status', label: 'Status', type_key: :custom_dropdown, description: 'Default Status', api_name: 'status' }
  end
  let(:overriden_field) { nil }
  let(:overriden_field_config) { {} }

  subject(:builder) do
    described_class.new(
      overriden_field: overriden_field,
      field_config: field_config,
      overriden_field_config: overriden_field_config
    )
  end

  describe '#build' do
    it 'returns a FormService::Field::Template' do
      expect(builder.build).to be_a(::FormService::Field::Template)
    end

    it 'sets attributes from field_config' do
      result = builder.build
      expect(result.name).to eq('status')
      expect(result.label).to eq('Status')
      expect(result.type_key).to eq(:custom_dropdown)
      expect(result.description).to eq('Default Status')
      expect(result.api_name).to eq('status')
    end

    context 'with overriden_field_config' do
      let(:overriden_field_config) do
        { position: 5, description: 'Problem Status', choices: [:a, :b] }
      end

      it 'merges overriden_field_config over field_config' do
        result = builder.build
        expect(result.position).to eq(5)
        expect(result.description).to eq('Problem Status')
        expect(result.choices).to eq([:a, :b])
      end

      it 'preserves field_config values not overridden' do
        result = builder.build
        expect(result.name).to eq('status')
        expect(result.label).to eq('Status')
      end
    end

    context 'with an overriden_field (record override)' do
      let(:overriden_field) do
        double('Override', id: 42, choices: ['choice_a'], name: nil, label: nil,
               type_key: nil, description: nil, api_name: nil, field_type: nil,
               required: nil, position: nil, fields: nil, dependent: nil)
      end

      it 'fills in nil attributes from the overriden_field' do
        result = builder.build
        expect(result.id).to eq(42)
        expect(result.choices).to eq(['choice_a'])
      end

      it 'does not override values already set in field_config' do
        result = builder.build
        expect(result.name).to eq('status')
        expect(result.label).to eq('Status')
      end
    end

    context 'with both overriden_field_config and overriden_field' do
      let(:overriden_field_config) { { position: 5 } }
      let(:overriden_field) do
        double('Override', id: 42, choices: ['choice_a'], name: nil, label: nil,
               type_key: nil, description: nil, api_name: nil, field_type: nil,
               required: nil, position: nil, fields: nil, dependent: nil)
      end

      it 'gives priority: overriden_field_config > overriden_field > field_config' do
        result = builder.build
        expect(result.position).to eq(5)
        expect(result.id).to eq(42)
        expect(result.name).to eq('status')
      end
    end

    context 'when overriden_field does not respond to an attribute' do
      let(:overriden_field) { double('Override') }

      it 'skips attributes the override does not respond to' do
        result = builder.build
        expect(result.name).to eq('status')
        expect(result.id).to be_nil
      end
    end

    context 'with nil overriden_field_config' do
      let(:overriden_field_config) { nil }

      it 'coerces nil to empty hash and builds normally' do
        result = builder.build
        expect(result.name).to eq('status')
      end
    end
  end
end
