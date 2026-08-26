# frozen_string_literal: true

require 'spec_helper'

describe WorkflowNodes::Subflow::MappingsValidator, type: :unit do
  let(:klass) { WorkflowNodes::Subflow::MappingsValidator }

  describe '#initialize' do
    it 'initializes with data' do
      data = { mappings: [] }
      validator = klass.new(data)
      expect(validator.data).to eq(data)
    end

    it 'initializes with nil data' do
      validator = klass.new(nil)
      expect(validator.data).to be_nil
    end

    it 'initializes with complex data structure' do
      data = {
        mappings: [
          { key: 'field1', value: 'value1' },
          { key: 'field2', value: 'value2' }
        ]
      }
      validator = klass.new(data)
      expect(validator.data).to eq(data)
    end
  end

  describe '#validate_data' do
    context 'when data is nil' do
      it 'passes validation' do
        validator = klass.new(nil)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end
    end

    context 'when data has no mappings key' do
      it 'passes validation' do
        data = { other_field: 'value' }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end
    end

    context 'when mappings is nil' do
      it 'passes validation' do
        data = { mappings: nil }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end
    end

    context 'when mappings is an empty array' do
      it 'passes validation' do
        data = { mappings: [] }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end
    end

    context 'when mappings contains valid data' do
      it 'passes validation with single mapping' do
        data = {
          mappings: [
            { key: 'field1', value: 'value1' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end

      it 'passes validation with multiple mappings' do
        data = {
          mappings: [
            { key: 'field1', value: 'value1' },
            { key: 'field2', value: 'value2' },
            { key: 'field3', value: 'value3' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end

      it 'passes validation with empty string values' do
        data = {
          mappings: [
            { key: 'field1', value: '' },
            { key: 'field2', value: 'value2' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end

      it 'passes validation with special characters in strings' do
        data = {
          mappings: [
            { key: 'field@1', value: 'value#1' },
            { key: 'field-2', value: 'value_2' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end
    end

    context 'when mappings contains invalid keys' do
      it 'fails validation when key is nil' do
        data = {
          mappings: [
            { key: nil, value: 'value1' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Key  must be a String')
      end

      it 'fails validation when key is missing' do
        data = {
          mappings: [
            { value: 'value1' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Key  must be a String')
      end

      it 'fails validation when key is not a string' do
        data = {
          mappings: [
            { key: 123, value: 'value1' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Key 123 must be a String')
      end

      it 'fails validation when key is an array' do
        data = {
          mappings: [
            { key: ['field1'], value: 'value1' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Key ["field1"] must be a String')
      end

      it 'fails validation when key is a hash' do
        data = {
          mappings: [
            { key: { name: 'field1' }, value: 'value1' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Key {name: "field1"} must be a String')
      end

      it 'fails validation when key is an empty string' do
        data = {
          mappings: [
            { key: '', value: 'value1' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Key  must be a String')
      end
    end

    context 'when mappings contains invalid values' do
      it 'fails validation when value is nil' do
        data = {
          mappings: [
            { key: 'field1', value: nil }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Value for key field1 must be a string or hash')
      end

      it 'fails validation when value is missing' do
        data = {
          mappings: [
            { key: 'field1' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Value for key field1 must be a string or hash')
      end

      it 'fails validation when value is not a string or hash' do
        data = {
          mappings: [
            { key: 'field1', value: 123 }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Value for key field1 must be a string or hash')
      end

      it 'fails validation when value is an array' do
        data = {
          mappings: [
            { key: 'field1', value: ['value1'] }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Value for key field1 must be a string or hash')
      end

      it 'passes validation when value is a hash' do
        data = {
          mappings: [
            { key: 'field1', value: { name: 'value1' } }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end

      it 'passes validation when value is an empty hash' do
        data = {
          mappings: [
            { key: 'field1', value: {} }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end

      it 'passes validation with mixed string and hash values' do
        data = {
          mappings: [
            { key: 'string_field', value: 'string_value' },
            { key: 'hash_field', value: { key1: 'value1', key2: 'value2' } },
            { key: 'another_string', value: 'another_value' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end
    end

    context 'when mappings contains multiple invalid entries' do
      it 'accumulates all validation errors' do
        data = {
          mappings: [
            { key: nil, value: 'value1' },
            { key: 'field2', value: nil },
            { key: 123, value: 456 },
            { key: 'field4', value: 'value4' }  # This one is valid
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(4)
        expect(validator.errors.messages[:mappings]).to include('Key  must be a String')
        expect(validator.errors.messages[:mappings]).to include('Value for key field2 must be a string or hash')
        expect(validator.errors.messages[:mappings]).to include('Key 123 must be a String')
        expect(validator.errors.messages[:mappings]).to include('Value for key 123 must be a string or hash')
      end

      it 'validates each mapping independently' do
        data = {
          mappings: [
            { key: 'field1', value: 'value1' },  # Valid
            { key: nil, value: nil },             # Both invalid
            { key: 'field3', value: 'value3' }   # Valid
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(2)
        expect(validator.errors.messages[:mappings]).to include('Key  must be a String')
        expect(validator.errors.messages[:mappings]).to include('Value for key  must be a string or hash')
      end
    end

    context 'when mappings contains duplicate keys' do
      it 'fails validation when duplicate string keys are present' do
        data = {
          mappings: [
            { key: 'field1', value: 'value1' },
            { key: 'field1', value: 'value2' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Key field1 must be unique')
      end

      it 'fails validation when multiple duplicate keys are present' do
        data = {
          mappings: [
            { key: 'field1', value: 'value1' },
            { key: 'field2', value: 'value2' },
            { key: 'field1', value: 'value3' },
            { key: 'field2', value: 'value4' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(2)
        expect(validator.errors.messages[:mappings]).to include('Key field1 must be unique')
        expect(validator.errors.messages[:mappings]).to include('Key field2 must be unique')
      end

      it 'fails validation when same key appears multiple times' do
        data = {
          mappings: [
            { key: 'field1', value: 'value1' },
            { key: 'field1', value: 'value2' },
            { key: 'field1', value: 'value3' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(2)
        expect(validator.errors.messages[:mappings]).to include('Key field1 must be unique')
      end

      it 'does not check uniqueness for nil keys' do
        data = {
          mappings: [
            { key: nil, value: 'value1' },
            { key: nil, value: 'value2' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(2)
        expect(validator.errors.messages[:mappings]).to include('Key  must be a String')
        expect(validator.errors.messages[:mappings]).not_to include('Key  must be unique')
      end

      it 'does not check uniqueness for non-string keys' do
        data = {
          mappings: [
            { key: 123, value: 'value1' },
            { key: 123, value: 'value2' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(2)
        expect(validator.errors.messages[:mappings]).to include('Key 123 must be a String')
        expect(validator.errors.messages[:mappings]).not_to include('Key 123 must be unique')
      end

      it 'fails validation for empty string keys and does not check uniqueness' do
        data = {
          mappings: [
            { key: '', value: 'value1' },
            { key: '', value: 'value2' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(2)
        expect(validator.errors.messages[:mappings]).to include('Key  must be a String')
        expect(validator.errors.messages[:mappings]).not_to include('Key  must be unique')
      end

      it 'combines duplicate key validation with other validations' do
        data = {
          mappings: [
            { key: 'field1', value: 'value1' },
            { key: 'field1', value: nil },
            { key: nil, value: 'value3' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(3)
        expect(validator.errors.messages[:mappings]).to include('Key field1 must be unique')
        expect(validator.errors.messages[:mappings]).to include('Value for key field1 must be a string or hash')
        expect(validator.errors.messages[:mappings]).to include('Key  must be a String')
      end

      it 'validates uniqueness case-sensitively' do
        data = {
          mappings: [
            { key: 'field1', value: 'value1' },
            { key: 'FIELD1', value: 'value2' },
            { key: 'Field1', value: 'value3' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end

      it 'validates uniqueness with special characters' do
        data = {
          mappings: [
            { key: 'field@1', value: 'value1' },
            { key: 'field@1', value: 'value2' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Key field@1 must be unique')
      end

      it 'validates uniqueness with whitespace in keys' do
        data = {
          mappings: [
            { key: 'field 1', value: 'value1' },
            { key: 'field 1', value: 'value2' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Key field 1 must be unique')
      end

      it 'does not report uniqueness errors when max_keys is exceeded' do
        allow_any_instance_of(klass).to receive(:get_max_keys).and_return('2')
        data = {
          mappings: [
            { key: 'field1', value: 'value1' },
            { key: 'field1', value: 'value2' },
            { key: 'field2', value: 'value3' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Mappings must contain only 2 keys')
        expect(validator.errors.messages[:mappings]).not_to include('Key field1 must be unique')
      end
    end

    context 'edge cases' do
      it 'handles boolean values' do
        data = {
          mappings: [
            { key: 'field1', value: true },
            { key: false, value: 'value2' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(2)
        expect(validator.errors.messages[:mappings]).to include('Value for key field1 must be a string or hash')
        expect(validator.errors.messages[:mappings]).to include('Key false must be a String')
      end

      it 'handles numeric zero values' do
        data = {
          mappings: [
            { key: 'field1', value: 0 },
            { key: 0, value: 'value2' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(2)
        expect(validator.errors.messages[:mappings]).to include('Value for key field1 must be a string or hash')
        expect(validator.errors.messages[:mappings]).to include('Key 0 must be a String')
      end

      it 'handles float values' do
        data = {
          mappings: [
            { key: 'field1', value: 1.5 },
            { key: 2.5, value: 'value2' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(2)
        expect(validator.errors.messages[:mappings]).to include('Value for key field1 must be a string or hash')
        expect(validator.errors.messages[:mappings]).to include('Key 2.5 must be a String')
      end

      it 'handles symbol values' do
        data = {
          mappings: [
            { key: 'field1', value: :symbol_value },
            { key: :symbol_key, value: 'value2' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(2)
        expect(validator.errors.messages[:mappings]).to include('Value for key field1 must be a string or hash')
        expect(validator.errors.messages[:mappings]).to include('Key symbol_key must be a String')
      end

      it 'handles whitespace-only keys' do
        data = {
          mappings: [
            { key: '   ', value: 'value1' },
            { key: "\t", value: 'value2' },
            { key: "\n", value: 'value3' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end

      it 'handles unicode characters in keys and values' do
        data = {
          mappings: [
            { key: 'field🚀', value: 'value🎯' },
            { key: 'поле', value: 'значение' },
            { key: '字段', value: '值' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end

      it 'handles very long strings' do
        long_key = 'a' * 1000
        long_value = 'b' * 1000
        data = {
          mappings: [
            { key: long_key, value: long_value }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end

      it 'handles mappings with additional unexpected keys' do
        data = {
          mappings: [
            { key: 'field1', value: 'value1', extra: 'unexpected' },
            { key: 'field2', value: 'value2', another: 'field' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end

      it 'raises error when mappings is not an array (string)' do
        data = { mappings: 'not_an_array' }
        validator = klass.new(data)
        expect { validator.validate }.to raise_error(NoMethodError)
      end

      it 'raises error when mappings is not an array (number)' do
        data = { mappings: 123 }
        validator = klass.new(data)
        expect { validator.validate }.to raise_error(NoMethodError)
      end

      it 'raises error when mappings is not an array (hash)' do
        data = { mappings: { key: 'value' } }
        validator = klass.new(data)
        expect { validator.validate }.to raise_error(TypeError)
      end

      it 'handles large datasets efficiently' do
        allow_any_instance_of(klass).to receive(:get_max_keys).and_return('150')  # Allow more than 100 keys
        large_mappings = Array.new(100) { |i| { key: "field#{i}", value: "value#{i}" } }
        data = { mappings: large_mappings }
        validator = klass.new(data)

        start_time = Time.zone.now
        result = validator.validate
        end_time = Time.zone.now

        expect(result).to be_truthy
        expect(validator.errors.count).to eq(0)
        expect(end_time - start_time).to be < 1.0  # Should complete within 1 second
      end

      it 'handles complex combination of all error types' do
        data = {
          mappings: [
            { key: 'valid_key', value: 'valid_value' },      # Valid
            { key: nil, value: nil },                         # Both invalid
            { key: '', value: '' },                           # Key invalid, value valid (empty string)
            { key: 123, value: 456 },                         # Both invalid (non-string)
            { key: 'duplicate', value: 'value1' },            # Valid initially
            { key: 'duplicate', value: 'value2' },            # Duplicate key
            { key: ['array'], value: { hash: 'value' } },     # Both invalid (complex types)
            { key: true, value: false }                       # Both invalid (boolean)
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to be > 5
        expect(validator.errors.messages[:mappings]).to include('Key duplicate must be unique')
      end
    end

    context 'when mappings exceeds max_keys limit' do
      before do
        allow_any_instance_of(klass).to receive(:get_max_keys).and_return('2')
      end

      it 'fails validation when mappings count exceeds max_keys' do
        data = {
          mappings: [
            { key: 'field1', value: 'value1' },
            { key: 'field2', value: 'value2' },
            { key: 'field3', value: 'value3' }  # This exceeds the limit of 2
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Mappings must contain only 2 keys')
      end

      it 'passes validation when mappings count equals max_keys' do
        data = {
          mappings: [
            { key: 'field1', value: 'value1' },
            { key: 'field2', value: 'value2' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end

      it 'passes validation when mappings count is less than max_keys' do
        data = {
          mappings: [
            { key: 'field1', value: 'value1' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end

      it 'returns early and does not validate individual mappings when count exceeds max_keys' do
        data = {
          mappings: [
            { key: nil, value: nil },  # Invalid but should not be validated
            { key: 'field2', value: 'value2' },
            { key: 'field3', value: 'value3' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Mappings must contain only 2 keys')
        expect(validator.errors.messages[:mappings]).not_to include('Key  must be a String')
      end
    end

    context 'max_keys integration' do
      it 'calls get_max_keys during initialization and converts to integer' do
        expect_any_instance_of(klass).to receive(:get_max_keys).and_return('10')
        validator = klass.new({})
        expect(validator.max_keys).to eq(10)
      end

      it 'converts string max_keys to integer for validation' do
        allow_any_instance_of(klass).to receive(:get_max_keys).and_return('5')
        data = {
          mappings: Array.new(6) { |i| { key: "field#{i}", value: "value#{i}" } }
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.messages[:mappings]).to include('Mappings must contain only 5 keys')
      end

      it 'handles numeric string values correctly' do
        allow_any_instance_of(klass).to receive(:get_max_keys).and_return('3')
        data = {
          mappings: Array.new(4) { |i| { key: "field#{i}", value: "value#{i}" } }
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.messages[:mappings]).to include('Mappings must contain only 3 keys')
      end

      it 'handles zero string value' do
        allow_any_instance_of(klass).to receive(:get_max_keys).and_return('0')
        data = {
          mappings: [{ key: 'field1', value: 'value1' }]
        }
        validator = klass.new(data)
        expect(validator.max_keys).to eq(0)
        expect(validator.validate).to be_falsy
        expect(validator.errors.messages[:mappings]).to include('Mappings must contain only 0 keys')
      end

      it 'handles non-numeric string values by converting to 0' do
        allow_any_instance_of(klass).to receive(:get_max_keys).and_return('invalid')
        data = {
          mappings: [{ key: 'field1', value: 'value1' }]
        }
        validator = klass.new(data)
        expect(validator.max_keys).to eq(0)
        expect(validator.validate).to be_falsy
        expect(validator.errors.messages[:mappings]).to include('Mappings must contain only 0 keys')
      end

      it 'handles nil return value by converting to 0' do
        allow_any_instance_of(klass).to receive(:get_max_keys).and_return(nil)
        data = {
          mappings: [{ key: 'field1', value: 'value1' }]
        }
        validator = klass.new(data)
        expect(validator.max_keys).to eq(0)
        expect(validator.validate).to be_falsy
        expect(validator.errors.messages[:mappings]).to include('Mappings must contain only 0 keys')
      end

      it 'handles empty string by converting to 0' do
        allow_any_instance_of(klass).to receive(:get_max_keys).and_return('')
        data = {
          mappings: [{ key: 'field1', value: 'value1' }]
        }
        validator = klass.new(data)
        expect(validator.max_keys).to eq(0)
        expect(validator.validate).to be_falsy
        expect(validator.errors.messages[:mappings]).to include('Mappings must contain only 0 keys')
      end

      it 'passes validation when mappings array is empty regardless of max_keys' do
        allow_any_instance_of(klass).to receive(:get_max_keys).and_return('5')
        data = { mappings: [] }
        validator = klass.new(data)
        expect(validator.max_keys).to eq(5)
        expect(validator.validate).to be_truthy
        expect(validator.errors.count).to eq(0)
      end
    end
  end

  describe 'class inheritance and module inclusion' do
    it 'inherits from ApiValidation' do
      expect(klass.superclass).to eq(ApiValidation)
    end

    it 'includes Admin::WorkflowsHelper' do
      expect(klass.included_modules).to include(Admin::WorkflowsHelper)
    end

    it 'has access to get_max_keys method from helper' do
      validator = klass.new({})
      expect(validator).to respond_to(:get_max_keys)
    end

    it 'has access to validate method from ApiValidation' do
      validator = klass.new({})
      expect(validator).to respond_to(:validate)
    end

    it 'has access to errors from ApiValidation' do
      validator = klass.new({})
      expect(validator).to respond_to(:errors)
    end
  end

  describe 'attribute readers' do
    it 'exposes data attribute' do
      data = { mappings: [] }
      validator = klass.new(data)
      expect(validator.data).to eq(data)
    end

    it 'exposes max_keys attribute' do
      validator = klass.new({})
      expect(validator).to respond_to(:max_keys)
    end
  end

  describe '#valid_key? private method behavior' do
    context 'when testing duplicate key detection with edge cases' do
      it 'handles whitespace differences in duplicate keys' do
        data = {
          mappings: [
            { key: 'field 1', value: 'value1' },
            { key: 'field 1', value: 'value2' },  # Exact duplicate with space
            { key: 'field  1', value: 'value3' }  # Different (two spaces)
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Key field 1 must be unique')
      end

      it 'handles unicode duplicate keys' do
        data = {
          mappings: [
            { key: 'field🚀', value: 'value1' },
            { key: 'field🚀', value: 'value2' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Key field🚀 must be unique')
      end

      it 'correctly handles mix of valid and invalid keys for uniqueness check' do
        data = {
          mappings: [
            { key: 'valid1', value: 'value1' },      # Valid
            { key: nil, value: 'value2' },           # Invalid - should not be checked for uniqueness
            { key: 'valid1', value: 'value3' },      # Duplicate of valid key
            { key: '', value: 'value4' },            # Invalid - should not be checked for uniqueness
            { key: 'valid2', value: 'value5' }       # Valid and unique
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        # Should have errors for: nil key, duplicate valid1, empty key
        expect(validator.errors.count).to eq(3)
        expect(validator.errors.messages[:mappings]).to include('Key valid1 must be unique')
        expect(validator.errors.messages[:mappings]).to include('Key  must be a String')
      end
    end
  end

  describe 'boundary conditions' do
    context 'when mappings array contains edge case structures' do
      it 'handles empty mapping objects' do
        data = {
          mappings: [
            {},  # Empty mapping object
            { key: 'valid', value: 'value' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(2)
        expect(validator.errors.messages[:mappings]).to include('Key  must be a String')
        expect(validator.errors.messages[:mappings]).to include('Value for key  must be a string or hash')
      end

      it 'handles nil mapping objects' do
        data = {
          mappings: [
            nil,  # Nil mapping object
            { key: 'valid', value: 'value' }
          ]
        }
        validator = klass.new(data)
        expect { validator.validate }.to raise_error(NoMethodError)
      end

      it 'handles string as mapping object' do
        data = {
          mappings: [
            'invalid_mapping',  # String instead of hash
            { key: 'valid', value: 'value' }
          ]
        }
        validator = klass.new(data)
        expect { validator.validate }.to raise_error(TypeError)
      end
    end

    context 'when testing max_keys edge cases with various data types' do
      it 'correctly counts mappings even with invalid entries' do
        allow_any_instance_of(klass).to receive(:get_max_keys).and_return('2')
        data = {
          mappings: [
            # Invalid but should count towards limit
            { key: nil, value: nil },
            # Invalid but should count towards limit
            { key: '', value: '' },
            # Valid but exceeds limit
            { key: 'valid', value: 'value' }
          ]
        }
        validator = klass.new(data)
        expect(validator.validate).to be_falsy
        expect(validator.errors.count).to eq(1)
        expect(validator.errors.messages[:mappings]).to include('Mappings must contain only 2 keys')
        # Should not validate individual mappings when max exceeded
        expect(validator.errors.messages[:mappings]).not_to include('Key  must be a String')
      end
    end
  end
end
