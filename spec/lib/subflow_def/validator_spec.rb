# frozen_string_literal: true

require 'spec_helper'

describe SubflowDef::Validator, type: :unit do
  let(:valid_input_data) do
    [
      { key: 'name', type: 1 },
      { key: 'email', type: 1 },
      { key: 'age', type: 2 }
    ]
  end

  let(:valid_output_data) do
    [
      { key: 'result', type: 1, value: 'success' },
      { key: 'message', type: 1, value: 'Operation completed' }
    ]
  end

  let(:validator) { described_class.new(valid_input_data, valid_output_data) }

  # Mock the get_max_keys method to return a predictable value
  before do
    allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(15)
  end

  describe '#initialize' do
    it 'sets input_data and output_data' do
      expect(validator.input_data).to eq(valid_input_data)
      expect(validator.output_data).to eq(valid_output_data)
    end

    it 'accepts empty arrays' do
      empty_validator = described_class.new([], [])
      expect(empty_validator.input_data).to eq([])
      expect(empty_validator.output_data).to eq([])
    end

    it 'sets max_keys from get_max_keys helper method' do
      expect(validator.max_keys).to eq(15)
    end

    context 'when get_max_keys returns different values' do
      it 'uses the dynamic max_keys value' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(10)
        validator = described_class.new([], [])
        expect(validator.max_keys).to eq(10)
      end
    end
  end

  describe 'inheritance from ApiValidation' do
    it 'inherits valid? method from ApiValidation' do
      expect(validator).to respond_to(:valid?)
    end

    it 'inherits errors method from ApiValidation' do
      expect(validator).to respond_to(:errors)
    end

    it 'returns true for valid? when no errors' do
      expect(validator.valid?).to be true
    end

    it 'returns false for valid? when errors exist' do
      invalid_validator = described_class.new([{ key: nil, type: 1 }], [])
      expect(invalid_validator.valid?).to be false
    end
  end

  describe 'type constants validation' do
    it 'uses the correct types from Workflow::SubflowDef::DATA_TYPES' do
      expected_types = Workflow::SubflowDef::DATA_TYPES.invert.keys
      expect(expected_types).to eq([1, 2, 3, 4, 5, 6])
    end

    it 'validates all types from the constants' do
      all_types_input_data = Workflow::SubflowDef::DATA_TYPES.invert.keys.map.with_index do |type, index|
        if type == 6 # fs_object type
          { key: "field_#{index}", type: type, fs_object: { name: "test_object_#{index}" } }
        else
          { key: "field_#{index}", type: type }
        end
      end

      validator = described_class.new(all_types_input_data, [])
      expect(validator.valid?).to be true
    end
  end

  describe '#validate_input_data' do
    context 'when input_data is empty' do
      it 'passes validation' do
        validator = described_class.new([], [])
        expect(validator.valid?).to be true
      end
    end

    context 'when input_data exceeds max_keys limit' do
      it 'adds error for exceeding key limit with dynamic max_keys' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(5)
        oversized_input_data = (1..6).map { |i| { key: "key#{i}", type: 1 } }

        validator = described_class.new(oversized_input_data, [])
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Input data must contain at most 5 keys')
      end

      it 'adds error for exceeding default 15 key limit' do
        oversized_input_data = (1..16).map { |i| { key: "key#{i}", type: 1 } }

        validator = described_class.new(oversized_input_data, [])
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Input data must contain at most 15 keys')
      end
    end

    context 'when input_data has exactly max_keys' do
      it 'passes validation' do
        max_input_data = (1..15).map { |i| { key: "key#{i}", type: 1 } }

        validator = described_class.new(max_input_data, [])
        expect(validator.valid?).to be true
      end
    end

    context 'when data structure is malformed' do
      context 'when key is missing from hash' do
        let(:malformed_input_data) { [{ type: 1 }] }

        it 'adds error for missing key' do
          validator = described_class.new(malformed_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).to include('Key  must be a String')
        end
      end

      context 'when type is missing from hash' do
        let(:malformed_input_data) { [{ key: 'test' }] }

        it 'adds error for missing type' do
          validator = described_class.new(malformed_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).to include('Invalid type for key test')
        end
      end
    end

    context 'when key is invalid' do
      context 'when key is nil' do
        let(:invalid_input_data) { [{ key: nil, type: 1 }] }

        it 'adds error for nil key' do
          validator = described_class.new(invalid_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).to include('Key  must be a String')
        end
      end

      context 'when key is not a string' do
        let(:invalid_input_data) { [{ key: 123, type: 1 }] }

        it 'adds error for non-string key' do
          validator = described_class.new(invalid_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).to include('Key 123 must be a String')
        end
      end

      context 'when key is empty string' do
        let(:invalid_input_data) { [{ key: '', type: 1 }] }

        it 'adds error for empty string key' do
          validator = described_class.new(invalid_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).to include('Key  must be a String')
        end
      end

      context 'when key is a string with only whitespace' do
        let(:invalid_input_data) { [{ key: '   ', type: 1 }] }

        it 'accepts whitespace-only keys' do
          validator = described_class.new(invalid_input_data, [])
          expect(validator.valid?).to be true
        end
      end
    end

    context 'when type is invalid' do
      context 'when type is nil' do
        let(:invalid_input_data) { [{ key: 'test', type: nil }] }

        it 'adds error for nil type' do
          validator = described_class.new(invalid_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).to include('Invalid type for key test')
        end
      end

      context 'when type is not numeric' do
        let(:invalid_input_data) { [{ key: 'test', type: 'string' }] }

        it 'adds error for non-numeric type' do
          validator = described_class.new(invalid_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).to include('Invalid type for key test')
        end
      end

      context 'when type is not in allowed types' do
        let(:invalid_input_data) { [{ key: 'test', type: 99 }] }

        it 'adds error for invalid type value' do
          validator = described_class.new(invalid_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).to include('Invalid type for key test')
        end
      end

      context 'when type is zero' do
        let(:invalid_input_data) { [{ key: 'test', type: 0 }] }

        it 'adds error for zero type value' do
          validator = described_class.new(invalid_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).to include('Invalid type for key test')
        end
      end

      context 'when type is negative' do
        let(:invalid_input_data) { [{ key: 'test', type: -1 }] }

        it 'adds error for negative type value' do
          validator = described_class.new(invalid_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).to include('Invalid type for key test')
        end
      end

      context 'when type is float' do
        let(:invalid_input_data) { [{ key: 'test', type: 1.5 }] }

        it 'accepts float type values as numeric' do
          validator = described_class.new(invalid_input_data, [])
          expect(validator.valid?).to be false  # Still invalid because 1.5 is not in allowed types
          expect(validator.errors[:input_data]).to include('Invalid type for key test')
        end
      end
    end

    context 'when all valid types are used' do
      let(:all_types_input_data) do
        [
          { key: 'string_field', type: 1 },    # string
          { key: 'number_field', type: 2 },    # number
          { key: 'boolean_field', type: 3 },   # boolean
          { key: 'array_field', type: 4 },     # array
          { key: 'object_field', type: 5 }     # object
        ]
      end

      it 'passes validation' do
        validator = described_class.new(all_types_input_data, [])
        expect(validator.valid?).to be true
      end
    end

    context 'when FS object type is used' do
      let(:valid_fs_object_input_data) do
        [
          { key: 'fs_object_field', type: 6, fs_object: { name: 'test_object' } }
        ]
      end

      let(:invalid_fs_object_input_data) do
        [
          { key: 'fs_object_field', type: 6 }
        ]
      end

      let(:invalid_fs_object_no_name_input_data) do
        [
          { key: 'fs_object_field', type: 6, fs_object: {} }
        ]
      end

      it 'passes validation for valid FS object' do
        validator = described_class.new(valid_fs_object_input_data, [])
        expect(validator.valid?).to be true
      end

      it 'fails validation for missing fs_object' do
        validator = described_class.new(invalid_fs_object_input_data, [])
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Invalid value - fs_object_field must be a valid FS object')
      end

      it 'fails validation for fs_object without name' do
        validator = described_class.new(invalid_fs_object_no_name_input_data, [])
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Invalid value - fs_object_field must be a valid FS object')
      end
    end

    context 'when input data has duplicate keys' do
      context 'when keys are exactly the same' do
        let(:duplicate_keys_input_data) do
          [
            { key: 'duplicate_key', type: 1 },
            { key: 'unique_key', type: 2 },
            { key: 'duplicate_key', type: 3 }
          ]
        end

        it 'adds error for duplicate key' do
          validator = described_class.new(duplicate_keys_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).to include('Key duplicate_key must be unique')
        end
      end

      context 'when multiple keys are duplicated' do
        let(:multiple_duplicates_input_data) do
          [
            { key: 'first_duplicate', type: 1 },
            { key: 'second_duplicate', type: 2 },
            { key: 'first_duplicate', type: 3 },
            { key: 'second_duplicate', type: 4 }
          ]
        end

        it 'adds errors for all duplicate keys' do
          validator = described_class.new(multiple_duplicates_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).to include('Key first_duplicate must be unique')
          expect(validator.errors[:input_data]).to include('Key second_duplicate must be unique')
        end
      end

      context 'when a key appears more than twice' do
        let(:triple_duplicate_input_data) do
          [
            { key: 'triple_key', type: 1 },
            { key: 'triple_key', type: 2 },
            { key: 'triple_key', type: 3 }
          ]
        end

        it 'adds error for each duplicate occurrence' do
          validator = described_class.new(triple_duplicate_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data].count('Key triple_key must be unique')).to eq(2)
        end
      end

      context 'when duplicate keys have invalid types' do
        let(:duplicate_invalid_keys_input_data) do
          [
            { key: 'duplicate_key', type: 99 },
            { key: 'duplicate_key', type: 88 }
          ]
        end

        it 'adds both uniqueness and type validation errors' do
          validator = described_class.new(duplicate_invalid_keys_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).to include('Key duplicate_key must be unique')
          expect(validator.errors[:input_data]).to include('Invalid type for key duplicate_key')
        end
      end

      context 'when duplicate keys are nil' do
        let(:duplicate_nil_keys_input_data) do
          [
            { key: nil, type: 1 },
            { key: nil, type: 2 }
          ]
        end

        it 'does not add uniqueness error for nil keys' do
          validator = described_class.new(duplicate_nil_keys_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).not_to include('Key  must be unique')
          expect(validator.errors[:input_data]).to include('Key  must be a String')
        end
      end

      context 'when duplicate keys are empty strings' do
        let(:duplicate_empty_keys_input_data) do
          [
            { key: '', type: 1 },
            { key: '', type: 2 }
          ]
        end

        it 'does not add uniqueness error for empty keys' do
          validator = described_class.new(duplicate_empty_keys_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).not_to include('Key  must be unique')
          expect(validator.errors[:input_data]).to include('Key  must be a String')
        end
      end

      context 'when duplicate keys are mixed with valid keys' do
        let(:mixed_duplicate_input_data) do
          [
            { key: 'valid_key', type: 1 },
            { key: 'duplicate_key', type: 2 },
            { key: 'another_valid_key', type: 3 },
            { key: 'duplicate_key', type: 4 }
          ]
        end

        it 'adds error only for duplicate keys' do
          validator = described_class.new(mixed_duplicate_input_data, [])
          expect(validator.valid?).to be false
          expect(validator.errors[:input_data]).to include('Key duplicate_key must be unique')
          expect(validator.errors[:input_data].size).to eq(1)
        end
      end
    end
  end

  describe '#validate_output_data' do
    context 'when output_data is empty' do
      it 'passes validation' do
        validator = described_class.new([], [])
        expect(validator.valid?).to be true
      end
    end

    context 'when output_data exceeds max_keys limit' do
      it 'adds error for exceeding key limit with dynamic max_keys' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(5)
        oversized_output_data = (1..6).map { |i| { key: "key#{i}", type: 1, value: "value#{i}" } }

        validator = described_class.new([], oversized_output_data)
        expect(validator.valid?).to be false
        expect(validator.errors[:output_data]).to include('Output data must contain at most 5 keys')
      end

      it 'adds error for exceeding default 15 key limit' do
        oversized_output_data = (1..16).map { |i| { key: "key#{i}", type: 1, value: "value#{i}" } }

        validator = described_class.new([], oversized_output_data)
        expect(validator.valid?).to be false
        expect(validator.errors[:output_data]).to include('Output data must contain at most 15 keys')
      end
    end

    context 'when output_data has exactly max_keys' do
      it 'passes validation' do
        max_output_data = (1..15).map { |i| { key: "key#{i}", type: 1, value: "value#{i}" } }

        validator = described_class.new([], max_output_data)
        expect(validator.valid?).to be true
      end
    end

    context 'when data structure is malformed' do
      context 'when key is missing from hash' do
        let(:malformed_output_data) { [{ type: 1, value: 'test' }] }

        it 'adds error for missing key' do
          validator = described_class.new([], malformed_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Key  must be a String')
        end
      end

      context 'when type is missing from hash' do
        let(:malformed_output_data) { [{ key: 'test', value: 'test' }] }

        it 'adds error for missing type' do
          validator = described_class.new([], malformed_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Invalid type for key test')
        end
      end

      context 'when value is missing from hash' do
        let(:malformed_output_data) { [{ key: 'test', type: 1 }] }

        it 'adds error for missing value' do
          validator = described_class.new([], malformed_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Value for key test must be a string')
        end
      end
    end

    context 'when key is invalid' do
      context 'when key is nil' do
        let(:invalid_output_data) { [{ key: nil, type: 1, value: 'test' }] }

        it 'adds error for nil key' do
          validator = described_class.new([], invalid_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Key  must be a String')
        end
      end

      context 'when key is not a string' do
        let(:invalid_output_data) { [{ key: 123, type: 1, value: 'test' }] }

        it 'adds error for non-string key' do
          validator = described_class.new([], invalid_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Key 123 must be a String')
        end
      end

      context 'when key is empty string' do
        let(:invalid_output_data) { [{ key: '', type: 1, value: 'test' }] }

        it 'adds error for empty string key' do
          validator = described_class.new([], invalid_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Key  must be a String')
        end
      end
    end

    context 'when type is invalid' do
      context 'when type is nil' do
        let(:invalid_output_data) { [{ key: 'test', type: nil, value: 'test' }] }

        it 'adds error for nil type' do
          validator = described_class.new([], invalid_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Invalid type for key test')
        end
      end

      context 'when type is not numeric' do
        let(:invalid_output_data) { [{ key: 'test', type: 'string', value: 'test' }] }

        it 'adds error for non-numeric type' do
          validator = described_class.new([], invalid_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Invalid type for key test')
        end
      end

      context 'when type is not in allowed types' do
        let(:invalid_output_data) { [{ key: 'test', type: 99, value: 'test' }] }

        it 'adds error for invalid type value' do
          validator = described_class.new([], invalid_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Invalid type for key test')
        end
      end
    end

    context 'when value is invalid' do
      context 'when value is nil' do
        let(:invalid_output_data) { [{ key: 'test', type: 1, value: nil }] }

        it 'adds error for nil value' do
          validator = described_class.new([], invalid_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Value for key test must be a string')
        end
      end

      context 'when value is not a string' do
        let(:invalid_output_data) { [{ key: 'test', type: 1, value: 123 }] }

        it 'adds error for non-string value' do
          validator = described_class.new([], invalid_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Value for key test must be a string')
        end
      end

      context 'when value is empty string' do
        let(:invalid_output_data) { [{ key: 'test', type: 1, value: '' }] }

        it 'adds error for empty string value' do
          validator = described_class.new([], invalid_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Value for key test must be a string')
        end
      end

      context 'when value is a string with only whitespace' do
        let(:invalid_output_data) { [{ key: 'test', type: 1, value: '   ' }] }

        it 'accepts whitespace-only values' do
          validator = described_class.new([], invalid_output_data)
          expect(validator.valid?).to be true
        end
      end

      context 'when value is an array' do
        let(:invalid_output_data) { [{ key: 'test', type: 1, value: ['array'] }] }

        it 'adds error for array value' do
          validator = described_class.new([], invalid_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Value for key test must be a string')
        end
      end

      context 'when value is a hash' do
        let(:invalid_output_data) { [{ key: 'test', type: 1, value: { hash: 'value' } }] }

        it 'adds error for hash value' do
          validator = described_class.new([], invalid_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Value for key test must be a string')
        end
      end
    end

    context 'when all valid types are used with valid values' do
      let(:all_types_output_data) do
        [
          { key: 'string_field', type: 1, value: 'test_string' },
          { key: 'number_field', type: 2, value: 'test_number' },
          { key: 'boolean_field', type: 3, value: 'test_boolean' },
          { key: 'array_field', type: 4, value: 'test_array' },
          { key: 'object_field', type: 5, value: 'test_object' }
        ]
      end

      it 'passes validation' do
        validator = described_class.new([], all_types_output_data)
        expect(validator.valid?).to be true
      end
    end

    context 'when FS object type is used in output data' do
      let(:valid_fs_object_output_data) do
        [
          { key: 'fs_object_field', type: 6, value: { name: 'test_object' } }
        ]
      end

      let(:invalid_fs_object_output_data) do
        [
          { key: 'fs_object_field', type: 6, value: nil }
        ]
      end

      let(:invalid_fs_object_empty_output_data) do
        [
          { key: 'fs_object_field', type: 6, value: {} }
        ]
      end

      let(:invalid_fs_object_string_output_data) do
        [
          { key: 'fs_object_field', type: 6, value: 'string_value' }
        ]
      end

      it 'passes validation for valid FS object value' do
        validator = described_class.new([], valid_fs_object_output_data)
        expect(validator.valid?).to be true
      end

      it 'fails validation for nil FS object value' do
        validator = described_class.new([], invalid_fs_object_output_data)
        expect(validator.valid?).to be false
        expect(validator.errors[:output_data]).to include('Invalid value - fs_object_field must be a valid FS object')
      end

      it 'fails validation for empty FS object value' do
        validator = described_class.new([], invalid_fs_object_empty_output_data)
        expect(validator.valid?).to be false
        expect(validator.errors[:output_data]).to include('Invalid value - fs_object_field must be a valid FS object')
      end

      it 'fails validation for string value when type is FS object' do
        validator = described_class.new([], invalid_fs_object_string_output_data)
        expect(validator.valid?).to be false
        expect(validator.errors[:output_data]).to include('Invalid value - fs_object_field must be a valid FS object')
      end
    end

    context 'when output data has duplicate keys' do
      context 'when keys are exactly the same' do
        let(:duplicate_keys_output_data) do
          [
            { key: 'duplicate_key', type: 1, value: 'value1' },
            { key: 'unique_key', type: 2, value: 'value2' },
            { key: 'duplicate_key', type: 3, value: 'value3' }
          ]
        end

        it 'adds error for duplicate key' do
          validator = described_class.new([], duplicate_keys_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Key duplicate_key must be unique')
        end
      end

      context 'when multiple keys are duplicated' do
        let(:multiple_duplicates_output_data) do
          [
            { key: 'first_duplicate', type: 1, value: 'value1' },
            { key: 'second_duplicate', type: 2, value: 'value2' },
            { key: 'first_duplicate', type: 3, value: 'value3' },
            { key: 'second_duplicate', type: 4, value: 'value4' }
          ]
        end

        it 'adds errors for all duplicate keys' do
          validator = described_class.new([], multiple_duplicates_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Key first_duplicate must be unique')
          expect(validator.errors[:output_data]).to include('Key second_duplicate must be unique')
        end
      end

      context 'when a key appears more than twice' do
        let(:triple_duplicate_output_data) do
          [
            { key: 'triple_key', type: 1, value: 'value1' },
            { key: 'triple_key', type: 2, value: 'value2' },
            { key: 'triple_key', type: 3, value: 'value3' }
          ]
        end

        it 'adds error for each duplicate occurrence' do
          validator = described_class.new([], triple_duplicate_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data].count('Key triple_key must be unique')).to eq(2)
        end
      end

      context 'when duplicate keys have invalid types and values' do
        let(:duplicate_invalid_keys_output_data) do
          [
            { key: 'duplicate_key', type: 99, value: nil },
            { key: 'duplicate_key', type: 88, value: 123 }
          ]
        end

        it 'adds uniqueness, type and value validation errors' do
          validator = described_class.new([], duplicate_invalid_keys_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Key duplicate_key must be unique')
          expect(validator.errors[:output_data]).to include('Invalid type for key duplicate_key')
          expect(validator.errors[:output_data]).to include('Value for key duplicate_key must be a string')
        end
      end

      context 'when duplicate keys are nil' do
        let(:duplicate_nil_keys_output_data) do
          [
            { key: nil, type: 1, value: 'value1' },
            { key: nil, type: 2, value: 'value2' }
          ]
        end

        it 'does not add uniqueness error for nil keys' do
          validator = described_class.new([], duplicate_nil_keys_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).not_to include('Key  must be unique')
          expect(validator.errors[:output_data]).to include('Key  must be a String')
        end
      end

      context 'when duplicate keys are empty strings' do
        let(:duplicate_empty_keys_output_data) do
          [
            { key: '', type: 1, value: 'value1' },
            { key: '', type: 2, value: 'value2' }
          ]
        end

        it 'does not add uniqueness error for empty keys' do
          validator = described_class.new([], duplicate_empty_keys_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).not_to include('Key  must be unique')
          expect(validator.errors[:output_data]).to include('Key  must be a String')
        end
      end

      context 'when duplicate keys are mixed with valid keys' do
        let(:mixed_duplicate_output_data) do
          [
            { key: 'valid_key', type: 1, value: 'value1' },
            { key: 'duplicate_key', type: 2, value: 'value2' },
            { key: 'another_valid_key', type: 3, value: 'value3' },
            { key: 'duplicate_key', type: 4, value: 'value4' }
          ]
        end

        it 'adds error only for duplicate keys' do
          validator = described_class.new([], mixed_duplicate_output_data)
          expect(validator.valid?).to be false
          expect(validator.errors[:output_data]).to include('Key duplicate_key must be unique')
          expect(validator.errors[:output_data].size).to eq(1)
        end
      end
    end
  end

  describe 'combined validation' do
    context 'when both input and output data are valid' do
      it 'passes validation' do
        expect(validator.valid?).to be true
      end
    end

    context 'when both input and output data have errors' do
      let(:invalid_input_data) { [{ key: nil, type: 1 }] }
      let(:invalid_output_data) { [{ key: 'test', type: 1, value: nil }] }

      it 'adds errors for both' do
        validator = described_class.new(invalid_input_data, invalid_output_data)
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Key  must be a String')
        expect(validator.errors[:output_data]).to include('Value for key test must be a string')
      end
    end

    context 'when input data is valid but output data is invalid' do
      let(:invalid_output_data) { [{ key: 'test', type: 1, value: 123 }] }

      it 'adds error only for output data' do
        validator = described_class.new(valid_input_data, invalid_output_data)
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to be_empty
        expect(validator.errors[:output_data]).to include('Value for key test must be a string')
      end
    end

    context 'when output data is valid but input data is invalid' do
      let(:invalid_input_data) { [{ key: 'test', type: 99 }] }

      it 'adds error only for input data' do
        validator = described_class.new(invalid_input_data, valid_output_data)
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Invalid type for key test')
        expect(validator.errors[:output_data]).to be_empty
      end
    end

    context 'when both input and output data have duplicate keys' do
      let(:duplicate_input_data) do
        [
          { key: 'duplicate_input', type: 1 },
          { key: 'duplicate_input', type: 2 }
        ]
      end

      let(:duplicate_output_data) do
        [
          { key: 'duplicate_output', type: 1, value: 'value1' },
          { key: 'duplicate_output', type: 2, value: 'value2' }
        ]
      end

      it 'adds duplicate key errors for both input and output data' do
        validator = described_class.new(duplicate_input_data, duplicate_output_data)
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Key duplicate_input must be unique')
        expect(validator.errors[:output_data]).to include('Key duplicate_output must be unique')
      end
    end

    context 'when input data has duplicate keys but output data is valid' do
      let(:duplicate_input_data) do
        [
          { key: 'duplicate_key', type: 1 },
          { key: 'duplicate_key', type: 2 }
        ]
      end

      it 'adds error only for input data' do
        validator = described_class.new(duplicate_input_data, valid_output_data)
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Key duplicate_key must be unique')
        expect(validator.errors[:output_data]).to be_empty
      end
    end

    context 'when output data has duplicate keys but input data is valid' do
      let(:duplicate_output_data) do
        [
          { key: 'duplicate_key', type: 1, value: 'value1' },
          { key: 'duplicate_key', type: 2, value: 'value2' }
        ]
      end

      it 'adds error only for output data' do
        validator = described_class.new(valid_input_data, duplicate_output_data)
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to be_empty
        expect(validator.errors[:output_data]).to include('Key duplicate_key must be unique')
      end
    end
  end

  describe 'multiple errors in same data' do
    context 'when input data has multiple invalid entries' do
      let(:multiple_invalid_input_data) do
        [
          { key: nil, type: 1 },
          { key: 'test', type: 99 },
          { key: 123, type: 'string' }
        ]
      end

      it 'adds all validation errors' do
        validator = described_class.new(multiple_invalid_input_data, [])
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Key  must be a String')
        expect(validator.errors[:input_data]).to include('Invalid type for key test')
        expect(validator.errors[:input_data]).to include('Key 123 must be a String')
        expect(validator.errors[:input_data]).to include('Invalid type for key 123')
      end
    end

    context 'when output data has multiple invalid entries' do
      let(:multiple_invalid_output_data) do
        [
          { key: nil, type: 1, value: 'test' },
          { key: 'test', type: 99, value: 'test' },
          { key: 'valid_key', type: 1, value: nil }
        ]
      end

      it 'adds all validation errors' do
        validator = described_class.new([], multiple_invalid_output_data)
        expect(validator.valid?).to be false
        expect(validator.errors[:output_data]).to include('Key  must be a String')
        expect(validator.errors[:output_data]).to include('Invalid type for key test')
        expect(validator.errors[:output_data]).to include('Value for key valid_key must be a string')
      end
    end
  end

  describe 'edge cases' do
    context 'when data contains mixed valid and invalid entries' do
      let(:mixed_input_data) do
        [
          { key: 'valid_key', type: 1 },
          { key: nil, type: 2 },
          { key: 'another_valid_key', type: 3 }
        ]
      end

      it 'validates all entries and adds errors only for invalid ones' do
        validator = described_class.new(mixed_input_data, [])
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Key  must be a String')
        expect(validator.errors[:input_data].size).to eq(1)
      end
    end

    context 'when keys contain special characters' do
      let(:special_chars_data) do
        [
          { key: 'key-with-dashes', type: 1 },
          { key: 'key_with_underscores', type: 2 },
          { key: 'key.with.dots', type: 3 },
          { key: 'key with spaces', type: 4 }
        ]
      end

      it 'accepts keys with special characters' do
        validator = described_class.new(special_chars_data, [])
        expect(validator.valid?).to be true
      end
    end

    context 'when keys are very long strings' do
      let(:long_key_data) do
        [
          { key: 'a' * 1000, type: 1 }
        ]
      end

      it 'accepts very long keys' do
        validator = described_class.new(long_key_data, [])
        expect(validator.valid?).to be true
      end
    end

    context 'when output values are very long strings' do
      let(:long_value_data) do
        [
          { key: 'test', type: 1, value: 'a' * 1000 }
        ]
      end

      it 'accepts very long values' do
        validator = described_class.new([], long_value_data)
        expect(validator.valid?).to be true
      end
    end
  end

  describe 'performance edge cases' do
    context 'when data contains Unicode characters' do
      let(:unicode_data) do
        [
          { key: 'émojis_🚀', type: 1 },
          { key: 'üñíçødé', type: 2 },
          { key: '中文', type: 3 }
        ]
      end

      it 'accepts Unicode characters in keys' do
        validator = described_class.new(unicode_data, [])
        expect(validator.valid?).to be true
      end
    end

    context 'when output values contain Unicode characters' do
      let(:unicode_output_data) do
        [
          { key: 'test', type: 1, value: '🚀 Unicode value' },
          { key: 'test2', type: 2, value: 'üñíçødé vålué' }
        ]
      end

      it 'accepts Unicode characters in values' do
        validator = described_class.new([], unicode_output_data)
        expect(validator.valid?).to be true
      end
    end

    context 'when max_keys is set to 0' do
      it 'handles zero max_keys appropriately' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(0)
        validator = described_class.new([{ key: 'test', type: 1 }], [])
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Input data must contain at most 0 keys')
      end
    end

    context 'when max_keys is set to 1' do
      it 'allows exactly 1 key' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(1)
        validator = described_class.new([{ key: 'test', type: 1 }], [])
        expect(validator.valid?).to be true
      end

      it 'rejects more than 1 key' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(1)
        validator = described_class.new([{ key: 'test1', type: 1 }, { key: 'test2', type: 2 }], [])
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Input data must contain at most 1 keys')
      end
    end
  end

  describe 'nil data handling' do
    context 'when input_data is nil' do
      it 'accepts nil input_data and validates successfully' do
        validator = described_class.new(nil, [])
        expect(validator.valid?).to be true
        expect(validator.input_data).to be_nil
      end
    end

    context 'when output_data is nil' do
      it 'accepts nil output_data and validates successfully' do
        validator = described_class.new([], nil)
        expect(validator.valid?).to be true
        expect(validator.output_data).to be_nil
      end
    end

    context 'when both input_data and output_data are nil' do
      it 'accepts both nil and validates successfully' do
        validator = described_class.new(nil, nil)
        expect(validator.valid?).to be true
        expect(validator.input_data).to be_nil
        expect(validator.output_data).to be_nil
      end
    end
  end

  describe 'output_data whitespace-only keys' do
    context 'when output key is a string with only whitespace' do
      let(:whitespace_output_data) { [{ key: '   ', type: 1, value: 'test' }] }

      it 'accepts whitespace-only keys' do
        validator = described_class.new([], whitespace_output_data)
        expect(validator.valid?).to be true
      end
    end

    context 'when output key contains tabs and spaces' do
      let(:tab_space_output_data) { [{ key: "\t  \t", type: 1, value: 'test' }] }

      it 'accepts keys with tabs and spaces' do
        validator = described_class.new([], tab_space_output_data)
        expect(validator.valid?).to be true
      end
    end
  end

  describe 'get_max_keys edge cases' do
    context 'when get_max_keys returns nil' do
      it 'converts nil to 0 using to_i' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(nil)
        validator = described_class.new([], [])
        expect(validator.max_keys).to eq(0)
      end

      it 'fails validation when data exists and max_keys is 0' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(nil)
        validator = described_class.new([{ key: 'test', type: 1 }], [])
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Input data must contain at most 0 keys')
      end
    end

    context 'when get_max_keys returns a string' do
      it 'converts string numbers to integers' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return('5')
        validator = described_class.new([], [])
        expect(validator.max_keys).to eq(5)
      end

      it 'converts non-numeric strings to 0' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return('abc')
        validator = described_class.new([], [])
        expect(validator.max_keys).to eq(0)
      end
    end

    context 'when get_max_keys returns a negative number' do
      it 'preserves negative values' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(-5)
        validator = described_class.new([], [])
        expect(validator.max_keys).to eq(-5)
      end

      it 'always fails validation with negative max_keys' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(-1)
        validator = described_class.new([{ key: 'test', type: 1 }], [])
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Input data must contain at most -1 keys')
      end
    end

    context 'when get_max_keys returns a very large number' do
      it 'handles large max_keys values' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(999999)
        large_data = (1..1000).map { |i| { key: "key#{i}", type: 1 } }
        validator = described_class.new(large_data, [])
        expect(validator.valid?).to be true
        expect(validator.max_keys).to eq(999999)
      end
    end
  end

  describe 'explicit empty arrays combination' do
    context 'when both input_data and output_data are empty arrays' do
      it 'validates successfully with specific empty array instances' do
        empty_input = []
        empty_output = []
        validator = described_class.new(empty_input, empty_output)
        expect(validator.valid?).to be true
        expect(validator.input_data).to eq([])
        expect(validator.output_data).to eq([])
      end
    end
  end

  describe 'case sensitivity in duplicate key detection' do
    context 'when keys differ only by case' do
      let(:case_sensitive_input_data) do
        [
          { key: 'TestKey', type: 1 },
          { key: 'testkey', type: 2 },
          { key: 'TESTKEY', type: 3 }
        ]
      end

      it 'treats case-different keys as unique' do
        validator = described_class.new(case_sensitive_input_data, [])
        expect(validator.valid?).to be true
      end
    end

    context 'when output keys differ only by case' do
      let(:case_sensitive_output_data) do
        [
          { key: 'TestKey', type: 1, value: 'value1' },
          { key: 'testkey', type: 2, value: 'value2' },
          { key: 'TESTKEY', type: 3, value: 'value3' }
        ]
      end

      it 'treats case-different keys as unique' do
        validator = described_class.new([], case_sensitive_output_data)
        expect(validator.valid?).to be true
      end
    end
  end

  describe 'boundary condition testing' do
    context 'when data length is exactly max_keys - 1' do
      it 'passes validation for input data' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(15)
        boundary_data = (1..14).map { |i| { key: "key#{i}", type: 1 } }
        validator = described_class.new(boundary_data, [])
        expect(validator.valid?).to be true
      end

      it 'passes validation for output data' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(15)
        boundary_data = (1..14).map { |i| { key: "key#{i}", type: 1, value: "value#{i}" } }
        validator = described_class.new([], boundary_data)
        expect(validator.valid?).to be true
      end
    end

    context 'when data length is exactly max_keys + 1' do
      it 'fails validation for input data' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(15)
        boundary_data = (1..16).map { |i| { key: "key#{i}", type: 1 } }
        validator = described_class.new(boundary_data, [])
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Input data must contain at most 15 keys')
      end

      it 'fails validation for output data' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(15)
        boundary_data = (1..16).map { |i| { key: "key#{i}", type: 1, value: "value#{i}" } }
        validator = described_class.new([], boundary_data)
        expect(validator.valid?).to be false
        expect(validator.errors[:output_data]).to include('Output data must contain at most 15 keys')
      end
    end
  end

  describe 'keys with control characters' do
    context 'when keys contain newlines' do
      let(:newline_data) do
        [
          { key: "key\nwith\nnewlines", type: 1 }
        ]
      end

      it 'accepts keys with newlines' do
        validator = described_class.new(newline_data, [])
        expect(validator.valid?).to be true
      end
    end

    context 'when keys contain tabs' do
      let(:tab_data) do
        [
          { key: "key\twith\ttabs", type: 1 }
        ]
      end

      it 'accepts keys with tabs' do
        validator = described_class.new(tab_data, [])
        expect(validator.valid?).to be true
      end
    end

    context 'when output values contain control characters' do
      let(:control_char_output_data) do
        [
          { key: 'test', type: 1, value: "value\nwith\ncontrol\tchars" }
        ]
      end

      it 'accepts values with control characters' do
        validator = described_class.new([], control_char_output_data)
        expect(validator.valid?).to be true
      end
    end
  end

  describe 'numeric type edge cases' do
    context 'when type is very large positive number' do
      let(:large_type_data) { [{ key: 'test', type: 999999 }] }

      it 'validates type against allowed values, not just numeric check' do
        validator = described_class.new(large_type_data, [])
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Invalid type for key test')
      end
    end

    context 'when type is very small negative number' do
      let(:negative_type_data) { [{ key: 'test', type: -999999 }] }

      it 'validates type against allowed values' do
        validator = described_class.new(negative_type_data, [])
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Invalid type for key test')
      end
    end
  end

  describe 'mixed nil and valid data scenarios' do
    context 'when input_data is nil but output_data has errors' do
      let(:invalid_output_data) { [{ key: 'test', type: 1, value: nil }] }

      it 'validates only the non-nil data' do
        validator = described_class.new(nil, invalid_output_data)
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to be_empty
        expect(validator.errors[:output_data]).to include('Value for key test must be a string')
      end
    end

    context 'when output_data is nil but input_data has errors' do
      let(:invalid_input_data) { [{ key: 'test', type: 99 }] }

      it 'validates only the non-nil data' do
        validator = described_class.new(invalid_input_data, nil)
        expect(validator.valid?).to be false
        expect(validator.errors[:input_data]).to include('Invalid type for key test')
        expect(validator.errors[:output_data]).to be_empty
      end
    end
  end

  describe 'stress testing with complex valid data' do
    context 'when using maximum allowed keys with all data types' do
      let(:max_complex_input_data) do
        data = []
        # Use all 5 data types repeatedly up to max_keys
        15.times do |i|
          type_index = (i % 5) + 1  # Cycle through types 1-5
          data << { key: "complex_key_#{i}_type_#{type_index}", type: type_index }
        end
        data
      end

      let(:max_complex_output_data) do
        data = []
        15.times do |i|
          type_index = (i % 5) + 1
          data << { key: "output_key_#{i}_type_#{type_index}", type: type_index, value: "complex_value_#{i}" }
        end
        data
      end

      it 'validates complex data at maximum scale' do
        allow_any_instance_of(described_class).to receive(:get_max_keys).and_return(15)
        validator = described_class.new(max_complex_input_data, max_complex_output_data)
        expect(validator.valid?).to be true
        expect(validator.input_data.length).to eq(15)
        expect(validator.output_data.length).to eq(15)
      end
    end
  end
end
