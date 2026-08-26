# frozen_string_literal: true

require 'spec_helper'

describe 'IttaskEventWorkflowTransformer#module_fields_list' do
  let(:instance) { IttaskEventWorkflowTransformer.new }
  let(:workspace) { double('Workspace') }
  let(:account) { double('Account') }

  before do
    allow(Workspace).to receive(:current).and_return(workspace)
    allow(Account).to receive(:current).and_return(account)
  end

  it 'returns all_ticket_fields_from_cache for :ticket' do
    instance.evaluate_on = :ticket
    expect(workspace).to receive(:all_ticket_fields_from_cache).and_return([:ticket_field])
    expect(instance.module_fields_list).to eq([:ticket_field])
  end

  it 'returns all_problem_fields_from_cache for :problem' do
    instance.evaluate_on = :problem
    expect(workspace).to receive(:all_problem_fields_from_cache).and_return([:problem_field])
    expect(instance.module_fields_list).to eq([:problem_field])
  end

  it 'returns all_change_fields_from_cache for :change' do
    instance.evaluate_on = :change
    expect(workspace).to receive(:all_change_fields_from_cache).and_return([:change_field])
    expect(instance.module_fields_list).to eq([:change_field])
  end

  it 'returns all_release_fields_from_cache for :release' do
    instance.evaluate_on = :release
    expect(workspace).to receive(:all_release_fields_from_cache).and_return([:release_field])
    expect(instance.module_fields_list).to eq([:release_field])
  end

  it 'returns all_ticket_fields_from_cache for :parent_ticket' do
    instance.evaluate_on = :parent_ticket
    expect(workspace).to receive(:all_ticket_fields_from_cache).and_return([:ticket_field])
    expect(instance.module_fields_list).to eq([:ticket_field])
  end

  it 'returns all_problem_fields_from_cache for :parent_problem' do
    instance.evaluate_on = :parent_problem
    expect(workspace).to receive(:all_problem_fields_from_cache).and_return([:problem_field])
    expect(instance.module_fields_list).to eq([:problem_field])
  end

  it 'returns all_change_fields_from_cache for :parent_change' do
    instance.evaluate_on = :parent_change
    expect(workspace).to receive(:all_change_fields_from_cache).and_return([:change_field])
    expect(instance.module_fields_list).to eq([:change_field])
  end

  it 'returns all_release_fields_from_cache for :parent_release' do
    instance.evaluate_on = :parent_release
    expect(workspace).to receive(:all_release_fields_from_cache).and_return([:release_field])
    expect(instance.module_fields_list).to eq([:release_field])
  end

  it 'calls Task::TaskFormHelper.task_form_fields for other values' do
    instance.evaluate_on = :other
    instance.parent_entity = :parent
    expect(Task::TaskFormHelper).to receive(:task_form_fields).with(account, :parent).and_return([:task_field])
    expect(instance.module_fields_list).to eq([:task_field])
  end

  describe '#field_module_type' do
    it 'returns :TicketFieldConfiguration for :ticket' do
      instance.evaluate_on = :ticket
      expect(instance.field_module_type).to eq(:TicketFieldConfiguration)
    end

    it 'returns :ProblemFieldConfiguration for :problem' do
      instance.evaluate_on = :problem
      expect(instance.field_module_type).to eq(:ProblemFieldConfiguration)
    end

    it 'returns :ChangeFieldConfiguration for :change' do
      instance.evaluate_on = :change
      expect(instance.field_module_type).to eq(:ChangeFieldConfiguration)
    end

    it 'returns :ReleaseFieldConfiguration for :release' do
      instance.evaluate_on = :release
      expect(instance.field_module_type).to eq(:ReleaseFieldConfiguration)
    end

    it 'returns :TicketFieldConfiguration for :parent_ticket' do
      instance.evaluate_on = :parent_ticket
      expect(instance.field_module_type).to eq(:TicketFieldConfiguration)
    end

    it 'returns :ProblemFieldConfiguration for :parent_problem' do
      instance.evaluate_on = :parent_problem
      expect(instance.field_module_type).to eq(:ProblemFieldConfiguration)
    end

    it 'returns :ChangeFieldConfiguration for :parent_change' do
      instance.evaluate_on = :parent_change
      expect(instance.field_module_type).to eq(:ChangeFieldConfiguration)
    end

    it 'returns :ReleaseFieldConfiguration for :parent_release' do
      instance.evaluate_on = :parent_release
      expect(instance.field_module_type).to eq(:ReleaseFieldConfiguration)
    end

    it 'calls module_fields_list.first.safe_send(:configuration_name) for other values' do
      instance.evaluate_on = :other
      fake_field = double('Field')
      expect(instance).to receive(:module_fields_list).and_return([fake_field])
      expect(fake_field).to receive(:safe_send).with(:configuration_name).and_return(:CustomConfig)
      expect(instance.field_module_type).to eq(:CustomConfig)
    end
  end

  describe '#field_choice_module_type' do
    it 'returns :TicketPicklistConfiguration for :ticket' do
      instance.evaluate_on = :ticket
      expect(instance.field_choice_module_type).to eq(:TicketPicklistConfiguration)
    end

    it 'returns :ProblemPicklistConfiguration for :problem' do
      instance.evaluate_on = :problem
      expect(instance.field_choice_module_type).to eq(:ProblemPicklistConfiguration)
    end

    it 'returns :ChangePicklistConfiguration for :change' do
      instance.evaluate_on = :change
      expect(instance.field_choice_module_type).to eq(:ChangePicklistConfiguration)
    end

    it 'returns :ReleasePicklistConfiguration for :release' do
      instance.evaluate_on = :release
      expect(instance.field_choice_module_type).to eq(:ReleasePicklistConfiguration)
    end

    it 'returns :TicketPicklistConfiguration for :parent_ticket' do
      instance.evaluate_on = :parent_ticket
      expect(instance.field_choice_module_type).to eq(:TicketPicklistConfiguration)
    end

    it 'returns :ProblemPicklistConfiguration for :parent_problem' do
      instance.evaluate_on = :parent_problem
      expect(instance.field_choice_module_type).to eq(:ProblemPicklistConfiguration)
    end

    it 'returns :ChangePicklistConfiguration for :parent_change' do
      instance.evaluate_on = :parent_change
      expect(instance.field_choice_module_type).to eq(:ChangePicklistConfiguration)
    end

    it 'returns :ReleasePicklistConfiguration for :parent_release' do
      instance.evaluate_on = :parent_release
      expect(instance.field_choice_module_type).to eq(:ReleasePicklistConfiguration)
    end

    it 'returns :"Itil::ItTaskFormFieldChoiceConfiguration" for other values' do
      instance.evaluate_on = :other
      expect(instance.field_choice_module_type).to eq(:"Itil::ItTaskFormFieldChoiceConfiguration")
    end
  end
end
