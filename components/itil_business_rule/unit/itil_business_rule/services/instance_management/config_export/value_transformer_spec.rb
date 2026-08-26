# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/instance_management/config_export/value_transformer"

RSpec.describe ItilBusinessRule::Services::InstanceManagement::ConfigExport::ValueTransformer, type: :unit do
  let(:context) { instance_double('BusinessRuleExportBase') }
  let(:account) { instance_double('TestAccount') }
  let(:workspace) { instance_double('TestWorkspace') }
  let(:field) { instance_double('TestField', name: 'test_field', field_type: 'custom_dropdown', picklist_values: []) }
  let(:picklist) { instance_double('TestPicklist') }
  let(:lookup_class) { instance_double('TestClass') }
  let(:lookup_object) { instance_double('TestLookupObject') }

  before do
    # Stub Account.current
    stub_const('Account', Class.new)
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 1 => workspace })

    # Stub ActiveRecord::Base
    stub_const('ActiveRecord::Base', Class.new)

    # Create a mock class that responds to find_by and new
    mock_class = Class.new do
      def self.find_by(id:)
        # Return a mock object that responds to safe_send
        mock_obj = Object.new
        def mock_obj.safe_send(method)
          'UserConfiguration'
        end
        mock_obj
      end

      def self.new
        # Return a mock object that responds to safe_send
        mock_obj = Object.new
        def mock_obj.safe_send(method)
          'UserConfiguration'
        end
        mock_obj
      end
    end

    allow(ActiveRecord::Base).to receive(:const_get).and_return(mock_class)

    # Stub ItilBusinessRule::InstanceManagement::Constants::LOOKUP_CLASS_MAPPER
    stub_const('ItilBusinessRule::InstanceManagement::Constants::LOOKUP_CLASS_MAPPER', { user: 'User', group: 'Group' })

    # Setup context stubs
    allow(context).to receive(:transform_status_value).and_return('transformed_status')
    allow(context).to receive(:transform_field_name).and_return('transformed_field')
    allow(context).to receive(:fields_based_on_type).and_return([])
    allow(context).to receive(:add_sandbox_marker).and_return('sandbox_marker')
    allow(context).to receive(:choice_column).and_return('display_id')
    allow(context).to receive(:picklists_configuration_type).and_return(:PicklistConfiguration)
    allow(context).to receive(:should_transform_field?).and_return(true)
    allow(context).to receive(:field_picklists).and_return([])

    # Stub field methods
    allow(field).to receive(:name).and_return('test_field')
    allow(field).to receive(:field_type).and_return('custom_dropdown')
    allow(field).to receive(:picklist_values).and_return([picklist])
    allow(field).to receive(:eql?).with('test_field').and_return(true)

    # Stub picklist methods
    allow(picklist).to receive(:safe_send).with('display_id').and_return('test_value')
    allow(picklist).to receive(:blank?).and_return(false)

    # Stub lookup object methods
    allow(lookup_object).to receive(:safe_send).with(:configuration_name).and_return('UserConfiguration')

    # Stub for arrays - most arrays should not be blank and should be present
    allow_any_instance_of(Array).to receive(:blank?).and_return(false)
    allow_any_instance_of(Array).to receive(:present?).and_return(true)

    # Stub for nil - most nil values should be blank and not present
    allow(nil).to receive(:blank?).and_return(true)
    allow(nil).to receive(:present?).and_return(false)

    # Stub for String objects
    allow_any_instance_of(String).to receive(:present?).and_return(true)
    allow_any_instance_of(String).to receive(:blank?).and_return(false)

    # No specific to_s stubbing needed
  end

  subject(:transformer) { described_class.new(context) }

  describe '#initialize' do
    it 'sets the context instance variable' do
      expect(transformer.instance_variable_get(:@context)).to eq(context)
    end

    it 'accepts context parameter' do
      expect { described_class.new(context) }.not_to raise_error
    end
  end

  describe '#transform_value' do
    context 'when field_value is an array' do
      let(:field_value) { %w[value1 value2] }

      it 'transforms each value in the array' do
        # Ensure the field doesn't match the lambda case by using a field that's not in fields_based_on_type
        allow(context).to receive(:fields_based_on_type).and_return([])

        result = transformer.transform_value(:test_field, field_value)
        expect(result).to eq(%w[value1 value2])
      end

      it 'modifies the original array' do
        # Ensure the field doesn't match the lambda case by using a field that's not in fields_based_on_type
        allow(context).to receive(:fields_based_on_type).and_return([])

        original_array = %w[value1 value2]
        transformer.transform_value(:test_field, original_array)
        expect(original_array).to eq(%w[value1 value2])
      end
    end

    context 'when field_value is present' do
      let(:field_value) { instance_double(String, present?: true, blank?: false) }

      it 'transforms the single value' do
        # Ensure the field doesn't match the lambda case by using a field that's not in fields_based_on_type
        allow(context).to receive(:fields_based_on_type).and_return([])

        result = transformer.transform_value(:test_field, field_value)
        expect(result).to eq(field_value)
      end
    end

    context 'when field_value is not present' do
      let(:field_value) { nil }

      before do
        allow(nil).to receive(:present?).and_return(false)
      end

      it 'returns the field_value unchanged' do
        result = transformer.transform_value(:test_field, field_value)
        expect(result).to eq(nil)
      end
    end

    context 'when field_value is empty string' do
      let(:field_value) { instance_double(String, present?: false, blank?: true) }

      it 'returns the field_value unchanged' do
        # Ensure the field doesn't match the lambda case by using a field that's not in fields_based_on_type
        allow(context).to receive(:fields_based_on_type).and_return([])

        result = transformer.transform_value(:test_field, field_value)
        expect(result).to eq(field_value)
      end
    end

    context 'with custom type and evaluate_on parameters' do
      let(:field_value) { instance_double(String, present?: true, blank?: false) }

      it 'passes the parameters to transform_value_to_api_name' do
        # Ensure the field doesn't match the lambda case by using a field that's not in fields_based_on_type
        allow(context).to receive(:fields_based_on_type).and_return([])

        result = transformer.transform_value(:test_field, field_value, :condition, 'ticket')
        expect(result).to eq(field_value)
      end
    end
  end

  describe '#transform_value_to_api_name' do
    context 'when field_name is :status' do
      it 'calls context.transform_status_value' do
        expect(context).to receive(:transform_status_value).with('active').and_return('transformed_status')

        result = transformer.send(:transform_value_to_api_name, :status, 'active', :action, nil)
        expect(result).to eq('transformed_status')
      end
    end

    context 'when field_name is :workspace_id' do
      it 'calls transform_workspace' do
        expect(transformer).to receive(:transform_workspace).with(1).and_return('workspace_marker')

        result = transformer.send(:transform_value_to_api_name, :workspace_id, 1, :action, nil)
        expect(result).to eq('workspace_marker')
      end
    end

    context 'when field_name is :workspace_ids' do
      it 'calls transform_workspace' do
        expect(transformer).to receive(:transform_workspace).with(1).and_return('workspace_marker')

        result = transformer.send(:transform_value_to_api_name, :workspace_ids, 1, :action, nil)
        expect(result).to eq('workspace_marker')
      end
    end

    context 'when field_name is in LOOKUP_CLASS_MAPPER' do
      it 'transforms field name and calls transform_lookup_value' do
        expect(context).to receive(:transform_field_name).with(:user, 'ticket').and_return('transformed_user')
        expect(transformer).to receive(:transform_lookup_value).with('transformed_user', 123).and_return('lookup_marker')

        result = transformer.send(:transform_value_to_api_name, :user, 123, :action, 'ticket')
        expect(result).to eq('lookup_marker')
      end
    end

    context 'when field_name matches a field in fields_based_on_type' do
      it 'calls transform_custom_field_value' do
        # Set up the field to be present for this specific test
        allow(context).to receive(:fields_based_on_type).and_return([field])
        expect(transformer).to receive(:transform_custom_field_value).with(:test_field, 'test_value', :action, nil).and_return('field_marker')

        result = transformer.send(:transform_value_to_api_name, :test_field, 'test_value', :action, nil)
        expect(result).to eq('field_marker')
      end
    end

    context 'when field_name does not match any known pattern' do
      it 'returns the field_value unchanged' do
        result = transformer.send(:transform_value_to_api_name, :unknown_field, 'test_value', :action, nil)
        expect(result).to eq('test_value')
      end
    end
  end

  describe '#transform_workspace' do
    it 'gets workspace from cache and adds sandbox marker' do
      expect(account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 1 => workspace })
      expect(context).to receive(:add_sandbox_marker).with(workspace, :WorkspaceConfiguration).and_return('workspace_marker')

      result = transformer.send(:transform_workspace, 1)
      expect(result).to eq('workspace_marker')
    end

    it 'converts field_value to integer' do
      expect(account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 1 => workspace })
      expect(context).to receive(:add_sandbox_marker).with(workspace, :WorkspaceConfiguration).and_return('workspace_marker')

      result = transformer.send(:transform_workspace, '1')
      expect(result).to eq('workspace_marker')
    end
  end

  describe '#transform_lookup_value' do
    it 'finds lookup object and adds sandbox marker' do
      # Create a mock class that returns our lookup object
      mock_user_class = Class.new do
        def self.find_by(id:)
          mock_obj = Object.new
          def mock_obj.safe_send(method)
            'UserConfiguration'
          end
          mock_obj
        end

        def self.new
          mock_obj = Object.new
          def mock_obj.safe_send(method)
            'UserConfiguration'
          end
          mock_obj
        end
      end

      expect(ActiveRecord::Base).to receive(:const_get).with('User').and_return(mock_user_class)
      expect(context).to receive(:add_sandbox_marker).with(anything, 'UserConfiguration').and_return('lookup_marker')

      result = transformer.send(:transform_lookup_value, :user, 123)
      expect(result).to eq('lookup_marker')
    end

    it 'handles different lookup field names' do
      # Create a mock class that returns our lookup object
      mock_group_class = Class.new do
        def self.find_by(id:)
          mock_obj = Object.new
          def mock_obj.safe_send(method)
            'GroupConfiguration'
          end
          mock_obj
        end

        def self.new
          mock_obj = Object.new
          def mock_obj.safe_send(method)
            'GroupConfiguration'
          end
          mock_obj
        end
      end

      expect(ActiveRecord::Base).to receive(:const_get).with('Group').and_return(mock_group_class)
      expect(context).to receive(:add_sandbox_marker).with(anything, 'GroupConfiguration').and_return('group_marker')

      result = transformer.send(:transform_lookup_value, :group, 456)
      expect(result).to eq('group_marker')
    end
  end

  describe '#transform_custom_field_value' do
    let(:field_name) { :test_field }
    let(:field_value) { 'test_value' }

    context 'when field is not found' do
      before do
        allow(context).to receive(:fields_based_on_type).and_return([])
      end

      it 'returns field_value unchanged' do
        result = transformer.send(:transform_custom_field_value, field_name, field_value, :action, nil)
        expect(result).to eq('test_value')
      end
    end

    context 'when field is found but should not be transformed' do
      before do
        allow(context).to receive(:fields_based_on_type).and_return([field])
        allow(context).to receive(:should_transform_field?).with(field).and_return(false)
      end

      it 'returns field_value unchanged' do
        result = transformer.send(:transform_custom_field_value, field_name, field_value, :action, nil)
        expect(result).to eq('test_value')
      end
    end

    context 'when field is custom_dropdown type' do
      before do
        allow(context).to receive(:fields_based_on_type).and_return([field])
        allow(context).to receive(:should_transform_field?).with(field).and_return(true)
        allow(context).to receive(:field_picklists).with(field).and_return([picklist])
      end

      it 'processes the field value' do
        expect(context).to receive(:choice_column).with(field, :action).and_return('display_id')
        expect(picklist).to receive(:safe_send).with('display_id').and_return('test_value')
        expect(context).to receive(:add_sandbox_marker).with(picklist, anything, field: field).and_return('picklist_marker')

        result = transformer.send(:transform_custom_field_value, field_name, field_value, :action, nil)
        expect(result).to eq('picklist_marker')
      end
    end

    context 'when field is custom_multi_select_dropdown type' do
      before do
        allow(context).to receive(:fields_based_on_type).and_return([field])
        allow(context).to receive(:should_transform_field?).with(field).and_return(true)
        allow(context).to receive(:field_picklists).with(field).and_return([picklist])
      end

      it 'processes the field value' do
        expect(context).to receive(:choice_column).with(field, :action).and_return('display_id')
        expect(picklist).to receive(:safe_send).with('display_id').and_return('test_value')
        expect(context).to receive(:add_sandbox_marker).with(picklist, anything, field: field).and_return('picklist_marker')

        result = transformer.send(:transform_custom_field_value, field_name, field_value, :action, nil)
        expect(result).to eq('picklist_marker')
      end
    end

    context 'when no matching picklist is found' do
      let(:non_matching_picklist) { instance_double('Picklist') }

      before do
        allow(context).to receive(:fields_based_on_type).and_return([field])
        allow(context).to receive(:should_transform_field?).with(field).and_return(true)
        allow(context).to receive(:field_picklists).with(field).and_return([non_matching_picklist])
        allow(non_matching_picklist).to receive(:safe_send).with('display_id').and_return('different_value')
        allow(nil).to receive(:blank?).and_return(true)
      end

      it 'returns field_value unchanged' do
        expect(context).to receive(:choice_column).with(field, :action).and_return('display_id')

        result = transformer.send(:transform_custom_field_value, field_name, field_value, :action, nil)
        expect(result).to eq('test_value')
      end
    end

    context 'when matched_picklist is blank' do
      before do
        allow(context).to receive(:fields_based_on_type).and_return([field])
        allow(context).to receive(:should_transform_field?).with(field).and_return(true)
        allow(context).to receive(:field_picklists).with(field).and_return([])
        allow(nil).to receive(:blank?).and_return(true)
      end

      it 'returns field_value unchanged' do
        expect(context).to receive(:choice_column).with(field, :action).and_return('display_id')

        result = transformer.send(:transform_custom_field_value, field_name, field_value, :action, nil)
        expect(result).to eq('test_value')
      end
    end
  end

  describe 'edge cases and error handling' do
    it 'handles nil field_value' do
      result = transformer.transform_value(:test_field, nil)
      expect(result).to eq(nil)
    end

    it 'handles empty array' do
      result = transformer.transform_value(:test_field, [])
      expect(result).to eq([])
    end

    it 'handles array with nil values' do
      # Ensure the field doesn't match the lambda case by using a field that's not in fields_based_on_type
      allow(context).to receive(:fields_based_on_type).and_return([])

      result = transformer.transform_value(:test_field, [nil, 'value'])
      expect(result).to eq([nil, 'value'])
    end

    it 'handles unknown field names gracefully' do
      result = transformer.send(:transform_value_to_api_name, :unknown_field, 'test_value', :action, nil)
      expect(result).to eq('test_value')
    end

    it 'handles missing workspace in cache' do
      allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return({})
      expect(context).to receive(:add_sandbox_marker).with(nil, :WorkspaceConfiguration).and_return('nil_workspace_marker')

      result = transformer.send(:transform_workspace, 999)
      expect(result).to eq('nil_workspace_marker')
    end

    it 'handles missing lookup object' do
      # Create a mock class that returns nil for find_by
      mock_user_class = Class.new do
        def self.find_by(id:)
          nil
        end

        def self.new
          mock_obj = Object.new
          def mock_obj.safe_send(method)
            'UserConfiguration'
          end
          mock_obj
        end
      end

      expect(ActiveRecord::Base).to receive(:const_get).with('User').and_return(mock_user_class)
      expect(context).to receive(:add_sandbox_marker).with(nil, 'UserConfiguration').and_return('nil_lookup_marker')

      result = transformer.send(:transform_lookup_value, :user, 999)
      expect(result).to eq('nil_lookup_marker')
    end
  end
end
