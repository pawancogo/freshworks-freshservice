# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/instance_management/config_import/actions_resolver"

RSpec.describe ItilBusinessRule::Services::InstanceManagement::ConfigImport::ActionsResolver, type: :unit do
  let(:context) { instance_double('BusinessRuleImportBase') }
  let(:field) { instance_double('TestField', name: 'test_field', id: 1, entity_api_name: 'test_entity') }
  let(:nested_field) { instance_double('TestField', name: 'nested_field', id: 2, entity_api_name: 'nested_entity') }
  let(:picklist) { instance_double('TestPicklist', id: 1, display_id: 'display_1', sub_picklist_values: []) }
  let(:sub_picklist) { instance_double('TestPicklist', id: 2, display_id: 'display_2', sub_picklist_values: []) }
  let(:value_resolver) { instance_double('ItilBusinessRule::Services::InstanceManagement::ConfigImport::ValueResolver') }
  let(:account) { instance_double('TestAccount') }

  before do
    # Stub Account.current
    stub_const('Account', Class.new)
    allow(Account).to receive(:current).and_return(account)
    allow(account).to receive(:category_picklist_values).and_return([picklist])

    # Stub ValueResolver
    stub_const('ItilBusinessRule::Services::InstanceManagement::ConfigImport::ValueResolver', Class.new)
    allow(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ValueResolver).to receive(:new).and_return(value_resolver)
    allow(value_resolver).to receive(:resolve_value).and_return('resolved_value')

    # Setup context stubs
    allow(context).to receive(:module_name).and_return(:ticket)
    allow(context).to receive(:fields_based_on_type).and_return([field, nested_field])
    allow(context).to receive(:fields_based_on_type).with(:ticket).and_return([field, nested_field])
    allow(context).to receive(:fields_based_on_type).with(:incident).and_return([field])
    allow(context).to receive(:transform_field_name?) do |field_name|
      field_name.is_a?(Integer)
    end
    allow(context).to receive(:field_picklists) { |field| field.picklist_values }

    # Stub field methods
    allow(field).to receive(:name).and_return('test_field')
    allow(field).to receive(:id).and_return(1)
    allow(field).to receive(:entity_api_name).and_return('test_entity')
    allow(field).to receive(:safe_send).with(:entity_api_name).and_return('test_entity')
    allow(field).to receive(:category_field?).and_return(false)
    allow(field).to receive(:picklist_values).and_return([picklist])
    allow(field).to receive(:eql?).and_return(false)
    allow(field).to receive(:eql?).with(1).and_return(true)
    allow(field).to receive(:blank?).and_return(false)

    allow(nested_field).to receive(:name).and_return('nested_field')
    allow(nested_field).to receive(:id).and_return(2)
    allow(nested_field).to receive(:entity_api_name).and_return('nested_entity')
    allow(nested_field).to receive(:safe_send).with(:entity_api_name).and_return('nested_entity')
    allow(nested_field).to receive(:category_field?).and_return(false)
    allow(nested_field).to receive(:picklist_values).and_return([sub_picklist])
    allow(nested_field).to receive(:eql?).and_return(false)
    allow(nested_field).to receive(:eql?).with(2).and_return(true)
    allow(nested_field).to receive(:blank?).and_return(false)

    # Stub picklist methods
    allow(picklist).to receive(:id).and_return(1)
    allow(picklist).to receive(:display_id).and_return('display_1')
    allow(picklist).to receive(:sub_picklist_values).and_return([sub_picklist])
    allow(picklist).to receive(:find_by).with(id: 1).and_return(picklist)
    allow(picklist).to receive(:find_by).with(id: 2).and_return(sub_picklist)
    allow(picklist).to receive(:find_by).with(id: 3).and_return(nil)

    allow(sub_picklist).to receive(:id).and_return(2)
    allow(sub_picklist).to receive(:display_id).and_return('display_2')
    allow(sub_picklist).to receive(:sub_picklist_values).and_return([])
    allow(sub_picklist).to receive(:find_by).with(id: 1).and_return(nil)
    allow(sub_picklist).to receive(:find_by).with(id: 2).and_return(sub_picklist)
    allow(sub_picklist).to receive(:find_by).with(id: 3).and_return(nil)

    # Stub for arrays - most arrays should not be blank and should be present
    allow_any_instance_of(Array).to receive(:blank?).and_return(false)
    allow_any_instance_of(Array).to receive(:present?).and_return(true)

    # Stub for nil - most nil values should be blank and not present
    allow(nil).to receive(:blank?).and_return(true)
    allow(nil).to receive(:present?).and_return(false)

    # Stub for String objects
    allow_any_instance_of(String).to receive(:present?).and_return(true)
    allow_any_instance_of(String).to receive(:blank?).and_return(false)
    allow_any_instance_of(String).to receive(:in?).and_return(false)

    # Stub for Hash objects
    allow_any_instance_of(Hash).to receive(:present?).and_return(true)
    allow_any_instance_of(Hash).to receive(:blank?).and_return(false)

    # Stub for Integer objects
    allow_any_instance_of(Integer).to receive(:eql?).and_return(false)

    # Stub for Array objects
    allow_any_instance_of(Array).to receive(:find_by).and_return(nil)
  end

  subject(:resolver) { described_class.new(context) }

  describe '#initialize' do
    it 'sets the context instance variable' do
      expect(resolver.instance_variable_get(:@context)).to eq(context)
    end

    it 'sets the value_resolver_cls instance variable' do
      expect(resolver.instance_variable_get(:@value_resolver_cls)).to eq(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ValueResolver)
    end

    it 'accepts context parameter' do
      expect { described_class.new(context) }.not_to raise_error
    end

    it 'accepts custom value_resolver_cls' do
      custom_cls = Class.new
      resolver_with_custom = described_class.new(context, value_resolver_cls: custom_cls)
      expect(resolver_with_custom.instance_variable_get(:@value_resolver_cls)).to eq(custom_cls)
    end
  end

  describe '#call' do
    let(:action_data) do
      {
        name: ['test_field'],
        nested_levels: ['test_entity'],
        values: ['test_value']
      }
    end

    it 'calls all resolution methods and returns action_data' do
      expect(resolver).to receive(:resolve_action_names).with(action_data).and_return(action_data)
      expect(resolver).to receive(:resolve_nested_field_name).with(action_data).and_return(action_data)
      expect(resolver).to receive(:resolve_action_values).with(action_data).and_return(action_data)

      result = resolver.call(action_data)
      expect(result).to eq(action_data)
    end

    it 'modifies the original action_data hash' do
      action_data.dup
      result = resolver.call(action_data)
      expect(result).to be(action_data) # Same object reference
    end
  end

  describe '#resolve_action_names' do
    context 'when action names are simple strings' do
      let(:action_data) { { name: %w[test_field another_field] } }

      it 'resolves field names using module_name' do
        expect(context).to receive(:module_name).and_return(:ticket)
        expect(resolver).to receive(:fetch_field_name).with('test_field', :ticket).and_return('resolved_test_field')
        expect(resolver).to receive(:fetch_field_name).with('another_field', :ticket).and_return('resolved_another_field')

        result = resolver.send(:resolve_action_names, action_data)
        expect(result[:name]).to eq(%w[resolved_test_field resolved_another_field])
      end
    end

    context 'when action names are hashes with type' do
      let(:action_data) do
        {
          name: [
            { name: 'test_field', type: :incident },
            { name: 'another_field' }
          ]
        }
      end

      it 'resolves field names using specified type or module_name' do
        expect(resolver).to receive(:fetch_field_name).with('test_field', :incident).and_return('resolved_test_field')
        expect(resolver).to receive(:fetch_field_name).with('another_field', :ticket).and_return('resolved_another_field')

        result = resolver.send(:resolve_action_names, action_data)
        expect(result[:name]).to eq(%w[resolved_test_field resolved_another_field])
      end
    end

    it 'returns the modified action_data' do
      action_data = { name: ['test_field'] }
      result = resolver.send(:resolve_action_names, action_data)
      expect(result).to be(action_data)
    end
  end

  describe '#resolve_nested_field_name' do
    context 'when nested_levels is blank' do
      let(:action_data) { { nested_levels: nil } }

      before do
        allow(nil).to receive(:blank?).and_return(true)
      end

      it 'returns action_data unchanged' do
        result = resolver.send(:resolve_nested_field_name, action_data)
        expect(result).to eq(action_data)
      end
    end

    context 'when nested_levels is present' do
      let(:action_data) { { nested_levels: %w[test_entity nested_entity] } }

      it 'resolves nested field names' do
        result = resolver.send(:resolve_nested_field_name, action_data)
        expect(result[:nested_levels]).to eq(%w[test_field nested_field])
      end

      it 'filters fields based on entity_api_name' do
        expect(context).to receive(:fields_based_on_type).and_return([field, nested_field])
        expect(field).to receive(:safe_send).with(:entity_api_name).and_return('test_entity')
        expect(nested_field).to receive(:safe_send).with(:entity_api_name).and_return('nested_entity')

        result = resolver.send(:resolve_nested_field_name, action_data)
        expect(result[:nested_levels]).to eq(%w[test_field nested_field])
      end

      it 'returns action_data unchanged when no matching fields found' do
        action_data = { nested_levels: ['non_matching_entity'] }
        empty_array = double('empty_array')
        allow(context).to receive(:fields_based_on_type).and_return(empty_array)
        allow(empty_array).to receive(:select).and_return(empty_array)
        allow(empty_array).to receive(:collect).and_return(empty_array)
        allow(empty_array).to receive(:blank?).and_return(true)
        result = resolver.send(:resolve_nested_field_name, action_data)
        expect(result).to eq(action_data)
      end
    end

    context 'when no matching fields are found' do
      let(:action_data) { { nested_levels: ['unknown_entity'] } }

      before do
        allow(context).to receive(:fields_based_on_type).and_return([field])
        allow(field).to receive(:safe_send).with(:entity_api_name).and_return('test_entity')
        allow([]).to receive(:blank?).and_return(true)
      end

      it 'returns action_data unchanged' do
        result = resolver.send(:resolve_nested_field_name, action_data)
        expect(result).to eq(action_data)
      end
    end
  end

  describe '#resolve_action_values' do
    context 'when values is blank' do
      let(:action_data) { { values: nil } }

      before do
        allow(nil).to receive(:blank?).and_return(true)
      end

      it 'returns action_data unchanged' do
        result = resolver.send(:resolve_action_values, action_data)
        expect(result).to eq(action_data)
      end
    end

    context 'when values is an array of simple values' do
      let(:action_data) do
        {
          values: %w[value1 value2],
          data_source: 'test_field'
        }
      end

      it 'resolves values using ValueResolver' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ValueResolver).to receive(:new).with(context).once.and_return(value_resolver)
        expect(value_resolver).to receive(:resolve_value).with(:test_field, %w[value1 value2]).and_return('resolved_values')

        result = resolver.send(:resolve_action_values, action_data)
        expect(result[:values]).to eq('resolved_values')
      end

      it 'reuses the same value_resolver instance across multiple calls' do
        action_data1 = { values: %w[value1 value2], data_source: 'test_field' }
        action_data2 = { values: %w[value3 value4], data_source: 'test_field' }

        allow(action_data1[:values]).to receive(:blank?).and_return(false)
        allow(action_data2[:values]).to receive(:blank?).and_return(false)

        # ValueResolver should only be instantiated once, but resolve_value called twice
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ValueResolver).to receive(:new).with(context).once.and_return(value_resolver)
        expect(value_resolver).to receive(:resolve_value).with(:test_field, %w[value1 value2]).and_return('resolved_values_1')
        expect(value_resolver).to receive(:resolve_value).with(:test_field, %w[value3 value4]).and_return('resolved_values_2')

        resolver.send(:resolve_action_values, action_data1)
        resolver.send(:resolve_action_values, action_data2)

        expect(action_data1[:values]).to eq('resolved_values_1')
        expect(action_data2[:values]).to eq('resolved_values_2')
      end

      it 'uses name[0] as field_name when data_source is not present' do
        action_data[:data_source] = nil
        action_data[:name] = ['field_name']

        expect(value_resolver).to receive(:resolve_value).with(:field_name, %w[value1 value2]).and_return('resolved_values')

        result = resolver.send(:resolve_action_values, action_data)
        expect(result[:values]).to eq('resolved_values')
      end
    end

    context 'when values is an array of hashes' do
      let(:action_data) do
        {
          values: [{ display_id: 1, nested_options: [] }],
          name: ['test_field']
        }
      end

      it 'calls resolve_nested_action_values' do
        expect(resolver).to receive(:resolve_nested_action_values).with(action_data).and_return(action_data)

        result = resolver.send(:resolve_action_values, action_data)
        expect(result).to eq(action_data)
      end
    end
  end

  describe '#resolve_nested_action_values' do
    let(:action_data) do
      {
        name: ['test_field'],
        values: [{ display_id: 1, nested_options: [] }]
      }
    end

    context 'when field is found' do
      it 'resolves nested options using field picklists' do
        expect(context).to receive(:fields_based_on_type).and_return([field])
        expect(field).to receive(:name).and_return('test_field')
        expect(field).to receive(:category_field?).and_return(false)
        expect(field).to receive(:picklist_values).and_return([picklist])
        expect(resolver).to receive(:resolve_nested_options).with(action_data[:values], [picklist]).and_return('resolved_options')

        result = resolver.send(:resolve_nested_action_values, action_data)
        expect(result).to eq(action_data)
      end

      it 'uses category_picklist_values when field is category_field' do
        allow(field).to receive(:category_field?).and_return(true)
        expect(account).to receive(:category_picklist_values).and_return([picklist])
        expect(resolver).to receive(:resolve_nested_options).with(action_data[:values], [picklist]).and_return('resolved_options')

        result = resolver.send(:resolve_nested_action_values, action_data)
        expect(result[:values]).to eq('resolved_options')
      end
    end

    context 'when field is not found' do
      before do
        allow(context).to receive(:fields_based_on_type).and_return([])
        allow(nil).to receive(:blank?).and_return(true)
      end

      it 'returns action_data unchanged' do
        result = resolver.send(:resolve_nested_action_values, action_data)
        expect(result).to eq(action_data)
      end
    end
  end

  describe '#resolve_nested_options' do
    let(:nested_choices) do
      [
        { display_id: 1, nested_options: [{ display_id: 2, nested_options: [] }] },
        { display_id: 3, nested_options: [] }
      ]
    end

    context 'when level is 3 or less' do
      it 'resolves nested options recursively' do
        # Mock the find_by method on the picklists array
        picklists_array = [picklist]
        sub_picklists_array = [sub_picklist]

        allow(picklists_array).to receive(:find_by).with(id: 1).and_return(picklist)
        allow(picklists_array).to receive(:find_by).with(id: 3).and_return(nil)
        allow(picklist).to receive(:display_id).and_return('display_1')
        allow(picklist).to receive(:sub_picklist_values).and_return(sub_picklists_array)
        allow(picklist).to receive(:blank?).and_return(false)
        allow(sub_picklists_array).to receive(:find_by).with(id: 2).and_return(sub_picklist)
        allow(sub_picklist).to receive(:display_id).and_return('display_2')
        allow(sub_picklist).to receive(:sub_picklist_values).and_return([])
        allow(sub_picklist).to receive(:blank?).and_return(false)

        result = resolver.send(:resolve_nested_options, nested_choices, picklists_array, 1)

        expect(result[0][:display_id]).to eq('display_1') # Transformed value
        expect(result[0][:nested_options][0][:display_id]).to eq('display_2') # Transformed value
        expect(result[1][:display_id]).to eq(3) # Unchanged when picklist not found
      end
    end

    context 'when level is greater than 3' do
      it 'returns nested_choices unchanged' do
        result = resolver.send(:resolve_nested_options, nested_choices, [picklist], 4)
        expect(result).to eq(nested_choices)
      end
    end

    context 'when picklist is not found' do
      it 'skips the nested_choice' do
        allow(picklist).to receive(:find_by).with(id: 1).and_return(nil)
        allow(picklist).to receive(:find_by).with(id: 3).and_return(nil)

        result = resolver.send(:resolve_nested_options, nested_choices, [picklist], 1)
        expect(result[0][:display_id]).to eq(1) # Unchanged
        expect(result[1][:display_id]).to eq(3) # Unchanged
      end
    end

    context 'when nested_options is blank' do
      let(:nested_choices) do
        [
          { display_id: 1, nested_options: nil }
        ]
      end

      before do
        allow(nil).to receive(:present?).and_return(false)
      end

      it 'does not process nested_options' do
        picklists_array = [picklist]
        allow(picklists_array).to receive(:find_by).with(id: 1).and_return(picklist)
        allow(picklist).to receive(:display_id).and_return('display_1')
        allow(picklist).to receive(:sub_picklist_values).and_return([])
        allow(picklist).to receive(:blank?).and_return(false)

        result = resolver.send(:resolve_nested_options, nested_choices, picklists_array, 1)
        expect(result[0][:display_id]).to eq('display_1') # Transformed value
      end
    end
  end

  describe '#fetch_field_name' do
    context 'when field_name is an integer' do
      it 'finds field by ID and returns field name' do
        expect(resolver).to receive(:find_field_by_id).with(1, :ticket).and_return(field)
        expect(field).to receive(:blank?).and_return(false)
        expect(field).to receive(:name).and_return('test_field')

        result = resolver.send(:fetch_field_name, 1, :ticket)
        expect(result).to eq('test_field')
      end

      it 'returns field_name when field is not found' do
        expect(resolver).to receive(:find_field_by_id).with(999, :ticket).and_return(nil)
        allow(nil).to receive(:blank?).and_return(true)

        result = resolver.send(:fetch_field_name, 999, :ticket)
        expect(result).to eq(999)
      end
    end

    context 'when field_name is not an integer' do
      it 'returns field_name unchanged' do
        result = resolver.send(:fetch_field_name, 'test_field', :ticket)
        expect(result).to eq('test_field')
      end
    end

    context 'with default field_type' do
      it 'uses :ticket as default field_type' do
        expect(resolver).to receive(:find_field_by_id).with(1, :ticket).and_return(field)
        allow(field).to receive(:blank?).and_return(false)
        allow(field).to receive(:name).and_return('test_field')

        result = resolver.send(:fetch_field_name, 1)
        expect(result).to eq('test_field')
      end
    end
  end

  describe '#find_field_by_id' do
    it 'finds field by ID in fields_based_on_type' do
      expect(context).to receive(:fields_based_on_type).with(:ticket).and_return([field, nested_field])
      allow(field).to receive(:id).and_return(1)
      allow(nested_field).to receive(:id).and_return(2)

      result = resolver.send(:find_field_by_id, 1, :ticket)
      expect(result).to eq(field)
    end

    it 'returns nil when field is not found' do
      expect(context).to receive(:fields_based_on_type).with(:ticket).and_return([field])
      allow(field).to receive(:id).and_return(1)

      result = resolver.send(:find_field_by_id, 999, :ticket)
      expect(result).to be_nil
    end

    it 'uses :ticket as default field_type' do
      expect(context).to receive(:fields_based_on_type).with(:ticket).and_return([field])
      allow(field).to receive(:id).and_return(1)

      result = resolver.send(:find_field_by_id, 1)
      expect(result).to eq(field)
    end
  end

  describe 'edge cases and error handling' do
    it 'handles empty action_data' do
      action_data = { name: [] }
      result = resolver.call(action_data)
      expect(result).to eq(action_data)
    end

    it 'handles action_data with only name' do
      action_data = { name: ['test_field'] }
      result = resolver.call(action_data)
      expect(result).to have_key(:name)
    end

    it 'handles action_data with only nested_levels' do
      action_data = { name: [], nested_levels: ['test_entity'] }
      result = resolver.call(action_data)
      expect(result).to have_key(:nested_levels)
    end

    it 'handles action_data with only values' do
      action_data = { name: ['test_field'], values: ['test_value'] }
      result = resolver.call(action_data)
      expect(result).to have_key(:values)
    end

    it 'handles nil context gracefully' do
      expect { described_class.new(nil) }.not_to raise_error
    end

    it 'handles complex nested structures' do
      action_data = {
        name: [{ name: 'test_field', type: :incident }],
        nested_levels: ['test_entity'],
        values: [{ display_id: 1, nested_options: [{ display_id: 2, nested_options: [] }] }]
      }

      # Stub the in? method for the specific test using a different approach
      allow_any_instance_of(String).to receive(:in?).with(['test_entity']).and_return(true)

      result = resolver.call(action_data)
      expect(result).to be_a(Hash)
    end
  end
end
