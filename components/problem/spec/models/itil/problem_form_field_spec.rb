# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::ProblemFormField, type: :model do
  describe 'inherits_field configuration' do
    it 'sets FIELD_CHOICE_CLASS to Itil::ProblemFormFieldChoice' do
      expect(described_class::FIELD_CHOICE_CLASS).to eq('Itil::ProblemFormFieldChoice')
    end

    it 'sets FORM_ID to service_form_id' do
      expect(described_class::FORM_ID).to eq('service_form_id')
    end
  end

  describe 'delegation' do
    subject(:field) { described_class.allocate }

    describe '#workspace_id' do
      it 'delegates to parent_form' do
        parent = double('ParentForm', workspace_id: 42)
        field.instance_variable_set(:@parent_form, parent)
        expect(field.workspace_id).to eq(42)
      end

      it 'returns nil when parent_form is nil' do
        field.instance_variable_set(:@parent_form, nil)
        expect(field.workspace_id).to be_nil
      end
    end

    describe '#global_field?' do
      it 'delegates to parent_form' do
        parent = double('ParentForm', global_field?: true, workspace_id: 1)
        field.instance_variable_set(:@parent_form, parent)
        expect(field.global_field?).to be true
      end

      it 'returns nil when parent_form is nil' do
        field.instance_variable_set(:@parent_form, nil)
        expect(field.global_field?).to be false
      end
    end
  end

  describe '#parent_form' do
    it 'has an attr_reader for parent_form' do
      field = described_class.allocate
      field.instance_variable_set(:@parent_form, 'some_form')
      expect(field.parent_form).to eq('some_form')
    end
  end

  describe '#parsed_field_options' do
    subject(:field) { described_class.allocate }

    it 'JSON-parses :meta with symbolize_names when meta is present' do
      allow(field).to receive(:field_options).and_return(
        meta: '{"description":"Nested","required_for_closure":true}'
      )
      result = field.parsed_field_options
      expect(result[:meta]).to eq({ description: 'Nested', required_for_closure: true })
    end

    it 'does not JSON-parse when :meta is absent' do
      allow(field).to receive(:field_options).and_return(field_type: 'custom_text')
      expect(JSON).not_to receive(:parse)
      result = field.parsed_field_options
      expect(result[:meta]).to be_nil
    end

    it 'does not JSON-parse when :meta is nil' do
      allow(field).to receive(:field_options).and_return(meta: nil, field_type: 'custom_text')
      expect(JSON).not_to receive(:parse)
      expect(field.parsed_field_options[:meta]).to be_nil
    end

    it 'does not JSON-parse when :meta is a blank string' do
      allow(field).to receive(:field_options).and_return(meta: '', field_type: 'custom_text')
      expect(JSON).not_to receive(:parse)
      expect(field.parsed_field_options[:meta]).to eq('')
    end
  end

  describe '#third_level_field' do
    subject(:field) { described_class.allocate }

    it 'returns the first field under the second level when nested levels exist' do
      level3 = double('ThirdLevelField')
      level2 = double('SecondLevelField', fields: [level3])
      allow(field).to receive(:second_level_field).and_return(level2)
      expect(field.third_level_field).to eq(level3)
    end

    it 'returns nil when there is no second level field' do
      allow(field).to receive(:second_level_field).and_return(nil)
      expect(field.third_level_field).to be_nil
    end

    it 'returns nil when the second level has no nested fields' do
      level2 = double('SecondLevelField', fields: [])
      allow(field).to receive(:second_level_field).and_return(level2)
      expect(field.third_level_field).to be_nil
    end
  end

  describe '#global_field?' do
    it 'returns true when workspace_id is the global workspace display id' do
      field = described_class.allocate
      allow(field).to receive(:workspace_id).and_return(::Workspace::Constants::GLOBAL_WORKSPACE_DISPLAY_ID)
      expect(field.global_field?).to be true
    end

    it 'returns false when workspace_id is not global' do
      field = described_class.allocate
      allow(field).to receive(:workspace_id).and_return(99)
      expect(field.global_field?).to be false
    end
  end

  describe '#nested_field?' do
    subject(:field) { described_class.allocate }

    it 'returns true when dependent? and field_type are nested_field' do
      allow(field).to receive_messages(dependent?: true, field_type: :nested_field)
      expect(field.nested_field?).to be true
    end

    it 'returns false when not dependent' do
      allow(field).to receive_messages(dependent?: false, field_type: :nested_field)
      expect(field.nested_field?).to be false
    end

    it 'returns false when field_type is not nested_field' do
      allow(field).to receive_messages(dependent?: true, field_type: :custom_dropdown)
      expect(field.nested_field?).to be false
    end
  end

  describe '#custom_dropdown_field?' do
    it 'returns true when field_type is custom_dropdown' do
      field = described_class.allocate
      allow(field).to receive(:field_type).and_return(:custom_dropdown)
      expect(field.custom_dropdown_field?).to be true
    end

    it 'returns false for other field types' do
      field = described_class.allocate
      allow(field).to receive(:field_type).and_return(:custom_text)
      expect(field.custom_dropdown_field?).to be false
    end
  end

  describe '#custom_date_field?' do
    it 'returns true when field_type is custom_date' do
      field = described_class.allocate
      allow(field).to receive(:field_type).and_return(:custom_date)
      expect(field.custom_date_field?).to be true
    end

    it 'returns false for other field types' do
      field = described_class.allocate
      allow(field).to receive(:field_type).and_return(:custom_dropdown)
      expect(field.custom_date_field?).to be false
    end
  end

  describe '#dropdown_or_nested_field?' do
    subject(:field) { described_class.allocate }

    it 'returns true when nested_field? is true' do
      allow(field).to receive_messages(nested_field?: true, custom_dropdown_field?: false)
      expect(field.dropdown_or_nested_field?).to be true
    end

    it 'returns true when custom_dropdown_field? is true' do
      allow(field).to receive_messages(nested_field?: false, custom_dropdown_field?: true)
      expect(field.dropdown_or_nested_field?).to be true
    end

    it 'returns false when neither nested nor custom dropdown' do
      allow(field).to receive_messages(nested_field?: false, custom_dropdown_field?: false)
      expect(field.dropdown_or_nested_field?).to be false
    end
  end

  describe '#format_api_name' do
    it 'prefixes label using PREFIX_KEY_FIELDS when field_type matches' do
      field = described_class.allocate
      allow(field).to receive(:field_type).and_return('custom_lookup')
      allow(field).to receive(:label).and_return('MyLookup')
      expect(field.send(:format_api_name)).to eq('lf_MyLookup')
    end

    it 'uses label alone when field_type is not in PREFIX_KEY_FIELDS' do
      field = described_class.allocate
      allow(field).to receive(:field_type).and_return('custom_text')
      allow(field).to receive(:label).and_return('PlainLabel')
      expect(field.send(:format_api_name)).to eq('PlainLabel')
    end

    it 'truncates the formatted value to 50 characters' do
      field = described_class.allocate
      long = 'x' * 60
      allow(field).to receive(:field_type).and_return('custom_text')
      allow(field).to receive(:label).and_return(long)
      expect(field.send(:format_api_name)).to eq(long[0, 50])
    end
  end
end
