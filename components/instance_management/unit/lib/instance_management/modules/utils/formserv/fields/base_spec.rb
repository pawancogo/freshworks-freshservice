# frozen_string_literal: true

require "#{ROOT}/components/instance_management/lib/instance_management/modules/utils/formserv/fields/base"

RSpec.describe InstanceManagement::Modules::Utils::Formserv::Fields::Base, type: :unit do
  describe '#initialize' do
    context 'when all parameters are provided' do
      let(:filter_conditions) { { status: 'active', department_id: 5 } }
      let(:field_key) { :user_id }
      let(:field_value) { 123 }

      it 'initializes with all attributes' do
        instance = described_class.new(
          filter_conditions: filter_conditions,
          field_key: field_key,
          field_value: field_value
        )

        expect(instance.filter_conditions).to eq(filter_conditions)
        expect(instance.field_key).to eq(field_key)
        expect(instance.field_value).to eq(field_value)
      end

      it 'sets instance variables directly' do
        instance = described_class.new(
          filter_conditions: filter_conditions,
          field_key: field_key,
          field_value: field_value
        )

        expect(instance.instance_variable_get(:@filter_conditions)).to eq(filter_conditions)
        expect(instance.instance_variable_get(:@field_key)).to eq(field_key)
        expect(instance.instance_variable_get(:@field_value)).to eq(field_value)
      end
    end

    context 'when filter_conditions is not provided' do
      let(:field_key) { :user_id }
      let(:field_value) { 123 }

      it 'initializes with default empty hash for filter_conditions' do
        instance = described_class.new(
          field_key: field_key,
          field_value: field_value
        )

        expect(instance.filter_conditions).to eq({})
        expect(instance.field_key).to eq(field_key)
        expect(instance.field_value).to eq(field_value)
      end
    end

    context 'when filter_conditions is an empty hash' do
      let(:field_key) { :group_id }
      let(:field_value) { 'group_123' }

      it 'initializes with empty filter_conditions' do
        instance = described_class.new(
          filter_conditions: {},
          field_key: field_key,
          field_value: field_value
        )

        expect(instance.filter_conditions).to eq({})
        expect(instance.field_key).to eq(field_key)
        expect(instance.field_value).to eq(field_value)
      end
    end

    context 'when field_value is nil' do
      let(:field_key) { :status_id }
      let(:filter_conditions) { { workspace_id: 1 } }

      it 'initializes with nil field_value' do
        instance = described_class.new(
          filter_conditions: filter_conditions,
          field_key: field_key,
          field_value: nil
        )

        expect(instance.filter_conditions).to eq(filter_conditions)
        expect(instance.field_key).to eq(field_key)
        expect(instance.field_value).to be_nil
      end
    end

    context 'when field_value is a string' do
      let(:field_key) { :api_name }
      let(:field_value) { 'user_api_123' }

      it 'initializes with string field_value' do
        instance = described_class.new(
          field_key: field_key,
          field_value: field_value
        )

        expect(instance.field_value).to eq('user_api_123')
      end
    end

    context 'when field_value is an integer' do
      let(:field_key) { :id }
      let(:field_value) { 456 }

      it 'initializes with integer field_value' do
        instance = described_class.new(
          field_key: field_key,
          field_value: field_value
        )

        expect(instance.field_value).to eq(456)
      end
    end
  end

  describe 'attribute readers' do
    let(:filter_conditions) { { status: 'active' } }
    let(:field_key) { :user_id }
    let(:field_value) { 789 }
    let(:instance) do
      described_class.new(
        filter_conditions: filter_conditions,
        field_key: field_key,
        field_value: field_value
      )
    end

    it 'provides read access to filter_conditions' do
      expect(instance.filter_conditions).to eq(filter_conditions)
    end

    it 'provides read access to field_key' do
      expect(instance.field_key).to eq(field_key)
    end

    it 'provides read access to field_value' do
      expect(instance.field_value).to eq(field_value)
    end

    it 'does not allow modification of filter_conditions' do
      expect { instance.filter_conditions = {} }.to raise_error(NoMethodError)
    end

    it 'does not allow modification of field_key' do
      expect { instance.field_key = :new_key }.to raise_error(NoMethodError)
    end

    it 'does not allow modification of field_value' do
      expect { instance.field_value = 'new_value' }.to raise_error(NoMethodError)
    end
  end

  describe '#fetch_entity' do
    let(:instance) do
      described_class.new(
        field_key: :user_id,
        field_value: 123
      )
    end

    it 'raises NotImplementedError' do
      expect { instance.fetch_entity }.to raise_error(NotImplementedError)
    end

    it 'raises NotImplementedError with correct message' do
      expect { instance.fetch_entity }.to raise_error(NotImplementedError, 'Subclasses must define fetch_entity')
    end

    it 'initializes all instance variables and then raises NotImplementedError when fetch_entity is called' do
      filter_conditions = { status: 'active' }
      field_key = :api_name
      field_value = 'test_value'

      instance = described_class.new(
        filter_conditions: filter_conditions,
        field_key: field_key,
        field_value: field_value
      )

      expect(instance.filter_conditions).to eq(filter_conditions)
      expect(instance.field_key).to eq(field_key)
      expect(instance.field_value).to eq(field_value)

      expect { instance.fetch_entity }.to raise_error(NotImplementedError, 'Subclasses must define fetch_entity')
    end
  end

  describe 'subclass behavior' do
    let(:subclass) do
      Class.new(described_class) do
        def fetch_entity
          'entity_result'
        end
      end
    end

    it 'allows subclasses to override fetch_entity' do
      instance = subclass.new(
        field_key: :user_id,
        field_value: 123
      )

      expect(instance.fetch_entity).to eq('entity_result')
    end

    it 'subclass inherits initialization behavior' do
      instance = subclass.new(
        filter_conditions: { status: 'active' },
        field_key: :group_id,
        field_value: 456
      )

      expect(instance.filter_conditions).to eq({ status: 'active' })
      expect(instance.field_key).to eq(:group_id)
      expect(instance.field_value).to eq(456)
    end
  end
end
