# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::FormFields::DefaultFieldsTemplateBuilder, type: :feature do
  describe '#initialize' do
    it 'accepts overriden_fields as a keyword argument' do
      builder = described_class.new(overriden_fields: { 'status' => double })
      expect(builder).to be_a(described_class)
    end

    it 'coerces nil overriden_fields to an empty hash' do
      builder = described_class.new(overriden_fields: nil)
      expect(builder).to be_a(described_class)
    end
  end

  describe '#build' do
    context 'when default_fields_list is not implemented' do
      it 'raises NotImplementedError' do
        builder = described_class.new(overriden_fields: {})
        expect { builder.build }.to raise_error(NotImplementedError)
      end
    end

    context 'with a concrete subclass' do
      let(:subclass) do
        Class.new(described_class) do
          private

          def default_fields_list
            [
              { name: 'status', label: 'Status', type_key: :custom_dropdown },
              { name: 'priority', label: 'Priority', type_key: :custom_dropdown }
            ]
          end
        end
      end

      it 'returns an array of FormService::Field::Template objects' do
        builder = subclass.new(overriden_fields: {})
        result = builder.build
        expect(result).to all(be_a(::FormService::Field::Template))
        expect(result.length).to eq(2)
      end

      it 'assigns field names from the config' do
        builder = subclass.new(overriden_fields: {})
        result = builder.build
        expect(result.map(&:name)).to eq(%w[status priority])
      end

      it 'uses FieldTemplateBuilder for non-dependent fields' do
        expect(::FormService::Field::TemplateBuilder).to receive(:new).twice.and_call_original
        builder = subclass.new(overriden_fields: {})
        builder.build
      end
    end

    context 'with a dependent field' do
      let(:subclass) do
        Class.new(described_class) do
          private

          def default_fields_list
            [
              {
                name: 'category', label: 'Category', type_key: :custom_dropdown,
                dependent: true, fields: [{ name: 'sub_category', label: 'Sub-Category', type_key: :custom_dropdown }]
              }
            ]
          end
        end
      end

      it 'uses DependentFieldTemplateBuilder for dependent fields' do
        expect(::FormService::Field::DependentFieldTemplateBuilder).to receive(:new).and_call_original
        builder = subclass.new(overriden_fields: {})
        builder.build
      end
    end

    context 'with overriden_fields' do
      let(:subclass) do
        Class.new(described_class) do
          private

          def default_fields_list
            [{ name: 'status', label: 'Status', type_key: :custom_dropdown }]
          end
        end
      end

      let(:override) { double('Override', id: 99, choices: []) }

      it 'passes overriden_field to the builder' do
        expect(::FormService::Field::TemplateBuilder).to receive(:new)
          .with(hash_including(overriden_field: override))
          .and_call_original

        builder = subclass.new(overriden_fields: { 'status' => override })
        builder.build
      end
    end
  end

  describe '#dependent_field? (private)' do
    let(:builder) { described_class.new(overriden_fields: {}) }

    it 'returns true when field_config has dependent: true' do
      config = { name: 'category', dependent: true }
      expect(builder.send(:dependent_field?, config)).to eq(true)
    end

    it 'returns false when field_config has no dependent key' do
      config = { name: 'status' }
      expect(builder.send(:dependent_field?, config)).to eq(false)
    end

    it 'returns false when dependent is false' do
      config = { name: 'status', dependent: false }
      expect(builder.send(:dependent_field?, config)).to eq(false)
    end
  end

  describe '#default_fields_config_override (private)' do
    it 'defaults to an empty hash' do
      builder = described_class.new(overriden_fields: {})
      expect(builder.send(:default_fields_config_override)).to eq({})
    end
  end
end
