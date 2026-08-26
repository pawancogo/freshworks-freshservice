# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ChangeOlaPolicyTransformer do
  let(:transformer) { described_class.new }

  describe '#field_type' do
    it 'returns :change' do
      expect(transformer.field_type).to eq(:change)
    end
  end

  describe '#fields_list' do
    context "when evaluate_on is 'change_task_form'" do
      before { transformer.instance_variable_set(:@evaluate_on, 'change_task_form') }
      it 'calls Task::TaskFormHelper.active_task_form_fields' do
        allow(Account).to receive(:current).and_return(double)
        expect(Task::TaskFormHelper).to receive(:active_task_form_fields).with(anything, :change)
        transformer.fields_list
      end
    end

    context 'when evaluate_on is not change_task_form' do
      before { transformer.instance_variable_set(:@evaluate_on, 'other') }
      it 'calls Workspace.current.all_change_fields_from_cache' do
        workspace_double = double(all_change_fields_from_cache: :fields)
        allow(Workspace).to receive(:current).and_return(workspace_double)
        expect(workspace_double).to receive(:all_change_fields_from_cache)
        transformer.fields_list
      end
    end
  end

  describe '#field_module_type' do
    context "when evaluate_on is 'change_task_form'" do
      before { transformer.instance_variable_set(:@evaluate_on, 'change_task_form') }
      it 'returns :ChangeTaskFieldConfiguration' do
        expect(transformer.field_module_type).to eq(:ChangeTaskFieldConfiguration)
      end
    end

    context 'when evaluate_on is not change_task_form' do
      before { transformer.instance_variable_set(:@evaluate_on, 'other') }
      it 'returns :ChangeFieldConfiguration' do
        expect(transformer.field_module_type).to eq(:ChangeFieldConfiguration)
      end
    end
  end

  describe '#field_choice_module_type' do
    context "when evaluate_on is 'change_task_form'" do
      before { transformer.instance_variable_set(:@evaluate_on, 'change_task_form') }
      it "returns :'Itil::ItTaskFormFieldChoiceConfiguration'" do
        expect(transformer.field_choice_module_type).to eq(:'Itil::ItTaskFormFieldChoiceConfiguration')
      end
    end

    context 'when evaluate_on is not change_task_form' do
      before { transformer.instance_variable_set(:@evaluate_on, 'other') }
      it 'returns :ChangePicklistConfiguration' do
        expect(transformer.field_choice_module_type).to eq(:ChangePicklistConfiguration)
      end
    end
  end

  describe '#field_column_name' do
    it 'returns the column_name of the field' do
      field = double(column_name: 'col_name')
      expect(transformer.field_column_name(field)).to eq('col_name')
    end
  end
end
