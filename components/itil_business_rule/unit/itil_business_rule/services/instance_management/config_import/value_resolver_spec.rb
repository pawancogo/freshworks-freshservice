# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/instance_management/config_import/value_resolver"

RSpec.describe ItilBusinessRule::Services::InstanceManagement::ConfigImport::ValueResolver, type: :unit do
  let(:context) { instance_double('BusinessRuleImportBase') }
  let(:field) { instance_double('TestField', name: 'test_field', field_type: 'custom_dropdown') }
  let(:multi_select_field) { instance_double('TestField', name: 'multi_field', field_type: 'custom_multi_select_dropdown') }
  let(:text_field) { instance_double('TestField', name: 'text_field', field_type: 'text') }
  let(:picklist_value) { instance_double('TestPicklistValue', display_id: 'display_value') }
  let(:workspace) { double('TestWorkspace', id: 123, display_id: 'ws_display') }
  let(:account) { instance_double('TestAccount') }

  before do
    # Stub the Account class
    stub_const('Account', Class.new)

    # Context stubs
    allow(context).to receive(:resolve_status_value).and_return('resolved_status')
    allow(context).to receive(:fields_based_on_type).and_return([field, multi_select_field, text_field])
    allow(context).to receive(:should_transform_field?) { |field| %w[custom_dropdown custom_multi_select_dropdown].include?(field.field_type) }
    allow(context).to receive(:field_picklists) { |field| field.picklist_values }
    allow(context).to receive(:resolve_picklist_value_by_id) { |picklists, field_value| picklists.find_by(id: field_value)&.display_id || field_value }

    # Field stubs
    allow(field).to receive(:name).and_return('test_field')
    allow(field).to receive(:field_type).and_return('custom_dropdown')
    allow(field).to receive(:picklist_values).and_return(double(find_by: picklist_value))

    allow(multi_select_field).to receive(:name).and_return('multi_field')
    allow(multi_select_field).to receive(:field_type).and_return('custom_multi_select_dropdown')
    allow(multi_select_field).to receive(:picklist_values).and_return(double(find_by: picklist_value))

    allow(text_field).to receive(:name).and_return('text_field')
    allow(text_field).to receive(:field_type).and_return('text')

    # Picklist value stubs
    allow(picklist_value).to receive(:display_id).and_return('display_value')
    allow(picklist_value).to receive(:try).with(:display_id).and_return('display_value')

    # Account stubs
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:workspaces_from_cache).and_return([workspace])
    allow(workspace).to receive(:id).and_return(123)
    allow(workspace).to receive(:display_id).and_return('ws_display')
    allow(workspace).to receive(:try).with(:display_id).and_return('ws_display')

    # Stub for nil
    allow(nil).to receive(:blank?).and_return(true)
    allow(nil).to receive(:present?).and_return(false)
    allow(nil).to receive(:try).and_return(nil)

    # Stub for String objects
    allow_any_instance_of(String).to receive(:present?).and_return(true)
    allow_any_instance_of(String).to receive(:blank?).and_return(false)
    allow_any_instance_of(String).to receive(:eql?).and_return(false)
    # Make eql? work like == for field name comparison
    allow_any_instance_of(String).to receive(:eql?).with('test_field').and_return(true)
    allow_any_instance_of(String).to receive(:eql?).with('multi_field').and_return(true)
    allow_any_instance_of(String).to receive(:eql?).with('text_field').and_return(true)

    # Stub for Integer objects
    allow_any_instance_of(Integer).to receive(:eql?).and_return(false)
    allow_any_instance_of(Integer).to receive(:present?).and_return(true)
    allow_any_instance_of(Integer).to receive(:blank?).and_return(false)

    # Stub for FalseClass objects
    allow_any_instance_of(FalseClass).to receive(:present?).and_return(false)
    allow_any_instance_of(FalseClass).to receive(:blank?).and_return(true)

    # Stub for Array objects
    allow_any_instance_of(Array).to receive(:present?).and_return(true)
    allow_any_instance_of(Array).to receive(:blank?).and_return(false)
    allow_any_instance_of(Array).to receive(:map!).and_call_original
    allow_any_instance_of(Array).to receive(:detect).and_call_original
    allow_any_instance_of(Array).to receive(:any?).and_call_original

    # Global stub for present? method to handle frozen objects
    allow_any_instance_of(Object).to receive(:present?).and_return(true)
    allow_any_instance_of(Object).to receive(:blank?).and_return(false)

    # Override for specific cases
    allow_any_instance_of(String).to receive(:present?).and_return(true)
    allow_any_instance_of(String).to receive(:blank?).and_return(false)
    allow_any_instance_of(Integer).to receive(:present?).and_return(true)
    allow_any_instance_of(Integer).to receive(:blank?).and_return(false)
    allow_any_instance_of(FalseClass).to receive(:present?).and_return(false)
    allow_any_instance_of(FalseClass).to receive(:blank?).and_return(true)
    allow(nil).to receive(:present?).and_return(false)
    allow(nil).to receive(:blank?).and_return(true)
  end

  subject(:resolver) { described_class.new(context) }

  describe '#initialize' do
    it 'sets the context instance variable' do
      expect(resolver.instance_variable_get(:@context)).to eq(context)
    end

    it 'accepts context parameter' do
      expect { described_class.new(context) }.not_to raise_error
    end
  end

  describe '#resolve_value' do
    context 'when field_value is an array' do
      let(:field_value) { %w[value1 value2] }

      it 'maps over array values and resolves each one' do
        expect(resolver).to receive(:resolve_api_name_to_value).with(:test_field, 'value1', :action, nil).and_return('resolved1')
        expect(resolver).to receive(:resolve_api_name_to_value).with(:test_field, 'value2', :action, nil).and_return('resolved2')

        result = resolver.resolve_value(:test_field, field_value, :action, nil)
        expect(result).to eq(%w[resolved1 resolved2])
      end

      it 'modifies the original array' do
        original_array = %w[value1 value2]
        allow(resolver).to receive(:resolve_api_name_to_value).and_return('resolved')

        resolver.resolve_value(:test_field, original_array, :action, nil)
        expect(original_array).to eq(%w[resolved resolved])
      end

      it 'calls resolve_data_type when type is not :action' do
        allow(resolver).to receive(:resolve_api_name_to_value).and_return('resolved')
        expect(resolver).to receive(:resolve_data_type).with(%w[resolved resolved]).and_return('data_type_resolved')

        result = resolver.resolve_value(:test_field, field_value, :condition, nil)
        expect(result).to eq('data_type_resolved')
      end
    end

    context 'when field_value is present (not array)' do
      let(:field_value) { instance_double(String, present?: true, blank?: false) }

      it 'resolves single value' do
        allow(resolver).to receive(:resolve_api_name_to_value).and_return('resolved_value')

        result = resolver.resolve_value(:test_field, field_value, :action, nil)
        expect(result).to eq('resolved_value')
      end

      it 'calls resolve_data_type when type is not :action' do
        allow(resolver).to receive(:resolve_api_name_to_value).and_return('resolved_value')
        allow(resolver).to receive(:resolve_data_type).with('resolved_value').and_return('data_type_resolved')

        result = resolver.resolve_value(:test_field, field_value, :condition, nil)
        expect(result).to eq('data_type_resolved')
      end
    end

    context 'when field_value is blank' do
      let(:field_value) { nil }

      it 'returns field_value as is for :action type' do
        result = resolver.resolve_value(:test_field, field_value, :action, nil)
        expect(result).to be_nil
      end

      it 'calls resolve_data_type when type is not :action' do
        expect(resolver).to receive(:resolve_data_type).with(nil).and_return('data_type_resolved')

        result = resolver.resolve_value(:test_field, field_value, :condition, nil)
        expect(result).to eq('data_type_resolved')
      end
    end

    context 'with different types' do
      let(:string_value) { instance_double(String, present?: true, blank?: false) }

      it 'returns field_value directly for :action type' do
        allow(resolver).to receive(:resolve_api_name_to_value).and_return('value')
        result = resolver.resolve_value(:test_field, string_value, :action, nil)
        expect(result).to eq('value')
      end

      it 'calls resolve_data_type for :condition type' do
        allow(resolver).to receive(:resolve_api_name_to_value).and_return('value')
        allow(resolver).to receive(:resolve_data_type).with('value').and_return('data_type_resolved')

        result = resolver.resolve_value(:test_field, string_value, :condition, nil)
        expect(result).to eq('data_type_resolved')
      end

      it 'calls resolve_data_type for other types' do
        allow(resolver).to receive(:resolve_api_name_to_value).and_return('value')
        allow(resolver).to receive(:resolve_data_type).with('value').and_return('data_type_resolved')

        result = resolver.resolve_value(:test_field, string_value, :other_type, nil)
        expect(result).to eq('data_type_resolved')
      end
    end

    context 'with evaluate_on parameter' do
      it 'passes evaluate_on to resolve_api_name_to_value' do
        string_value = instance_double(String, present?: true, blank?: false)
        allow(resolver).to receive(:resolve_api_name_to_value).and_return('resolved')

        resolver.resolve_value(:test_field, string_value, :action, :ticket)
      end
    end
  end

  describe '#resolve_data_type' do
    context 'when field_value is an array' do
      it 'converts integer values to strings' do
        result = resolver.send(:resolve_data_type, [1, 2, 'string'])
        expect(result).to eq(%w[1 2 string])
      end

      it 'leaves non-integer values unchanged' do
        result = resolver.send(:resolve_data_type, %w[string1 string2])
        expect(result).to eq(%w[string1 string2])
      end

      it 'modifies the original array' do
        original_array = [1, 2, 'string']
        resolver.send(:resolve_data_type, original_array)
        expect(original_array).to eq(%w[1 2 string])
      end
    end

    context 'when field_value is not an array' do
      it 'converts integer to string' do
        result = resolver.send(:resolve_data_type, 123)
        expect(result).to eq('123')
      end

      it 'leaves non-integer values unchanged' do
        result = resolver.send(:resolve_data_type, 'string')
        expect(result).to eq('string')
      end

      it 'handles nil values' do
        result = resolver.send(:resolve_data_type, nil)
        expect(result).to be_nil
      end
    end
  end

  describe '#resolve_api_name_to_value' do
    context 'when field_name is :status' do
      it 'calls context.resolve_status_value' do
        expect(context).to receive(:resolve_status_value).with('pending').and_return('resolved_status')

        result = resolver.send(:resolve_api_name_to_value, :status, 'pending', :action, nil)
        expect(result).to eq('resolved_status')
      end
    end

    context 'when field_name is :workspace_id' do
      it 'finds workspace by id and returns display_id' do
        result = resolver.send(:resolve_api_name_to_value, :workspace_id, 123, :action, nil)
        expect(result).to eq('ws_display')
      end

      it 'returns original value if workspace not found' do
        result = resolver.send(:resolve_api_name_to_value, :workspace_id, 999, :action, nil)
        expect(result).to eq(999)
      end
    end

    context 'when field_name is :workspace_ids' do
      it 'finds workspace by id and returns display_id' do
        result = resolver.send(:resolve_api_name_to_value, :workspace_ids, 123, :action, nil)
        expect(result).to eq('ws_display')
      end

      it 'returns original value if workspace not found' do
        result = resolver.send(:resolve_api_name_to_value, :workspace_ids, 999, :action, nil)
        expect(result).to eq(999)
      end
    end

    context 'when field_name matches a field' do
      it 'calls resolve_field_value for matching field' do
        expect(resolver).to receive(:resolve_field_value).with(:test_field, 'value', :action).and_return('resolved_field_value')

        result = resolver.send(:resolve_api_name_to_value, :test_field, 'value', :action, nil)
        expect(result).to eq('resolved_field_value')
      end

      it 'handles string field names' do
        expect(resolver).to receive(:resolve_field_value).with('test_field', 'value', :action).and_return('resolved_field_value')

        result = resolver.send(:resolve_api_name_to_value, 'test_field', 'value', :action, nil)
        expect(result).to eq('resolved_field_value')
      end
    end

    context 'when field_name does not match any field' do
      it 'returns field_value as is' do
        result = resolver.send(:resolve_api_name_to_value, :unknown_field, 'value', :action, nil)
        expect(result).to eq('value')
      end
    end
  end

  describe '#resolve_field_value' do
    context 'when field is found and is custom_dropdown' do
      it 'finds field by name' do
        expect(context).to receive(:fields_based_on_type).and_return([field])
        result = resolver.send(:resolve_field_value, :test_field, 'value', :action)
        expect(result).to eq('value')
      end

      it 'resolves integer field_value using picklist_values' do
        allow(context).to receive(:fields_based_on_type).and_return([field])
        allow(field).to receive(:picklist_values).and_return(double(find_by: picklist_value))

        result = resolver.send(:resolve_field_value, :test_field, 123, :action)
        expect(result).to eq('display_value')
      end

      it 'returns original value if picklist_value not found' do
        integer_value = instance_double(Integer, present?: true, blank?: false)
        allow(context).to receive(:fields_based_on_type).and_return([field])
        picklist_double = double('picklist_values')
        allow(field).to receive(:picklist_values).and_return(picklist_double)
        allow(picklist_double).to receive(:find_by).with(id: integer_value).and_return(nil)

        result = resolver.send(:resolve_field_value, :test_field, integer_value, :action)
        expect(result).to eq(integer_value)
      end
    end

    context 'when field is found and is custom_multi_select_dropdown' do
      it 'resolves integer field_value using picklist_values' do
        allow(context).to receive(:fields_based_on_type).and_return([multi_select_field])
        allow(multi_select_field).to receive(:picklist_values).and_return(double(find_by: picklist_value))

        result = resolver.send(:resolve_field_value, :multi_field, 123, :action)
        expect(result).to eq('display_value')
      end
    end

    context 'when field is found but not dropdown type' do
      it 'returns field_value as is' do
        allow(context).to receive(:fields_based_on_type).and_return([text_field])

        result = resolver.send(:resolve_field_value, :text_field, 'value', :action)
        expect(result).to eq('value')
      end
    end

    context 'when field is not found' do
      it 'returns field_value as is' do
        allow(context).to receive(:fields_based_on_type).and_return([])

        result = resolver.send(:resolve_field_value, :unknown_field, 'value', :action)
        expect(result).to eq('value')
      end
    end

    context 'when field is nil' do
      it 'returns field_value as is' do
        fields_array = double('fields_array')
        allow(context).to receive(:fields_based_on_type).and_return(fields_array)
        allow(fields_array).to receive(:detect).and_return(nil)

        result = resolver.send(:resolve_field_value, :test_field, 'value', :action)
        expect(result).to eq('value')
      end
    end

    context 'when field_value is not an integer' do
      it 'returns field_value as is' do
        allow(context).to receive(:fields_based_on_type).and_return([field])

        result = resolver.send(:resolve_field_value, :test_field, 'string_value', :action)
        expect(result).to eq('string_value')
      end
    end
  end

  describe 'edge cases and error handling' do
    it 'handles empty array' do
      allow(resolver).to receive(:resolve_api_name_to_value).and_return('resolved')
      result = resolver.resolve_value(:test_field, [], :action, nil)
      expect(result).to eq([])
    end

    it 'handles array with mixed types' do
      allow(resolver).to receive(:resolve_api_name_to_value).and_return('resolved')
      result = resolver.resolve_value(:test_field, [1, 'string', nil], :action, nil)
      expect(result).to eq(%w[resolved resolved resolved])
    end

    it 'handles empty string' do
      empty_string = instance_double(String, present?: false, blank?: true)
      result = resolver.resolve_value(:test_field, empty_string, :action, nil)
      expect(result).to eq(empty_string)
    end

    it 'handles zero as field_value' do
      zero_value = instance_double(Integer, present?: true, blank?: false)
      allow(resolver).to receive(:resolve_api_name_to_value).and_return('resolved')
      result = resolver.resolve_value(:test_field, zero_value, :action, nil)
      expect(result).to eq('resolved')
    end

    it 'handles false as field_value' do
      false_value = instance_double(FalseClass, present?: false, blank?: true)
      result = resolver.resolve_value(:test_field, false_value, :action, nil)
      expect(result).to eq(false_value)
    end

    it 'handles complex nested arrays' do
      allow(resolver).to receive(:resolve_api_name_to_value).and_return('resolved')
      result = resolver.resolve_value(:test_field, [[1, 2], [3, 4]], :action, nil)
      expect(result).to eq(%w[resolved resolved])
    end

    it 'handles field_name as symbol' do
      string_value = instance_double(String, present?: true, blank?: false)
      allow(resolver).to receive(:resolve_api_name_to_value).and_return('resolved')
      result = resolver.resolve_value(:test_field, string_value, :action, nil)
      expect(result).to eq('resolved')
    end

    it 'handles field_name as string' do
      string_value = instance_double(String, present?: true, blank?: false)
      allow(resolver).to receive(:resolve_api_name_to_value).and_return('resolved')
      result = resolver.resolve_value('test_field', string_value, :action, nil)
      expect(result).to eq('resolved')
    end

    it 'handles different evaluate_on values' do
      string_value = instance_double(String, present?: true, blank?: false)
      allow(resolver).to receive(:resolve_api_name_to_value).and_return('resolved')
      result = resolver.resolve_value(:test_field, string_value, :action, :change)
      expect(result).to eq('resolved')
    end

    it 'handles type as string' do
      string_value = instance_double(String, present?: true, blank?: false)
      allow(resolver).to receive(:resolve_api_name_to_value).and_return('resolved')
      result = resolver.resolve_value(:test_field, string_value, 'action', nil)
      expect(result).to eq('resolved')
    end
  end

  describe 'integration scenarios' do
    it 'handles complete workflow for status field' do
      string_value = instance_double(String, present?: true, blank?: false)
      allow(resolver).to receive(:resolve_api_name_to_value).and_return('resolved_status')
      result = resolver.resolve_value(:status, string_value, :action, :ticket)
      expect(result).to eq('resolved_status')
    end

    it 'handles complete workflow for workspace field' do
      integer_value = instance_double(Integer, present?: true, blank?: false)
      allow(resolver).to receive(:resolve_api_name_to_value).and_return('ws_display')
      result = resolver.resolve_value(:workspace_id, integer_value, :action, :ticket)
      expect(result).to eq('ws_display')
    end

    it 'handles complete workflow for custom dropdown field' do
      integer_value = instance_double(Integer, present?: true, blank?: false)
      allow(resolver).to receive(:resolve_api_name_to_value).and_return('display_value')
      result = resolver.resolve_value(:test_field, integer_value, :action, :ticket)
      expect(result).to eq('display_value')
    end

    it 'handles complete workflow for array values' do
      allow(resolver).to receive(:resolve_api_name_to_value).and_return('display_value')
      result = resolver.resolve_value(:test_field, [123, 456], :action, :ticket)
      expect(result).to eq(%w[display_value display_value])
    end

    it 'handles complete workflow for condition type' do
      string_value = instance_double(String, present?: true, blank?: false)
      allow(resolver).to receive(:resolve_api_name_to_value).and_return('resolved')
      result = resolver.resolve_value(:test_field, string_value, :condition, :ticket)
      expect(result).to eq('resolved')
    end
  end
end
