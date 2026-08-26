# frozen_string_literal: true

# rubocop:disable Cop/CopDisableFinder, UnitSpec/RequireOnlyDescribedClass -- load ValueTransformer + ActiveSupport before the subclass
require 'active_support/core_ext/object/blank'
require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/instance_management/config_export/value_transformer"
require "#{ROOT}/lib/sandbox_management/change_risk_value_transformer"
# rubocop:enable Cop/CopDisableFinder, UnitSpec/RequireOnlyDescribedClass

RSpec.describe SandboxManagement::ChangeRiskValueTransformer, type: :unit do
  let(:context) { instance_double('BusinessRuleExportBase') }
  let(:account) { instance_double('TestAccount') }
  let(:workspace) { instance_double('TestWorkspace') }
  let(:field) { instance_double('TestField', name: 'test_field', field_type: 'custom_dropdown', picklist_values: []) }
  let(:picklist) { instance_double('TestPicklist') }
  let(:lookup_class) { instance_double('TestClass') }
  let(:lookup_object) { instance_double('TestLookupObject') }

  before do
    stub_const('Account', Class.new)
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:workspaces_from_cache_by_display_ids).and_return({ 1 => workspace })

    stub_const('ActiveRecord::Base', Class.new)

    mock_class = Class.new do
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

    allow(ActiveRecord::Base).to receive(:const_get).and_return(mock_class)

    stub_const('ItilBusinessRule::InstanceManagement::Constants::LOOKUP_CLASS_MAPPER', { user: 'User', group: 'Group' })

    allow(context).to receive(:transform_status_value).and_return('transformed_status')
    allow(context).to receive(:transform_field_name).and_return('transformed_field')
    allow(context).to receive(:fields_based_on_type).and_return([])
    allow(context).to receive(:add_sandbox_marker).and_return('sandbox_marker')
    allow(context).to receive(:choice_column).and_return('display_id')
    allow(context).to receive(:picklists_configuration_type).and_return(:PicklistConfiguration)
    allow(context).to receive(:should_transform_field?).and_return(true)
    allow(context).to receive(:field_picklists).and_return([])

    allow(field).to receive(:name).and_return('test_field')
    allow(field).to receive(:field_type).and_return('custom_dropdown')
    allow(field).to receive(:picklist_values).and_return([picklist])
    allow(field).to receive(:eql?).with('test_field').and_return(true)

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
      it 'passes the original key to transform_lookup and does not call context.transform_field_name' do
        expect(context).not_to receive(:transform_field_name)
        expect(transformer).to receive(:transform_lookup_value).with(:user, 123).and_return('lookup_marker')

        result = transformer.send(:transform_value_to_api_name, :user, 123, :action, 'ticket')
        expect(result).to eq('lookup_marker')
      end
    end

    context 'when field_name is in LOOKUP_CLASS_MAPPER but also exists as a custom field' do
      it 'prefers custom-field transformation over lookup transformation' do
        field_named_user = double('Field', name: 'user')
        allow(context).to receive(:fields_based_on_type).and_return([field_named_user])

        expect(transformer).to receive(:transform_custom_field_value).with(:user, 123, :action, 'ticket').and_return('custom_marker')
        expect(transformer).not_to receive(:transform_lookup_value)

        result = transformer.send(:transform_value_to_api_name, :user, 123, :action, 'ticket')
        expect(result).to eq('custom_marker')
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
        allow(picklist).to receive(:respond_to?) { |m, *| %w[display_id id value].include?(m.to_s) }
      end

      it 'processes the field value' do
        expect(context).to receive(:choice_column).with(field, :action).and_return('display_id')
        expect(picklist).to receive(:safe_send).with('display_id').and_return('test_value')
        expect(context).to receive(:picklists_configuration_type).with(:custom_field).and_return(:PicklistConfiguration)
        expect(context).to receive(:add_sandbox_marker).with(picklist, :PicklistConfiguration, field: field).and_return('picklist_marker')

        result = transformer.send(:transform_custom_field_value, field_name, field_value, :action, nil)
        expect(result).to eq('picklist_marker')
      end
    end

    context 'when field is custom_multi_select_dropdown type' do
      before do
        allow(context).to receive(:fields_based_on_type).and_return([field])
        allow(context).to receive(:should_transform_field?).with(field).and_return(true)
        allow(context).to receive(:field_picklists).with(field).and_return([picklist])
        allow(picklist).to receive(:respond_to?) { |m, *| %w[display_id id value].include?(m.to_s) }
      end

      it 'processes the field value' do
        expect(context).to receive(:choice_column).with(field, :action).and_return('display_id')
        expect(picklist).to receive(:safe_send).with('display_id').and_return('test_value')
        expect(context).to receive(:picklists_configuration_type).with(:custom_field).and_return(:PicklistConfiguration)
        expect(context).to receive(:add_sandbox_marker).with(picklist, :PicklistConfiguration, field: field).and_return('picklist_marker')

        result = transformer.send(:transform_custom_field_value, field_name, field_value, :action, nil)
        expect(result).to eq('picklist_marker')
      end

      context 'when the stored value is the picklist row id, not display_id' do
        it 'resolves a choice by id (multi-column find_matching_choice)' do
          pick = Object.new
          def pick.respond_to?(meth, include_private = true); meth == :display_id || meth == :id; end
          def pick.display_id; 99; end
          def pick.id; 2; end
          def pick.safe_send(meth)
            return 99 if meth == :display_id
            return 2 if meth == :id

            nil
          end
          allow(context).to receive(:field_picklists).with(field).and_return([pick])
          expect(context).to receive(:choice_column).with(field, :action).and_return(:display_id)
          expect(context).to receive(:picklists_configuration_type).with(:custom_field).and_return(:PicklistConfiguration)
          expect(context).to receive(:add_sandbox_marker).with(pick, :PicklistConfiguration, field: field).and_return('by_id')
          r = described_class.new(context).send(:transform_custom_field_value, :test_field, '2', :action, nil)
          expect(r).to eq('by_id')
        end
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

  describe 'SANDBOX_LOOKUP_FIELD_NAME' do
    it 'maps requester_email to requester_id for lookup resolution' do
      expect(described_class::SANDBOX_LOOKUP_FIELD_NAME[:requester_email]).to eq(:requester_id)
    end
  end

  describe '#find_field_by_name' do
    let(:named_field) { instance_double('Fld', name: 'priority') }

    it 'returns the field from find_field_by_export_name when present' do
      allow(context).to receive(:respond_to?).with(:find_field_by_export_name).and_return(true)
      allow(context).to receive(:find_field_by_export_name).with('exp_col').and_return(named_field)
      allow(context).to receive(:fields_based_on_type).and_return([])

      expect(transformer.send(:find_field_by_name, 'exp_col')).to eq(named_field)
    end

    it 'falls back to fields_based_on_type when export name misses' do
      allow(context).to receive(:respond_to?).with(:find_field_by_export_name).and_return(true)
      allow(context).to receive(:find_field_by_export_name).with('priority').and_return(nil)
      allow(context).to receive(:fields_based_on_type).and_return([named_field])

      expect(transformer.send(:find_field_by_name, 'priority')).to eq(named_field)
    end

    it 'returns nil when export and name list both miss' do
      allow(context).to receive(:respond_to?).with(:find_field_by_export_name).and_return(false)
      allow(context).to receive(:fields_based_on_type).and_return([named_field])

      expect(transformer.send(:find_field_by_name, 'missing')).to be_nil
    end
  end

  describe '#find_matching_choice' do
    let(:fld) { instance_double('Fld') }

    before do
      allow(context).to receive(:choice_column).with(fld, :action).and_return(:display_id)
    end

    it 'returns nil when field_picklists is nil' do
      allow(context).to receive(:field_picklists).with(fld).and_return(nil)

      expect(transformer.send(:find_matching_choice, fld, 'x', :action)).to be_nil
    end

    it 'returns nil when no choice matches any candidate column' do
      pick = double('Pick')
      allow(context).to receive(:field_picklists).with(fld).and_return([pick])
      allow(pick).to receive(:respond_to?).and_return(true)
      allow(pick).to receive(:safe_send).and_return(nil)

      expect(transformer.send(:find_matching_choice, fld, 'nope', :action)).to be_nil
    end

    it 'matches on :id when the primary choice column does not match' do
      choice = Object.new
      def choice.respond_to?(meth, _include_private = false)
        %i[display_id id value].include?(meth)
      end

      def choice.safe_send(meth)
        case meth
        when :display_id then 'shown'
        when :id then '42'
        when :value then nil
        end
      end

      allow(context).to receive(:field_picklists).with(fld).and_return([choice])

      expect(transformer.send(:find_matching_choice, fld, '42', :action)).to eq(choice)
    end

    it 'uses to_a when choices respond to to_a' do
      choice = Object.new
      def choice.respond_to?(meth, _include_private = false)
        %i[display_id id value].include?(meth)
      end

      def choice.safe_send(meth)
        (meth == :value) ? 'token' : nil
      end

      enumerable = Class.new do
        def initialize(row)
          @row = row
        end

        def to_a
          [@row]
        end

        def blank?
          false
        end
      end.new(choice)

      allow(context).to receive(:choice_column).with(fld, :action).and_return(:value)
      allow(context).to receive(:field_picklists).with(fld).and_return(enumerable)

      expect(transformer.send(:find_matching_choice, fld, 'token', :action)).to eq(choice)
    end
  end

  describe '#transform_value_to_api_name requester_email vs custom field' do
    context 'when a custom field named requester_email exists' do
      let(:email_field) { instance_double('Fld', name: 'requester_email', field_type: 'custom_dropdown') }

      before do
        stub_const('ItilBusinessRule::InstanceManagement::Constants::LOOKUP_CLASS_MAPPER', { requester_id: 'User' })
        allow(context).to receive(:fields_based_on_type).and_return([email_field])
        allow(context).to receive(:respond_to?).with(:find_field_by_export_name).and_return(true)
        allow(context).to receive(:find_field_by_export_name).and_return(nil)
        allow(context).to receive(:should_transform_field?).with(email_field).and_return(true)
        allow(context).to receive(:field_picklists).with(email_field).and_return([])
      end

      it 'uses transform_custom_field_value instead of requester_id User lookup' do
        expect(transformer).not_to receive(:transform_lookup_value)

        result = transformer.send(:transform_value_to_api_name, :requester_email, 99, :action, 'change')
        expect(result).to eq(99)
      end
    end
  end
end

RSpec.describe SandboxManagement::ChangeRiskValueTransformer, 'requester_email and find_field_by_export (isolated from before stub strings)' do
  let(:context) { instance_double('BusinessRuleExportBase', add_sandbox_marker: 'M', fields_based_on_type: []) }
  let(:t) { described_class.new(context) }
  let(:u) { double('U') }
  let(:u_cfg) { double('Ucfg', safe_send: 'UserConfiguration') }

  it 'aliases requester_email to requester_id for LOOKUP (numeric id)' do
    expect(User).to receive(:find_by).with(id: 11).and_return(u)
    expect(User).to receive(:new).and_return(u_cfg)
    expect(context).to receive(:add_sandbox_marker).and_return('K')
    expect(t.send(:transform_value_to_api_name, :requester_email, 11, :action, 'change')).to eq('K')
  end

  it 'aliases requester_email to requester_id for LOOKUP (non-id string uses id column like other requester_id values)' do
    expect(User).to receive(:find_by).with(id: 'absent@a.com').and_return(nil)
    expect(t.send(:transform_value_to_api_name, :requester_email, 'absent@a.com', :action, 'change')).to eq('M')
  end

  it 'aliases blank requester_email to requester_id lookup and returns sandbox marker when user is missing' do
    allow(User).to receive(:find_by).with(id: '').and_return(nil)
    expect(t.send(:transform_value_to_api_name, :requester_email, '', :action, 'change')).to eq('M')
    expect(User).to have_received(:find_by).with(id: '')
  end

  it 'resolves a field from find_field_by_export_name (msf column) before name-only match' do
    field_rec = double('fld', name: 'label', field_type: 'custom_multi_select_dropdown')
    ctx2 = Object.new
    ctx2.define_singleton_method(:respond_to?) { |meth, _include_private = true| meth == :find_field_by_export_name }
    ctx2.define_singleton_method(:find_field_by_export_name) { |needle| (needle == 'msf_col_1') ? field_rec : nil }
    ctx2.define_singleton_method(:fields_based_on_type) { [field_rec] }
    ctx2.define_singleton_method(:choice_column) { |_field, _type| :display_id }
    ctx2.define_singleton_method(:picklists_configuration_type) { |_nested| :ChangePicklistConfiguration }
    ctx2.define_singleton_method(:should_transform_field?) { |_field| true }
    ctx2.define_singleton_method(:field_picklists) { |_field| [] }
    ctx2.define_singleton_method(:add_sandbox_marker) { |*_args| 'm' }
    t2 = described_class.new(ctx2)
    expect(t2.send(:transform_value_to_api_name, 'msf_col_1', 1, :action, 'change')).to eq(1)
  end
end
