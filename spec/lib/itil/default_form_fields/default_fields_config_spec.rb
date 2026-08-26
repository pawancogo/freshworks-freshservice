# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Itil::FormFields::DefaultFieldsConfig, type: :feature do
  let(:includer) do
    Class.new do
      include Itil::FormFields::DefaultFieldsConfig

      def call_field(name)
        send(name)
      end
    end
  end

  subject(:instance) { includer.new }

  describe '#workspace_field' do
    it 'returns the correct configuration' do
      result = instance.call_field(:workspace_field)
      expect(result).to eq(
        label: 'Workspace', name: 'workspace_id', type_key: :custom_dropdown,
        field_type: 'default_workspace', description: 'Default Workspace', api_name: 'workspace',
        default_field?: true
      )
    end
  end

  describe '#description_field' do
    it 'returns the correct configuration' do
      result = instance.call_field(:description_field)
      expect(result).to eq(
        label: 'Description', name: 'description', type_key: :custom_paragraph,
        description: 'description', api_name: 'description',
        default_field?: true, field_type: 'default_description'
      )
    end
  end

  describe '#subject_field' do
    it 'returns the correct configuration' do
      result = instance.call_field(:subject_field)
      expect(result).to eq(
        label: 'Subject', name: 'subject', type_key: :custom_text,
        field_type: 'default_subject', description: 'Default Subject', api_name: 'subject',
        default_field?: true
      )
    end
  end

  describe '#requester_field' do
    it 'returns the correct configuration with empty choices' do
      result = instance.call_field(:requester_field)
      expect(result).to include(
        label: 'Requester', name: 'requester', type_key: :custom_dropdown,
        field_type: 'default_requester', api_name: 'requester', choices: [],
        default_field?: true
      )
    end
  end

  describe '#status_field' do
    it 'returns the correct configuration' do
      result = instance.call_field(:status_field)
      expect(result).to eq(
        label: 'Status', name: 'status', type_key: :custom_dropdown,
        description: 'Default Status', api_name: 'status',
        default_field?: true, field_type: 'default_status'
      )
    end
  end

  describe '#impact_field' do
    it 'returns the correct configuration' do
      result = instance.call_field(:impact_field)
      expect(result).to eq(
        label: 'Impact', name: 'impact', type_key: :custom_dropdown,
        description: 'Default Impact', api_name: 'impact',
        default_field?: true, field_type: 'default_impact'
      )
    end
  end

  describe '#priority_field' do
    it 'returns the correct configuration' do
      result = instance.call_field(:priority_field)
      expect(result).to eq(
        label: 'Priority', name: 'priority', type_key: :custom_dropdown,
        description: 'Default Priority', api_name: 'priority',
        default_field?: true, field_type: 'default_priority'
      )
    end
  end

  describe '#group_field' do
    it 'returns the correct configuration with empty choices' do
      result = instance.call_field(:group_field)
      expect(result).to include(
        label: 'Group', name: 'group', type_key: :custom_dropdown,
        field_type: 'default_group', api_name: 'group', choices: [],
        default_field?: true
      )
    end
  end

  describe '#agent_field' do
    it 'returns the correct configuration with empty choices' do
      result = instance.call_field(:agent_field)
      expect(result).to include(
        label: 'Assigned To', name: 'agent', type_key: :custom_dropdown,
        field_type: 'default_agent', api_name: 'assigned_to', choices: [],
        default_field?: true
      )
    end
  end

  describe '#department_field' do
    it 'returns the correct configuration with empty choices' do
      result = instance.call_field(:department_field)
      expect(result).to include(
        label: 'Department', name: 'department', type_key: :custom_dropdown,
        field_type: 'default_department', api_name: 'department', choices: [],
        default_field?: true
      )
    end
  end

  describe '#category_field' do
    it 'returns a dependent field with nested sub_category' do
      result = instance.call_field(:category_field)
      expect(result[:label]).to eq('Category')
      expect(result[:name]).to eq('category')
      expect(result[:dependent]).to eq(true)
      expect(result[:fields]).to be_an(Array)
      expect(result[:fields].length).to eq(1)
      expect(result[:fields].first[:name]).to eq('sub_category')
    end
  end

  describe '#sub_category_field' do
    it 'returns a dependent field with nested item_category' do
      result = instance.call_field(:sub_category_field)
      expect(result[:name]).to eq('sub_category')
      expect(result[:dependent]).to eq(true)
      expect(result[:api_name]).to eq('category::sub-category')
      expect(result[:fields].first[:name]).to eq('item_category')
    end
  end

  describe '#item_category_field' do
    it 'returns a dependent leaf field with no nested fields' do
      result = instance.call_field(:item_category_field)
      expect(result[:name]).to eq('item_category')
      expect(result[:dependent]).to eq(true)
      expect(result[:api_name]).to eq('category::item')
      expect(result).not_to have_key(:fields)
    end
  end

  describe '#planned_start_date_field' do
    it 'returns a date field configuration' do
      result = instance.call_field(:planned_start_date_field)
      expect(result).to include(
        name: 'planned_start_date', type_key: :custom_date,
        field_type: 'default_planned_start_date',
        default_field?: true
      )
    end
  end

  describe '#planned_end_date_field' do
    it 'returns a date field configuration' do
      result = instance.call_field(:planned_end_date_field)
      expect(result).to include(
        name: 'planned_end_date', type_key: :custom_date,
        field_type: 'default_planned_end_date',
        default_field?: true
      )
    end
  end

  describe '#planned_effort_field' do
    it 'returns a text field configuration' do
      result = instance.call_field(:planned_effort_field)
      expect(result).to include(
        name: 'planned_effort', type_key: :custom_text,
        field_type: 'default_planned_effort',
        default_field?: true
      )
    end
  end

  describe 'field methods are private' do
    it 'does not expose field methods publicly' do
      expect { instance.workspace_field }.to raise_error(NoMethodError)
    end
  end
end
