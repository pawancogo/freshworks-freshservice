# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ReleaseOlaPolicyTransformer do
  let(:transformer) { described_class.new }
  let(:field) { double('Field', column_name: 'col_name') }
  let(:release_field) { double('ReleaseField', column_name: 'release_col') }
  let(:task_form_field) { double('TaskFormField', column_name: 'task_col') }

  before do
    allow(Workspace).to receive_message_chain(:current, :all_release_fields_from_cache).and_return([release_field])
    allow(Task::TaskFormHelper).to receive(:active_task_form_fields).and_return([task_form_field])
    transformer.evaluate_on = nil
  end

  describe '#field_type' do
    it 'returns :release' do
      expect(transformer.field_type).to eq(:release)
    end
  end

  describe '#fields_list' do
    it 'returns all_release_fields_from_cache if not release_task_form' do
      expect(transformer.fields_list).to eq([release_field])
    end
    it 'returns active_task_form_fields if release_task_form' do
      transformer.evaluate_on = 'release_task_form'
      expect(transformer.fields_list).to eq([task_form_field])
    end
  end

  describe '#field_module_type' do
    it 'returns :ReleaseFieldConfiguration if not release_task_form' do
      expect(transformer.field_module_type).to eq(:ReleaseFieldConfiguration)
    end
    it 'returns :ReleaseTaskFieldConfiguration if release_task_form' do
      transformer.evaluate_on = 'release_task_form'
      expect(transformer.field_module_type).to eq(:ReleaseTaskFieldConfiguration)
    end
  end

  describe '#field_choice_module_type' do
    it 'returns :ReleasePicklistConfiguration if not release_task_form' do
      expect(transformer.field_choice_module_type).to eq(:ReleasePicklistConfiguration)
    end
    it 'returns :Itil::ItTaskFormFieldChoiceConfiguration if release_task_form' do
      transformer.evaluate_on = 'release_task_form'
      expect(transformer.field_choice_module_type).to eq(:'Itil::ItTaskFormFieldChoiceConfiguration')
    end
  end

  describe '#field_column_name' do
    it 'returns the column_name of the field' do
      expect(transformer.field_column_name(field)).to eq('col_name')
    end
  end
end
