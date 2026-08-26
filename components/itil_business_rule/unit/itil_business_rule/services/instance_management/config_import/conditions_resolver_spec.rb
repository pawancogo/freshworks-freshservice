# frozen_string_literal: true

require "#{ROOT}/components/itil_business_rule/lib/itil_business_rule/services/instance_management/config_import/conditions_resolver"

RSpec.describe ItilBusinessRule::Services::InstanceManagement::ConfigImport::ConditionsResolver, type: :unit do
  let(:context) { instance_double('BusinessRuleImportBase') }
  let(:field) { instance_double('TestField', name: 'test_field', id: 1) }
  let(:ticket_field) { instance_double('TestField', name: 'ticket_field', id: 2) }
  let(:value_resolver) { instance_double('ValueResolver') }

  before do
    # Mock the ValueResolver class that is used internally
    stub_const('ItilBusinessRule::Services::InstanceManagement::ConfigImport::ValueResolver', Class.new)

    allow(context).to receive(:transform_field_name?).and_return(true)
    allow(context).to receive(:fields_based_on_type).with(:ticket).and_return([field, ticket_field])
    allow(context).to receive(:fields_based_on_type).with(:change).and_return([field])
    allow(context).to receive(:fields_based_on_type).with(:problem).and_return([ticket_field])

    allow(field).to receive(:id).and_return(1)
    allow(field).to receive(:name).and_return('test_field')
    allow(field).to receive(:present?).and_return(true)
    allow(field).to receive(:blank?).and_return(false)
    allow(field).to receive(:eql?).and_return(false)
    allow(field).to receive(:eql?).with(1).and_return(true)
    allow(field).to receive(:eql?).with(2).and_return(false)

    allow(ticket_field).to receive(:id).and_return(2)
    allow(ticket_field).to receive(:name).and_return('ticket_field')
    allow(ticket_field).to receive(:present?).and_return(true)
    allow(ticket_field).to receive(:blank?).and_return(false)
    allow(ticket_field).to receive(:eql?).and_return(false)
    allow(ticket_field).to receive(:eql?).with(1).and_return(false)
    allow(ticket_field).to receive(:eql?).with(2).and_return(true)

    allow(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ValueResolver).to receive(:new).with(context).and_return(value_resolver)
    allow(value_resolver).to receive(:resolve_value).and_return('resolved_value')

    # Stub for nil
    allow(nil).to receive(:blank?).and_return(true)
    allow(nil).to receive(:present?).and_return(false)
    allow(nil).to receive(:to_sym).and_return(nil)

    # Stub for String objects
    allow_any_instance_of(String).to receive(:present?).and_return(true)
    allow_any_instance_of(String).to receive(:blank?).and_return(false)

    # Stub for Integer objects
    allow_any_instance_of(Integer).to receive(:eql?).and_return(false)

    # Stub for Array objects
    allow_any_instance_of(Array).to receive(:detect).and_call_original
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

  describe '#call' do
    let(:condition) do
      {
        name: 'test_field',
        value: instance_double(String, present?: true, blank?: false),
        evaluate_on: 'ticket',
        data_source: 'test_source',
        placeholder: false
      }
    end

    it 'calls resolve_custom_field_name and resolve_custom_field_value' do
      expect(resolver).to receive(:resolve_custom_field_name).with(condition).and_call_original
      expect(resolver).to receive(:resolve_custom_field_value).with(condition).and_call_original

      resolver.call(condition)
    end

    it 'returns the modified condition' do
      result = resolver.call(condition)
      expect(result).to be(condition)
    end

    it 'modifies the original condition hash' do
      original_condition = condition.dup
      resolver.call(condition)
      expect(condition).not_to eq(original_condition)
    end
  end

  describe '#resolve_custom_field_name' do
    context 'when name is an integer' do
      let(:condition_data) { { name: 1, evaluate_on: 'ticket' } }

      it 'finds field by id and updates name' do
        fields_array = [field]
        allow(field).to receive(:eql?).with(1).and_return(true)
        allow(context).to receive(:fields_based_on_type).with(:ticket).and_return(fields_array)
        allow(fields_array).to receive(:detect).and_call_original

        result = resolver.send(:resolve_custom_field_name, condition_data)
        expect(result[:name]).to eq('test_field')
      end

      it 'does not update name if field is not found' do
        allow(context).to receive(:fields_based_on_type).with(:ticket).and_return([])

        result = resolver.send(:resolve_custom_field_name, condition_data)
        expect(result[:name]).to eq(1)
      end

      it 'handles different field types' do
        condition_data[:evaluate_on] = 'change'
        fields_array = [field]
        allow(context).to receive(:fields_based_on_type).with(:change).and_return(fields_array)
        allow(fields_array).to receive(:detect).and_call_original

        result = resolver.send(:resolve_custom_field_name, condition_data)
        expect(result[:name]).to eq('test_field')
      end
    end

    context 'when name is not an integer' do
      let(:condition_data) { { name: 'test_field', evaluate_on: 'ticket' } }

      it 'does not call find_field_by_id' do
        allow(context).to receive(:transform_field_name?).with('test_field').and_return(false)
        expect(resolver).not_to receive(:find_field_by_id)
        resolver.send(:resolve_custom_field_name, condition_data)
      end
    end

    context 'when field is present' do
      it 'updates name with field.name' do
        condition_data = { name: 1, evaluate_on: 'ticket' }
        fields_array = [field]
        allow(context).to receive(:fields_based_on_type).with(:ticket).and_return(fields_array)
        allow(fields_array).to receive(:detect).and_call_original

        result = resolver.send(:resolve_custom_field_name, condition_data)
        expect(result[:name]).to eq('test_field')
      end
    end

    context 'when field is not present' do
      it 'does not update name' do
        condition_data = { name: 999, evaluate_on: 'ticket' }
        allow(context).to receive(:fields_based_on_type).with(:ticket).and_return([])

        result = resolver.send(:resolve_custom_field_name, condition_data)
        expect(result[:name]).to eq(999)
      end
    end
  end

  describe '#resolve_custom_field_value' do
    context 'when field_value is blank' do
      let(:condition) { { value: instance_double(String, present?: false, blank?: true), evaluate_on: 'ticket' } }

      it 'returns condition unchanged' do
        result = resolver.send(:resolve_custom_field_value, condition)
        expect(result).to eq(condition)
      end

      it 'does not call ValueResolver' do
        expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ValueResolver).not_to receive(:new)
        resolver.send(:resolve_custom_field_value, condition)
      end
    end

    context 'when field_value is present' do
      context 'when placeholder is true' do
        let(:condition) { { value: instance_double(String, present?: true, blank?: false), placeholder: true, evaluate_on: 'ticket' } }

        it 'calls resolve_placeholder_value' do
          expect(resolver).to receive(:resolve_placeholder_value).and_return('type.resolved_name')
          resolver.send(:resolve_custom_field_value, condition)
        end
      end

      context 'when placeholder is false or nil' do
        let(:condition) { { value: instance_double(String, present?: true, blank?: false), placeholder: false, evaluate_on: 'ticket' } }

        it 'calls ValueResolver with correct parameters' do
          expect(ItilBusinessRule::Services::InstanceManagement::ConfigImport::ValueResolver).to receive(:new).with(context).and_return(value_resolver)
          expect(value_resolver).to receive(:resolve_value).and_return('resolved_value')

          resolver.send(:resolve_custom_field_value, condition)
        end

        it 'uses data_source when present' do
          condition[:data_source] = 'test_source'
          expect(value_resolver).to receive(:resolve_value).and_return('resolved_value')

          resolver.send(:resolve_custom_field_value, condition)
        end

        it 'uses name when data_source is not present' do
          condition[:name] = 'test_field'
          expect(value_resolver).to receive(:resolve_value).and_return('resolved_value')

          resolver.send(:resolve_custom_field_value, condition)
        end
      end
    end
  end

  describe '#resolve_placeholder_value' do
    it 'splits field_value and calls fetch_field_name' do
      expect(resolver).to receive(:fetch_field_name).with('api', 'type').and_return('resolved_name')
      result = resolver.send(:resolve_placeholder_value, 'type.api.name')
      expect(result).to eq('type.resolved_name')
    end

    it 'handles different field types and names' do
      allow(resolver).to receive(:fetch_field_name).with('field_name', 'ticket').and_return('resolved_field')
      result = resolver.send(:resolve_placeholder_value, 'ticket.field_name')
      expect(result).to eq('ticket.resolved_field')
    end
  end

  describe '#fetch_field_name' do
    context 'when field_name is an integer' do
      it 'calls find_field_by_id and returns field name if found' do
        fields_array = [field]
        allow(context).to receive(:fields_based_on_type).with(:ticket).and_return(fields_array)
        allow(fields_array).to receive(:detect).and_call_original
        result = resolver.send(:fetch_field_name, 1, :ticket)
        expect(result).to eq('test_field')
      end

      it 'returns original field_name if field is not found' do
        allow(context).to receive(:fields_based_on_type).with(:ticket).and_return([])
        result = resolver.send(:fetch_field_name, 999, :ticket)
        expect(result).to eq(999)
      end

      it 'handles different field types' do
        fields_array = [field]
        allow(context).to receive(:fields_based_on_type).with(:change).and_return(fields_array)
        allow(fields_array).to receive(:detect).and_call_original
        result = resolver.send(:fetch_field_name, 1, :change)
        expect(result).to eq('test_field')
      end
    end

    context 'when field_name is not an integer' do
      it 'returns field_name as is' do
        result = resolver.send(:fetch_field_name, 'test_field', :ticket)
        expect(result).to eq('test_field')
      end

      it 'does not call find_field_by_id' do
        expect(resolver).not_to receive(:find_field_by_id)
        resolver.send(:fetch_field_name, 'test_field', :ticket)
      end
    end

    context 'when field is blank' do
      it 'returns original field_name' do
        allow(context).to receive(:fields_based_on_type).with(:ticket).and_return([])
        result = resolver.send(:fetch_field_name, 1, :ticket)
        expect(result).to eq(1)
      end
    end

    context 'when field is present' do
      it 'returns field.name' do
        fields_array = [field]
        allow(context).to receive(:fields_based_on_type).with(:ticket).and_return(fields_array)
        allow(fields_array).to receive(:detect).and_call_original
        result = resolver.send(:fetch_field_name, 1, :ticket)
        expect(result).to eq('test_field')
      end
    end
  end

  describe '#find_field_by_id' do
    it 'calls context.fields_based_on_type with field_type' do
      expect(context).to receive(:fields_based_on_type).with(:ticket).and_return([field])
      resolver.send(:find_field_by_id, 1, :ticket)
    end

    it 'returns the field with matching id' do
      fields_array = [field, ticket_field]
      allow(context).to receive(:fields_based_on_type).with(:ticket).and_return(fields_array)
      allow(fields_array).to receive(:detect).and_call_original
      result = resolver.send(:find_field_by_id, 1, :ticket)
      expect(result).to eq(field)
    end

    it 'returns nil when no field matches' do
      allow(context).to receive(:fields_based_on_type).with(:ticket).and_return([field, ticket_field])
      result = resolver.send(:find_field_by_id, 999, :ticket)
      expect(result).to be_nil
    end

    it 'handles different field types' do
      fields_array = [field]
      allow(context).to receive(:fields_based_on_type).with(:change).and_return(fields_array)
      allow(fields_array).to receive(:detect).and_call_original
      result = resolver.send(:find_field_by_id, 1, :change)
      expect(result).to eq(field)
    end

    it 'uses :ticket as default field_type' do
      expect(context).to receive(:fields_based_on_type).with(:ticket).and_return([field])
      resolver.send(:find_field_by_id, 1)
    end
  end

  describe 'edge cases and error handling' do
    it 'handles condition with only name' do
      condition = { name: 'test_field', evaluate_on: 'ticket' }
      result = resolver.call(condition)
      expect(result).to eq(condition)
    end

    it 'handles condition with only value' do
      condition = { value: instance_double(String, present?: true, blank?: false), evaluate_on: 'ticket' }
      result = resolver.call(condition)
      expect(result).to eq(condition)
    end

    it 'handles condition with empty hash' do
      condition = { evaluate_on: 'ticket' }
      result = resolver.call(condition)
      expect(result).to eq(condition)
    end

    it 'handles condition with nil values' do
      condition = { name: nil, value: nil, evaluate_on: 'ticket' }
      result = resolver.call(condition)
      expect(result).to eq(condition)
    end

    it 'handles complex condition with all fields' do
      condition = {
        name: 'test_field',
        value: instance_double(String, present?: true, blank?: false, split: %w[type api name]),
        evaluate_on: 'ticket',
        data_source: 'test_source',
        placeholder: true
      }
      result = resolver.call(condition)
      expect(result).to eq(condition)
    end

    it 'handles field_value with empty string' do
      condition = { value: instance_double(String, present?: false, blank?: true), evaluate_on: 'ticket' }
      result = resolver.call(condition)
      expect(result).to eq(condition)
    end

    it 'handles placeholder value with multiple dots' do
      condition = { value: instance_double(String, present?: true, blank?: false, split: %w[type api name field]), placeholder: true, evaluate_on: 'ticket' }
      allow(resolver).to receive(:fetch_field_name).with('api', 'type').and_return('resolved_name')
      result = resolver.call(condition)
      expect(result[:value]).to eq('type.resolved_name')
    end
  end
end
