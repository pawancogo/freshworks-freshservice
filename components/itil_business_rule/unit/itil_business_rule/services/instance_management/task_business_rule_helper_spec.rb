# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/instance_management/task_business_rule_helper"

RSpec.describe ItilBusinessRule::Services::InstanceManagement::TaskBusinessRuleHelper, type: :unit do
  let(:test_class) do
    Class.new do
      include ItilBusinessRule::Services::InstanceManagement::TaskBusinessRuleHelper
      include SandboxSdk::Util

      attr_accessor :business_rule

      def initialize(business_rule: nil)
        @business_rule = business_rule
      end

      def module_name(_type = nil)
        :ticket_task
      end

      def fetch_sandbox_marker(*args)
        'sandbox_marker_id'
      end
    end
  end

  let(:business_rule) { instance_double('BusinessRule', workspace_id: 123, sandbox_data: { api_markers: [] }) }
  let(:helper) { test_class.new(business_rule: business_rule) }
  let(:user_interface) { instance_double('Users::Services::PublicInterface') }
  let(:contact_fields) { [double('ContactField', name: 'email'), double('ContactField', name: 'phone')] }
  let(:task_fields) do
    [
      double('TaskField', name: 'status', id: 1, api_name: 'status', choices: status_choices, default_field?: false),
      double('TaskField', name: 'title', id: 2, api_name: 'title', choices: [], default_field?: false),
      double('TaskField', name: 'description', id: 3, api_name: 'description', choices: [], default_field?: true)
    ]
  end
  let(:status_choices) do
    [
      double('StatusChoice', id: '10', name: 'Open'),
      double('StatusChoice', id: '20', name: 'In Progress'),
      double('StatusChoice', id: '30', name: 'Closed')
    ]
  end
  let(:status_field) { task_fields.first }
  let(:status_choice) { status_choices.first }

  before do
    # Stub the service classes
    stub_const('Users::Services::PublicInterface', Class.new)
    stub_const('Task::TaskFormHelper', Class.new)
    stub_const('Task::Status', Class.new)
    stub_const('Account', Class.new)
    stub_const('SandboxSdk::Util', Module.new)

    # Stub the interfaces
    allow(Users::Services::PublicInterface).to receive(:new).and_return(user_interface)
    allow(user_interface).to receive(:contact_fields_from_cache).and_return(contact_fields)

    # Stub Task constants and methods
    stub_const('Task::Status::PARENT_FORM_CLASS', { ticket_task: :ticket, problem_task: :problem, change_task: :change, release_task: :release })
    allow(Task::TaskFormHelper).to receive(:active_task_form_fields).and_return(task_fields)
    allow(Account).to receive(:current).and_return(double('Account', id: 1))

    # Stub SandboxSdk::Util
    allow(helper).to receive(:fetch_sandbox_marker).and_return('sandbox_marker_id')
  end

  describe '#module_name' do
    it 'raises NotImplementedError' do
      test_class_without_implementation = Class.new do
        include ItilBusinessRule::Services::InstanceManagement::TaskBusinessRuleHelper
      end
      instance = test_class_without_implementation.new

      expect { instance.module_name }.to raise_error(NotImplementedError, 'Subclasses must implement module_name')
    end
  end

  describe '#field_configuration_type' do
    context 'when field_type is :current_user' do
      it 'returns :UserFieldConfiguration' do
        result = helper.field_configuration_type(:current_user)
        expect(result).to eq(:UserFieldConfiguration)
      end

      it 'returns :UserFieldConfiguration for string current_user' do
        result = helper.field_configuration_type('current_user')
        expect(result).to eq(:UserFieldConfiguration)
      end
    end

    context 'when field_type is not :current_user' do
      it 'returns camelized module_name FieldConfiguration' do
        result = helper.field_configuration_type(:some_field)
        expect(result).to eq(:TicketTaskFieldConfiguration)
      end

      it 'returns camelized module_name FieldConfiguration for string field' do
        result = helper.field_configuration_type('some_field')
        expect(result).to eq(:TicketTaskFieldConfiguration)
      end
    end

    context 'when field_type is not provided' do
      it 'uses module_name as default and returns camelized FieldConfiguration' do
        result = helper.field_configuration_type
        expect(result).to eq(:TicketTaskFieldConfiguration)
      end
    end
  end

  describe '#picklists_configuration_type' do
    it 'returns :Itil::ItTaskFormFieldChoiceConfiguration for any nested_choice_type' do
      result = helper.picklists_configuration_type(:category)
      expect(result).to eq(:'Itil::ItTaskFormFieldChoiceConfiguration')
    end

    it 'returns :Itil::ItTaskFormFieldChoiceConfiguration for nil' do
      result = helper.picklists_configuration_type(nil)
      expect(result).to eq(:'Itil::ItTaskFormFieldChoiceConfiguration')
    end

    it 'returns :Itil::ItTaskFormFieldChoiceConfiguration for string type' do
      result = helper.picklists_configuration_type('priority')
      expect(result).to eq(:'Itil::ItTaskFormFieldChoiceConfiguration')
    end
  end

  describe '#fields_based_on_type' do
    context 'when field_type is :current_user' do
      it 'returns contact fields from user interface' do
        result = helper.fields_based_on_type(:current_user)
        expect(result).to eq(contact_fields)
        expect(user_interface).to have_received(:contact_fields_from_cache)
      end

      it 'returns contact fields for string current_user' do
        result = helper.fields_based_on_type('current_user')
        expect(result).to eq(contact_fields)
      end
    end

    context 'when field_type is not :current_user' do
      it 'returns task form fields for module_name' do
        result = helper.fields_based_on_type(:ticket_task)
        expect(result).to eq(task_fields)
        expect(Task::TaskFormHelper).to have_received(:active_task_form_fields).with(Account.current, :ticket)
      end

      it 'returns task form fields for other field types' do
        result = helper.fields_based_on_type(:title)
        expect(result).to eq(task_fields)
      end
    end

    context 'when field_type is not provided' do
      it 'uses module_name as default and returns task form fields' do
        result = helper.fields_based_on_type
        expect(result).to eq(task_fields)
        expect(Task::TaskFormHelper).to have_received(:active_task_form_fields).with(Account.current, :ticket)
      end
    end
  end

  describe '#transform_status_value' do
    before do
      allow(helper).to receive(:add_sandbox_marker).and_return('transformed_marker_id')
    end

    context 'when status field exists and choice is found' do
      it 'returns sandbox marker id for matching status choice' do
        result = helper.transform_status_value(10)
        expect(result).to eq('transformed_marker_id')
        expect(helper).to have_received(:add_sandbox_marker).with(
          status_choice,
          :'Itil::ItTaskFormFieldChoiceConfiguration',
          field: status_field
        )
      end

      it 'handles string status value' do
        result = helper.transform_status_value('10')
        expect(result).to eq('transformed_marker_id')
      end
    end

    context 'when status field does not exist' do
      before do
        allow(Task::TaskFormHelper).to receive(:active_task_form_fields).and_return([])
      end

      it 'returns original field_value' do
        result = helper.transform_status_value(10)
        expect(result).to eq(10)
        expect(helper).not_to have_received(:add_sandbox_marker)
      end
    end

    context 'when status choice is not found' do
      it 'returns original field_value when choice id does not match' do
        result = helper.transform_status_value(999)
        expect(result).to eq(999)
        expect(helper).not_to have_received(:add_sandbox_marker)
      end
    end
  end

  describe '#add_filter_conditions_to_marker' do
    let(:marker_obj) { { marker_id: 'test_marker' } }
    let(:field) { double('Field', id: 1, api_name: 'status') }

    context 'when marker_obj and field are present' do
      it 'adds filter_conditions to marker_obj' do
        helper.add_filter_conditions_to_marker(marker_obj, field)
        expect(marker_obj[:filter_conditions]).to eq({
          module: :ticket,
          field_id: 1,
          field_api_name: 'status'
        })
      end

      it 'uses PARENT_FORM_CLASS for module' do
        helper.add_filter_conditions_to_marker(marker_obj, field)
        expect(marker_obj[:filter_conditions][:module]).to eq(:ticket)
      end
    end

    context 'when marker_obj is nil' do
      it 'does not add filter_conditions' do
        helper.add_filter_conditions_to_marker(nil, field)
        expect(marker_obj[:filter_conditions]).to be_nil
      end
    end

    context 'when field is nil' do
      it 'does not add filter_conditions' do
        helper.add_filter_conditions_to_marker(marker_obj, nil)
        expect(marker_obj[:filter_conditions]).to be_nil
      end
    end

    context 'when both marker_obj and field are nil' do
      it 'does not raise error' do
        expect { helper.add_filter_conditions_to_marker(nil, nil) }.not_to raise_error
      end
    end
  end

  describe '#marker_entity_id' do
    let(:regular_model) do
      model = double('Model', id: 100)
      model_class = double('ModelClass', name: 'RegularModel')
      allow(model).to receive(:class).and_return(model_class)
      model
    end
    let(:choice_model) do
      model = double('Model', id: 200)
      model_class = double('ModelClass', name: 'Itil::ItTaskFormFieldChoice')
      allow(model).to receive(:class).and_return(model_class)
      model
    end
    let(:field) { double('Field', id: 5) }

    context 'when model_obj is not Itil::ItTaskFormFieldChoice' do
      it 'returns model_obj.id' do
        result = helper.marker_entity_id(regular_model, field)
        expect(result).to eq(100)
      end

      it 'returns model_obj.id when field is nil' do
        result = helper.marker_entity_id(regular_model, nil)
        expect(result).to eq(100)
      end
    end

    context 'when model_obj is Itil::ItTaskFormFieldChoice and field is present' do
      it 'returns formatted string with field_id$$model_id' do
        result = helper.marker_entity_id(choice_model, field)
        expect(result).to eq('5$$200')
      end
    end

    context 'when model_obj is Itil::ItTaskFormFieldChoice but field is nil' do
      it 'returns model_obj.id' do
        result = helper.marker_entity_id(choice_model, nil)
        expect(result).to eq(200)
      end
    end
  end

  describe '#resolve_status_value' do
    context 'when status field exists and choice is found' do
      it 'returns choice id for matching status value' do
        result = helper.resolve_status_value(10)
        expect(result).to eq('10')
      end

      it 'handles string status value' do
        result = helper.resolve_status_value('10')
        expect(result).to eq('10')
      end

      it 'handles value with $$ separator' do
        result = helper.resolve_status_value('5$$10')
        expect(result).to eq('10')
      end
    end

    context 'when status field does not exist' do
      before do
        allow(Task::TaskFormHelper).to receive(:active_task_form_fields).and_return([])
      end

      it 'returns original field_value' do
        result = helper.resolve_status_value(10)
        expect(result).to eq(10)
      end
    end

    context 'when status choice is not found' do
      it 'returns original field_value when choice id does not match' do
        result = helper.resolve_status_value(999)
        expect(result).to eq(999)
      end
    end

    context 'when status_field exists but choices is empty' do
      before do
        empty_status_field = double('StatusField', name: 'status', choices: [])
        allow(Task::TaskFormHelper).to receive(:active_task_form_fields).and_return([empty_status_field])
      end

      it 'returns original field_value' do
        result = helper.resolve_status_value(10)
        expect(result).to eq(10)
      end
    end
  end

  describe '#resolve_action_names' do
    it 'returns action_data as-is' do
      action_data = { action: 'test_action' }
      result = helper.resolve_action_names(action_data)
      expect(result).to eq(action_data)
    end

    it 'returns empty hash when action_data is empty' do
      result = helper.resolve_action_names({})
      expect(result).to eq({})
    end

    it 'returns nil when action_data is nil' do
      result = helper.resolve_action_names(nil)
      expect(result).to be_nil
    end
  end

  describe '#choice_column' do
    let(:field) { double('Field') }

    it 'returns :id for any field and type' do
      result = helper.choice_column(field, :some_type)
      expect(result).to eq(:id)
    end

    it 'returns :id when field is nil' do
      result = helper.choice_column(nil, :some_type)
      expect(result).to eq(:id)
    end

    it 'returns :id when type is nil' do
      result = helper.choice_column(field, nil)
      expect(result).to eq(:id)
    end
  end

  describe '#field_picklists' do
    let(:field) { double('Field', choices: status_choices) }

    it 'returns field.choices' do
      result = helper.field_picklists(field)
      expect(result).to eq(status_choices)
    end

    it 'returns empty array when field has no choices' do
      empty_field = double('Field', choices: [])
      result = helper.field_picklists(empty_field)
      expect(result).to eq([])
    end
  end

  describe '#should_transform_field?' do
    context 'when field is custom and field_type is custom_multi_select_dropdown' do
      it 'returns false' do
        field = double('Field', custom: true, field_type: 'custom_multi_select_dropdown')
        result = helper.should_transform_field?(field)
        expect(result).to be false
      end
    end

    context 'when field is custom and field_type is custom_dropdown' do
      it 'returns true' do
        field = double('Field', custom: true, field_type: 'custom_dropdown')
        result = helper.should_transform_field?(field)
        expect(result).to be true
      end
    end

    context 'when field is not custom' do
      it 'returns false' do
        field = double('Field', custom: false, field_type: 'custom_dropdown')
        result = helper.should_transform_field?(field)
        expect(result).to be false
      end
    end

    context 'when field_type is not in the list' do
      it 'returns false' do
        field = double('Field', custom: true, field_type: 'text')
        result = helper.should_transform_field?(field)
        expect(result).to be false
      end
    end

    context 'when field_type is symbol' do
      it 'returns true for symbol type (converted to string)' do
        field = double('Field', custom: true, field_type: :custom_dropdown)
        result = helper.should_transform_field?(field)
        expect(result).to be true
      end
    end
  end

  describe '#field_api_name' do
    before do
      allow(helper).to receive(:add_sandbox_marker).and_return('field_marker_id')
    end

    context 'when field exists and is not default' do
      it 'returns sandbox marker id' do
        result = helper.field_api_name('title', :ticket_task)
        expect(result).to eq('field_marker_id')
        expect(helper).to have_received(:add_sandbox_marker).with(
          task_fields[1],
          :TicketTaskFieldConfiguration,
          field: task_fields[1]
        )
      end
    end

    context 'when field does not exist' do
      it 'returns field_name' do
        result = helper.field_api_name('nonexistent', :ticket_task)
        expect(result).to eq('nonexistent')
        expect(helper).not_to have_received(:add_sandbox_marker)
      end
    end

    context 'when field is default field' do
      it 'returns field_name' do
        result = helper.field_api_name('description', :ticket_task)
        expect(result).to eq('description')
        expect(helper).not_to have_received(:add_sandbox_marker)
      end
    end

    context 'when field_type is :current_user' do
      it 'uses UserFieldConfiguration' do
        current_user_field = double('ContactField', name: 'email', default_field?: false)
        allow(user_interface).to receive(:contact_fields_from_cache).and_return([current_user_field])
        allow(helper).to receive(:add_sandbox_marker).and_return('user_marker_id')

        result = helper.field_api_name('email', :current_user)
        expect(result).to eq('user_marker_id')
        expect(helper).to have_received(:add_sandbox_marker).with(
          current_user_field,
          :UserFieldConfiguration,
          field: current_user_field
        )
      end
    end

    context 'when field_type is not provided' do
      it 'uses module_name as default' do
        result = helper.field_api_name('title', :ticket_task)
        expect(result).to eq('field_marker_id')
      end
    end
  end

  describe '#resolve_picklist_value_by_id' do
    let(:picklists) { status_choices }

    context 'when picklist choice is found' do
      it 'returns choice id for matching value' do
        result = helper.resolve_picklist_value_by_id(picklists, 10)
        expect(result).to eq('10')
      end

      it 'handles string value' do
        result = helper.resolve_picklist_value_by_id(picklists, '10')
        expect(result).to eq('10')
      end

      it 'handles value with $$ separator' do
        result = helper.resolve_picklist_value_by_id(picklists, '5$$10')
        expect(result).to eq('10')
      end
    end

    context 'when picklist choice is not found' do
      it 'returns original field_value' do
        result = helper.resolve_picklist_value_by_id(picklists, 999)
        expect(result).to eq(999)
      end

      it 'returns original field_value for string' do
        result = helper.resolve_picklist_value_by_id(picklists, '999')
        expect(result).to eq('999')
      end
    end

    context 'when picklists is empty' do
      it 'returns original field_value' do
        result = helper.resolve_picklist_value_by_id([], 10)
        expect(result).to eq(10)
      end
    end

    context 'when field_value is nil' do
      it 'returns nil' do
        result = helper.resolve_picklist_value_by_id(picklists, nil)
        expect(result).to be_nil
      end
    end
  end

  describe '#transform_field_name?' do
    it 'returns true for any field_name' do
      expect(helper.transform_field_name?('title')).to be true
      expect(helper.transform_field_name?('status')).to be true
      expect(helper.transform_field_name?('any_field')).to be true
    end

    it 'returns true for nil' do
      expect(helper.transform_field_name?(nil)).to be true
    end
  end

  describe 'private methods' do
    describe '#parse_choice_id_from_value' do
      context 'when value contains $$ separator' do
        it 'returns the part after $$' do
          result = helper.send(:parse_choice_id_from_value, '5$$10')
          expect(result).to eq('10')
        end

        it 'handles multiple $$ separators' do
          result = helper.send(:parse_choice_id_from_value, '1$$2$$3')
          expect(result).to eq('3')
        end
      end

      context 'when value does not contain $$ separator' do
        it 'returns the value as string' do
          result = helper.send(:parse_choice_id_from_value, 10)
          expect(result).to eq(10)
        end

        it 'returns string value as-is' do
          result = helper.send(:parse_choice_id_from_value, '10')
          expect(result).to eq('10')
        end
      end

      context 'when value is blank' do
        it 'returns nil for nil' do
          result = helper.send(:parse_choice_id_from_value, nil)
          expect(result).to be_nil
        end

        it 'returns empty string for empty string' do
          result = helper.send(:parse_choice_id_from_value, '')
          expect(result).to eq('')
        end
      end
    end

    describe '#user_interface' do
      it 'creates and memoizes user interface instance' do
        # First call should create the instance
        first_call = helper.send(:user_interface)
        expect(first_call).to eq(user_interface)
        expect(Users::Services::PublicInterface).to have_received(:new).once

        # Second call should return the same instance (memoized)
        second_call = helper.send(:user_interface)
        expect(second_call).to eq(user_interface)
        expect(Users::Services::PublicInterface).to have_received(:new).once
      end
    end
  end

  describe 'integration scenarios' do
    before do
      allow(helper).to receive(:add_sandbox_marker).and_return('marker_id')
    end

    it 'handles complete workflow for status transformation' do
      # Test the complete flow for status transformation
      status_value = 10
      transformed = helper.transform_status_value(status_value)
      expect(transformed).to eq('marker_id')
      expect(helper).to have_received(:add_sandbox_marker)
    end

    it 'handles complete workflow for field API name resolution' do
      # Test the complete flow for field API name
      api_name = helper.field_api_name('title', :ticket_task)
      expect(api_name).to eq('marker_id')
    end

    it 'handles complete workflow for picklist value resolution' do
      # Test the complete flow for picklist value
      resolved = helper.resolve_picklist_value_by_id(status_choices, '5$$10')
      expect(resolved).to eq('10')
    end

    it 'handles edge cases with various input types' do
      # Test with different input types
      expect(helper.choice_column(nil, nil)).to eq(:id)
      expect(helper.field_picklists(double('Field', choices: []))).to eq([])
      expect(helper.resolve_action_names({})).to eq({})
    end

    it 'handles workflow with current_user field type' do
      # Test workflow with current_user
      field_config = helper.field_configuration_type(:current_user)
      fields = helper.fields_based_on_type(:current_user)

      expect(field_config).to eq(:UserFieldConfiguration)
      expect(fields).to eq(contact_fields)
    end
  end
end
