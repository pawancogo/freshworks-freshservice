# frozen_string_literal: true
require_relative '../../spec_helper'

RSpec.describe Itil::NestedField do
  include Itil::AdminHelper

  describe '#translated_label' do
    context 'default fields' do
      let(:nested_default_field) { Itil::NestedField.new(name: 'sub_category', label: 'Sub-Category', description: 'Change Sub Category', module_type: 'Itil::ChangeField') }
      it 'nested_default_field returns default label and unescape_html flag is false' do
        expect(nested_default_field.translated_label).to eq(I18n.t("change_fields.fields.#{nested_default_field.name}"))
      end

      it 'nested_default_field returns default label and unescape_html flag is true' do
        expect(nested_default_field.translated_label(true)).to eq(I18n.t("change_fields.fields.#{nested_default_field.name}"))
      end
    end

    context 'custom fields' do
      context 'when pcr_custom_field_translation? flag is disabled and unescape_html flag is false' do
        let(:nested_custom_field) { Itil::NestedField.new(name: 'custom_field', label: '&amp; Custom Field', description: 'Custom Field', module_type: 'Itil::ChangeField') }
        it 'nested_default_field returns escaped label' do
          expect(nested_custom_field.translated_label).to eq('&amp; Custom Field')
        end
      end

      context 'when pcr_custom_field_translation? flag is disabled and unescape_html flag is true' do
        let(:nested_custom_field) { Itil::NestedField.new(name: 'custom_field', label: '&amp; Custom Field', description: 'Custom Field', module_type: 'Itil::ChangeField') }
        it 'nested_default_field returns unescaped label' do
          expect(nested_custom_field.translated_label(true, true)).to eq('& Custom Field')
        end

        it 'nested_default_field returns label' do
          expect(nested_custom_field.translated_label(false, true)).to eq('&amp; Custom Field')
        end
      end

      context 'when pcr_custom_field_translation? flag is enabled and unescape_html flag is false' do
        let(:nested_custom_field) { Itil::NestedField.new(name: 'custom_field', label: '&amp; Custom Field', description: 'Custom Field', module_type: 'Itil::ChangeField') }
        it 'nested_default_field returns escaped label' do
          expect(nested_custom_field.translated_label).to eq('&amp; Custom Field')
        end
      end

      context 'when pcr_custom_field_translation? flag is enabled and unescape_html flag is true' do
        let(:nested_custom_field) { Itil::NestedField.new(name: 'custom_field', label: '&amp; Custom Field', description: 'Custom Field', module_type: 'Itil::ChangeField') }
        it 'nested_default_field returns unescaped label' do
          expect(nested_custom_field.translated_label(true)).to eq('& Custom Field')
        end
      end

      context 'api name case - format_api_name' do
        it 'should return the format of api name for itil nested field' do
          change_field = create_custom_field('change', {field_type: 'nested_field'})
          nested_field = change_field.nested_fields.reload.first
          expect(nested_field.safe_send(:format_api_name)).to_not(be_nil)
          allow_any_instance_of(Itil::NestedField).to(receive(:custom_form_field).and_return(nil))
          expect(nested_field.safe_send(:format_api_name)).to_not(be_nil)
        end
      end
    end
  end

  it 'should split the label of the nestedfield' do
    nestedfield = described_class.new(label: '    label   test   ', name: 'label test')
    allow_any_instance_of(described_class).to receive(:set_module_type).and_return(true)
    allow_any_instance_of(described_class).to receive(:set_nested_column_name).and_return(true)
    nestedfield.validate!
    expect(nestedfield.label).to eq('label   test')
  end
end
