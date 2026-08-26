# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/instance_management/problem_business_rule_helper"

RSpec.describe ItilBusinessRule::Services::InstanceManagement::ProblemBusinessRuleHelper, type: :unit do
  # Create a test class that includes the module
  let(:test_class) do
    Class.new do
      include ItilBusinessRule::Services::InstanceManagement::ProblemBusinessRuleHelper
    end
  end

  let(:helper) { test_class.new }
  let(:user_interface) { instance_double('Users::Services::PublicInterface') }
  let(:problem_interface) { double('Problem::Services::PublicInterface') }
  let(:contact_fields) { [double('ContactField', name: 'email'), double('ContactField', name: 'phone')] }
  let(:problem_fields) { [double('ProblemField', name: 'title'), double('ProblemField', name: 'description')] }
  let(:workspace) { double('Workspace') }
  let(:business_rule) { double('BusinessRule', workspace: workspace) }

  before do
    # Stub the service classes
    stub_const('Users::Services::PublicInterface', Class.new)
    stub_const('Problem::Services::PublicInterface', Class.new)

    # Stub the interfaces
    allow(Users::Services::PublicInterface).to receive(:new).and_return(user_interface)
    allow(Problem::Services::PublicInterface).to receive(:new).and_return(problem_interface)

    # Stub the interface methods
    allow(user_interface).to receive(:contact_fields_from_cache).and_return(contact_fields)
    allow(problem_interface).to receive(:all_problem_fields_from_cache).and_return(problem_fields)

    # Stub Workspace.current
    stub_const('Workspace', Class.new) unless defined?(Workspace)
    allow(Workspace).to receive(:current).and_return(workspace)
  end

  describe '#module_name' do
    it 'returns :problem for nil type' do
      result = helper.module_name(nil)
      expect(result).to eq(:problem)
    end

    it 'returns :problem for any type' do
      result = helper.module_name(:ticket)
      expect(result).to eq(:problem)
    end

    it 'returns :problem for string type' do
      result = helper.module_name('change')
      expect(result).to eq(:problem)
    end

    it 'returns :problem for symbol type' do
      result = helper.module_name(:problem)
      expect(result).to eq(:problem)
    end
  end

  describe '#field_configuration_type' do
    context 'when field_type is :current_user' do
      it 'returns :UserFieldConfiguration' do
        result = helper.field_configuration_type(:current_user)
        expect(result).to eq(:UserFieldConfiguration)
      end
    end

    context 'when field_type is :requester' do
      it 'returns :UserFieldConfiguration' do
        result = helper.field_configuration_type(:requester)
        expect(result).to eq(:UserFieldConfiguration)
      end
    end

    context 'when field_type is :requested_for' do
      it 'returns :UserFieldConfiguration' do
        result = helper.field_configuration_type(:requested_for)
        expect(result).to eq(:UserFieldConfiguration)
      end
    end

    context 'when field_type is a string' do
      it 'returns :UserFieldConfiguration for current_user' do
        result = helper.field_configuration_type('current_user')
        expect(result).to eq(:UserFieldConfiguration)
      end

      it 'returns :UserFieldConfiguration for requester' do
        result = helper.field_configuration_type('requester')
        expect(result).to eq(:UserFieldConfiguration)
      end

      it 'returns :UserFieldConfiguration for requested_for' do
        result = helper.field_configuration_type('requested_for')
        expect(result).to eq(:UserFieldConfiguration)
      end
    end

    context 'when field_type is not a user field' do
      it 'returns :ProblemFieldConfiguration for :problem' do
        result = helper.field_configuration_type(:problem)
        expect(result).to eq(:ProblemFieldConfiguration)
      end

      it 'returns :ProblemFieldConfiguration for :title' do
        result = helper.field_configuration_type(:title)
        expect(result).to eq(:ProblemFieldConfiguration)
      end

      it 'returns :ProblemFieldConfiguration for :description' do
        result = helper.field_configuration_type(:description)
        expect(result).to eq(:ProblemFieldConfiguration)
      end

      it 'returns :ProblemFieldConfiguration for string problem' do
        result = helper.field_configuration_type('problem')
        expect(result).to eq(:ProblemFieldConfiguration)
      end

      it 'raises NoMethodError for nil' do
        expect { helper.field_configuration_type(nil) }.to raise_error(NoMethodError, /undefined method.*to_sym.*for nil/)
      end
    end

    context 'when field_type is not provided' do
      it 'returns :ProblemFieldConfiguration with default parameter' do
        result = helper.field_configuration_type
        expect(result).to eq(:ProblemFieldConfiguration)
      end
    end
  end

  describe '#picklists_configuration_type' do
    context 'when nested_choice_type is :category' do
      it 'returns :ItilSharedPicklistConfiguration' do
        result = helper.picklists_configuration_type(:category)
        expect(result).to eq(:ItilSharedPicklistConfiguration)
      end
    end

    context 'when nested_choice_type is not :category' do
      it 'returns :ProblemPicklistConfiguration for :priority' do
        result = helper.picklists_configuration_type(:priority)
        expect(result).to eq(:ProblemPicklistConfiguration)
      end

      it 'returns :ProblemPicklistConfiguration for :status' do
        result = helper.picklists_configuration_type(:status)
        expect(result).to eq(:ProblemPicklistConfiguration)
      end

      it 'returns :ProblemPicklistConfiguration for :impact' do
        result = helper.picklists_configuration_type(:impact)
        expect(result).to eq(:ProblemPicklistConfiguration)
      end

      it 'returns :ProblemPicklistConfiguration for string type' do
        result = helper.picklists_configuration_type('priority')
        expect(result).to eq(:ProblemPicklistConfiguration)
      end

      it 'returns :ProblemPicklistConfiguration for nil' do
        result = helper.picklists_configuration_type(nil)
        expect(result).to eq(:ProblemPicklistConfiguration)
      end
    end
  end

  describe '#fields_based_on_type' do
    context 'when field_type is :current_user' do
      it 'returns contact fields from user interface' do
        result = helper.fields_based_on_type(:current_user)
        expect(result).to eq(contact_fields)
        expect(user_interface).to have_received(:contact_fields_from_cache)
      end
    end

    context 'when field_type is not :current_user' do
      context 'when Workspace.current is available' do
        it 'returns problem fields for :problem using Workspace.current' do
          result = helper.fields_based_on_type(:problem)
          expect(result).to eq(problem_fields)
          expect(Workspace).to have_received(:current)
          expect(problem_interface).to have_received(:all_problem_fields_from_cache).with(workspace: workspace)
        end

        it 'returns problem fields for :title using Workspace.current' do
          result = helper.fields_based_on_type(:title)
          expect(result).to eq(problem_fields)
          expect(Workspace).to have_received(:current)
          expect(problem_interface).to have_received(:all_problem_fields_from_cache).with(workspace: workspace)
        end

        it 'returns problem fields for :description using Workspace.current' do
          result = helper.fields_based_on_type(:description)
          expect(result).to eq(problem_fields)
          expect(Workspace).to have_received(:current)
          expect(problem_interface).to have_received(:all_problem_fields_from_cache).with(workspace: workspace)
        end

        it 'returns problem fields for string type using Workspace.current' do
          result = helper.fields_based_on_type('problem')
          expect(result).to eq(problem_fields)
          expect(Workspace).to have_received(:current)
          expect(problem_interface).to have_received(:all_problem_fields_from_cache).with(workspace: workspace)
        end

        it 'returns problem fields for nil using Workspace.current' do
          result = helper.fields_based_on_type(nil)
          expect(result).to eq(problem_fields)
          expect(Workspace).to have_received(:current)
          expect(problem_interface).to have_received(:all_problem_fields_from_cache).with(workspace: workspace)
        end
      end

      context 'when Workspace.current is nil and business_rule.workspace is used' do
        before do
          allow(Workspace).to receive(:current).and_return(nil)
          allow(helper).to receive(:business_rule).and_return(business_rule)
        end

        it 'returns problem fields using business_rule.workspace when Workspace.current is nil' do
          result = helper.fields_based_on_type(:problem)
          expect(result).to eq(problem_fields)
          expect(Workspace).to have_received(:current)
          expect(helper).to have_received(:business_rule)
          expect(problem_interface).to have_received(:all_problem_fields_from_cache).with(workspace: workspace)
        end

        it 'returns problem fields using business_rule.workspace for :title when Workspace.current is nil' do
          result = helper.fields_based_on_type(:title)
          expect(result).to eq(problem_fields)
          expect(Workspace).to have_received(:current)
          expect(helper).to have_received(:business_rule)
          expect(problem_interface).to have_received(:all_problem_fields_from_cache).with(workspace: workspace)
        end
      end
    end

    context 'when field_type is not provided' do
      it 'returns problem fields with default parameter using Workspace.current' do
        result = helper.fields_based_on_type
        expect(result).to eq(problem_fields)
        expect(Workspace).to have_received(:current)
        expect(problem_interface).to have_received(:all_problem_fields_from_cache).with(workspace: workspace)
      end
    end
  end

  describe 'private methods' do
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

    describe '#problem_interface' do
      it 'creates and memoizes problem interface instance' do
        # First call should create the instance
        first_call = helper.send(:problem_interface)
        expect(first_call).to eq(problem_interface)
        expect(Problem::Services::PublicInterface).to have_received(:new).once

        # Second call should return the same instance (memoized)
        second_call = helper.send(:problem_interface)
        expect(second_call).to eq(problem_interface)
        expect(Problem::Services::PublicInterface).to have_received(:new).once
      end
    end
  end

  describe '#field_picklists' do
    let(:field) { double('Field', picklist_values: %w[value1 value2]) }

    it 'returns picklist_values from field' do
      result = helper.field_picklists(field)
      expect(result).to eq(%w[value1 value2])
    end

    it 'handles field with empty picklist_values' do
      field_with_empty = double('Field', picklist_values: [])
      result = helper.field_picklists(field_with_empty)
      expect(result).to eq([])
    end
  end

  describe '#should_transform_field?' do
    context 'when field_type is custom_multi_select_dropdown' do
      it 'returns true' do
        field = double('Field', field_type: 'custom_multi_select_dropdown')
        result = helper.should_transform_field?(field)
        expect(result).to be true
      end
    end

    context 'when field_type is custom_dropdown' do
      it 'returns true' do
        field = double('Field', field_type: 'custom_dropdown')
        result = helper.should_transform_field?(field)
        expect(result).to be true
      end
    end

    context 'when field_type is not transformable' do
      it 'returns false for custom_text' do
        field = double('Field', field_type: 'custom_text')
        result = helper.should_transform_field?(field)
        expect(result).to be false
      end

      it 'returns false for custom_email' do
        field = double('Field', field_type: 'custom_email')
        result = helper.should_transform_field?(field)
        expect(result).to be false
      end
    end
  end

  describe '#field_api_name' do
    let(:field_name) { 'test_field' }
    let(:field) { double('Field', name: 'test_field', default_field?: false) }
    let(:fields_array) { [field] }

    before do
      allow(helper).to receive(:add_sandbox_marker).and_return('sandbox_marker_id')
    end

    context 'when field is found and not default' do
      it 'calls add_sandbox_marker with field and configuration type' do
        allow(helper).to receive(:fields_based_on_type).and_return(fields_array)

        result = helper.field_api_name(field_name, :problem)

        expect(helper).to have_received(:fields_based_on_type).with(:problem)
        expect(helper).to have_received(:add_sandbox_marker).with(field, :ProblemFieldConfiguration)
        expect(result).to eq('sandbox_marker_id')
      end
    end

    context 'when field is not found' do
      it 'returns field_name when field is blank' do
        allow(helper).to receive(:fields_based_on_type).and_return([])

        result = helper.field_api_name(field_name, :problem)

        expect(helper).to have_received(:fields_based_on_type).with(:problem)
        expect(helper).not_to have_received(:add_sandbox_marker)
        expect(result).to eq(field_name)
      end
    end

    context 'when field is default' do
      let(:default_field) { double('Field', name: 'test_field', default_field?: true) }
      let(:fields_with_default) { [default_field] }

      it 'returns field_name when field is default' do
        allow(helper).to receive(:fields_based_on_type).and_return(fields_with_default)

        result = helper.field_api_name(field_name, :problem)

        expect(helper).to have_received(:fields_based_on_type).with(:problem)
        expect(helper).not_to have_received(:add_sandbox_marker)
        expect(result).to eq(field_name)
      end
    end

    context 'when field_type is :current_user' do
      let(:user_field) { double('ContactField', name: 'email', default_field?: false) }
      let(:user_fields_array) { [user_field] }

      it 'uses UserFieldConfiguration' do
        allow(helper).to receive(:fields_based_on_type).with(:current_user).and_return(user_fields_array)

        result = helper.field_api_name('email', :current_user)

        expect(helper).to have_received(:fields_based_on_type).with(:current_user)
        expect(helper).to have_received(:add_sandbox_marker).with(user_field, :UserFieldConfiguration)
        expect(result).to eq('sandbox_marker_id')
      end
    end

    context 'when default field_type is used' do
      it 'defaults to :ticket field_type' do
        allow(helper).to receive(:fields_based_on_type).with(:ticket).and_return(fields_array)

        helper.field_api_name(field_name)

        expect(helper).to have_received(:fields_based_on_type).with(:ticket)
        expect(helper).to have_received(:add_sandbox_marker).with(field, :ProblemFieldConfiguration)
      end
    end
  end

  describe '#resolve_picklist_value_by_id' do
    let(:picklists) { double('Picklists') }
    let(:picklist_record) { double('PicklistRecord', display_id: 789) }

    context 'when picklist is found by id' do
      it 'returns display_id' do
        allow(picklists).to receive(:find_by).with(id: 123).and_return(picklist_record)

        result = helper.resolve_picklist_value_by_id(picklists, 123)

        expect(result).to eq(789)
      end
    end

    context 'when picklist is not found' do
      it 'returns field_value' do
        allow(picklists).to receive(:find_by).with(id: 123).and_return(nil)

        result = helper.resolve_picklist_value_by_id(picklists, 123)

        expect(result).to eq(123)
      end
    end

    context 'when picklist has nil display_id' do
      let(:picklist_with_nil) { double('PicklistRecord', display_id: nil) }

      it 'returns field_value' do
        allow(picklists).to receive(:find_by).with(id: 123).and_return(picklist_with_nil)

        result = helper.resolve_picklist_value_by_id(picklists, 123)

        expect(result).to eq(123)
      end
    end
  end

  describe '#transform_field_name?' do
    context 'when field_name is an Integer' do
      it 'returns true' do
        result = helper.transform_field_name?(123)
        expect(result).to be true
      end

      it 'returns true for zero' do
        result = helper.transform_field_name?(0)
        expect(result).to be true
      end

      it 'returns true for negative integer' do
        result = helper.transform_field_name?(-1)
        expect(result).to be true
      end
    end

    context 'when field_name is not an Integer' do
      it 'returns false for string' do
        result = helper.transform_field_name?('field_name')
        expect(result).to be false
      end

      it 'returns false for symbol' do
        result = helper.transform_field_name?(:field_name)
        expect(result).to be false
      end

      it 'returns false for nil' do
        result = helper.transform_field_name?(nil)
        expect(result).to be false
      end
    end
  end

  describe 'integration scenarios' do
    it 'handles complete workflow for user field configuration' do
      # Test the complete flow for a user field
      module_name = helper.module_name(:ticket)
      field_config = helper.field_configuration_type(:current_user)
      picklist_config = helper.picklists_configuration_type(:priority)
      fields = helper.fields_based_on_type(:current_user)

      expect(module_name).to eq(:problem)
      expect(field_config).to eq(:UserFieldConfiguration)
      expect(picklist_config).to eq(:ProblemPicklistConfiguration)
      expect(fields).to eq(contact_fields)
    end

    it 'handles complete workflow for problem field configuration' do
      # Test the complete flow for a problem field
      module_name = helper.module_name(:problem)
      field_config = helper.field_configuration_type(:title)
      picklist_config = helper.picklists_configuration_type(:category)
      fields = helper.fields_based_on_type(:title)

      expect(module_name).to eq(:problem)
      expect(field_config).to eq(:ProblemFieldConfiguration)
      expect(picklist_config).to eq(:ItilSharedPicklistConfiguration)
      expect(fields).to eq(problem_fields)
    end

    it 'handles edge cases with various input types' do
      # Test with different input types that don't have to_sym method
      expect { helper.field_configuration_type(1) }.to raise_error(NoMethodError, /undefined method.*to_sym.*for an instance of Integer/)
      expect { helper.field_configuration_type([]) }.to raise_error(NoMethodError, /undefined method.*to_sym.*for an instance of Array/)
      expect { helper.field_configuration_type({}) }.to raise_error(NoMethodError, /undefined method.*to_sym.*for an instance of Hash/)

      expect(helper.picklists_configuration_type(1)).to eq(:ProblemPicklistConfiguration)
      expect(helper.picklists_configuration_type([])).to eq(:ProblemPicklistConfiguration)
      expect(helper.picklists_configuration_type({})).to eq(:ProblemPicklistConfiguration)
    end
  end
end
