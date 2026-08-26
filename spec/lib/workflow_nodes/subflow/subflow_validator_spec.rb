# frozen_string_literal: true

require 'spec_helper'

describe WorkflowNodes::Subflow::SubflowValidator, type: :unit do
  let(:klass) { WorkflowNodes::Subflow::SubflowValidator }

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

  describe '#validate' do
    context 'when data is valid' do
      let(:valid_data) do
        {
          mappings: [
            { key: 'field1', value: 'value1' },
            { key: 'field2', value: 'value2' }
          ]
        }
      end

      it 'does not raise an error when validation passes' do
        validator = klass.new(valid_data)
        expect { validator.validate }.not_to raise_error
      end

      it 'calls MappingsValidator with the correct data' do
        mappings_validator = double('MappingsValidator')
        allow(WorkflowNodes::Subflow::MappingsValidator).to receive(:new)
          .with(valid_data)
          .and_return(mappings_validator)
        allow(mappings_validator).to receive(:validate).and_return(true)

        validator = klass.new(valid_data)
        validator.validate

        expect(WorkflowNodes::Subflow::MappingsValidator).to have_received(:new).with(valid_data)
        expect(mappings_validator).to have_received(:validate)
      end
    end

    context 'when data is nil' do
      it 'does not raise an error when data is nil' do
        validator = klass.new(nil)
        expect { validator.validate }.not_to raise_error
      end

      it 'calls MappingsValidator with nil data' do
        mappings_validator = double('MappingsValidator')
        allow(WorkflowNodes::Subflow::MappingsValidator).to receive(:new)
          .with(nil)
          .and_return(mappings_validator)
        allow(mappings_validator).to receive(:validate).and_return(true)

        validator = klass.new(nil)
        validator.validate

        expect(WorkflowNodes::Subflow::MappingsValidator).to have_received(:new).with(nil)
        expect(mappings_validator).to have_received(:validate)
      end
    end

    context 'when data has empty mappings' do
      let(:empty_mappings_data) { { mappings: [] } }

      it 'does not raise an error when mappings array is empty' do
        validator = klass.new(empty_mappings_data)
        expect { validator.validate }.not_to raise_error
      end
    end

    context 'when data has no mappings key' do
      let(:no_mappings_data) { { other_field: 'value' } }

      it 'does not raise an error when mappings key is missing' do
        validator = klass.new(no_mappings_data)
        expect { validator.validate }.not_to raise_error
      end
    end

    context 'when validation fails' do
      let(:invalid_data) do
        {
          mappings: [
            { key: nil, value: 'value1' },
            { key: 'field2', value: nil }
          ]
        }
      end

      it 'raises InvalidDataError when MappingsValidator returns false' do
        mappings_validator = double('MappingsValidator')
        errors_mock = double('Errors')
        error_messages = {
          mappings: ['Key  must be a String', 'Value for key field2 must be a string']
        }

        allow(WorkflowNodes::Subflow::MappingsValidator).to receive(:new)
          .with(invalid_data)
          .and_return(mappings_validator)
        allow(mappings_validator).to receive(:validate).and_return(false)
        allow(mappings_validator).to receive(:errors).and_return(errors_mock)
        allow(errors_mock).to receive(:messages).and_return(error_messages)

        validator = klass.new(invalid_data)

        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError) do |error|
          expect(error.errors).to eq(error_messages)
        end
      end

      it 'creates InvalidDataError with correct error messages' do
        mappings_validator = double('MappingsValidator')
        errors_mock = double('Errors')
        error_messages = { mappings: ['Key field1 must be a String'] }

        allow(WorkflowNodes::Subflow::MappingsValidator).to receive(:new)
          .and_return(mappings_validator)
        allow(mappings_validator).to receive(:validate).and_return(false)
        allow(mappings_validator).to receive(:errors).and_return(errors_mock)
        allow(errors_mock).to receive(:messages).and_return(error_messages)

        validator = klass.new(invalid_data)

        expect(WorkflowNodes::Errors::InvalidDataError).to receive(:new)
          .with(error_messages)
          .and_call_original

        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError)
      end
    end

    context 'with specific validation scenarios' do
      it 'validates mapping with non-string key' do
        invalid_data = {
          mappings: [
            { key: 123, value: 'value1' }
          ]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError)
      end

      it 'validates mapping with non-string value' do
        invalid_data = {
          mappings: [
            { key: 'field1', value: 123 }
          ]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError)
      end

      it 'validates mapping with missing key' do
        invalid_data = {
          mappings: [
            { value: 'value1' }
          ]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError)
      end

      it 'validates mapping with missing value' do
        invalid_data = {
          mappings: [
            { key: 'field1' }
          ]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError)
      end

      it 'validates mapping with empty string key' do
        invalid_data = {
          mappings: [
            { key: '', value: 'value1' }
          ]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError) do |error|
          expect(error.errors[:mappings]).to include('Key  must be a String')
        end
      end

      it 'validates duplicate keys in mappings' do
        invalid_data = {
          mappings: [
            { key: 'field1', value: 'value1' },
            { key: 'field1', value: 'value2' }
          ]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError) do |error|
          expect(error.errors[:mappings]).to include('Key field1 must be unique')
        end
      end

      it 'validates mapping with boolean key' do
        invalid_data = {
          mappings: [
            { key: true, value: 'value1' }
          ]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError)
      end

      it 'validates mapping with array value' do
        invalid_data = {
          mappings: [
            { key: 'field1', value: %w[value1 value2] }
          ]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError)
      end

      it 'validates mapping with hash value' do
        invalid_data = {
          mappings: [
            { key: 'field1', value: { nested: 'value' } }
          ]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.not_to raise_error
      end
    end

    context 'integration with MappingsValidator' do
      it 'properly integrates with actual MappingsValidator' do
        valid_data = {
          mappings: [
            { key: 'field1', value: 'value1' },
            { key: 'field2', value: 'value2' }
          ]
        }

        validator = klass.new(valid_data)
        expect { validator.validate }.not_to raise_error
      end

      it 'properly integrates with actual MappingsValidator for invalid data' do
        invalid_data = {
          mappings: [
            { key: nil, value: 'value1' }
          ]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError) do |error|
          expect(error.errors).to respond_to(:keys)
          expect(error.errors[:mappings]).to include('Key  must be a String')
        end
      end
    end

    context 'with malformed data structures' do
      it 'validates when mappings is not an array' do
        invalid_data = {
          mappings: 'not_an_array'
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(NoMethodError)
      end

      it 'validates when mappings contains non-hash elements' do
        invalid_data = {
          mappings: ['string_element', { key: 'field1', value: 'value1' }]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(TypeError)
      end

      it 'validates when mapping is an array instead of hash' do
        invalid_data = {
          mappings: [
            %w[key1 value1]
          ]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(TypeError)
      end
    end

    context 'with max keys validation' do
      it 'allows mappings up to the maximum limit' do
        # Stub get_max_keys to return a specific limit for testing
        allow_any_instance_of(WorkflowNodes::Subflow::MappingsValidator)
          .to receive(:max_keys).and_return(2)

        valid_data = {
          mappings: [
            { key: 'field1', value: 'value1' },
            { key: 'field2', value: 'value2' }
          ]
        }

        validator = klass.new(valid_data)
        expect { validator.validate }.not_to raise_error
      end

      it 'rejects mappings that exceed the maximum limit' do
        # Mock the MappingsValidator to simulate max keys validation
        mappings_validator = double('MappingsValidator')
        errors_mock = double('Errors')
        error_messages = { mappings: ['Mappings must contain only 2 keys'] }

        allow(WorkflowNodes::Subflow::MappingsValidator).to receive(:new)
          .and_return(mappings_validator)
        allow(mappings_validator).to receive(:validate).and_return(false)
        allow(mappings_validator).to receive(:errors).and_return(errors_mock)
        allow(errors_mock).to receive(:messages).and_return(error_messages)

        invalid_data = {
          mappings: [
            { key: 'field1', value: 'value1' },
            { key: 'field2', value: 'value2' },
            { key: 'field3', value: 'value3' }
          ]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError) do |error|
          expect(error.errors[:mappings]).to include('Mappings must contain only 2 keys')
        end
      end
    end

    context 'with edge case scenarios' do
      it 'handles mixed valid and invalid mappings' do
        invalid_data = {
          mappings: [
            { key: 'valid_field', value: 'valid_value' },
            { key: nil, value: 'invalid_key' },
            { key: 'another_field', value: nil }
          ]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError) do |error|
          expect(error.errors[:mappings]).to respond_to(:each)
          expect(error.errors[:mappings].length).to be >= 2
        end
      end

      it 'handles whitespace-only keys' do
        invalid_data = {
          mappings: [
            { key: '   ', value: 'value1' }
          ]
        }

        validator = klass.new(invalid_data)
        # The current implementation treats whitespace as valid string,
        # but this documents the behavior
        expect { validator.validate }.not_to raise_error
      end

      it 'handles empty string values' do
        valid_data = {
          mappings: [
            { key: 'field1', value: '' }
          ]
        }

        validator = klass.new(valid_data)
        expect { validator.validate }.not_to raise_error
      end

      it 'handles symbol keys' do
        invalid_data = {
          mappings: [
            { key: :symbol_key, value: 'value1' }
          ]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError)
      end

      it 'handles symbol values' do
        invalid_data = {
          mappings: [
            { key: 'field1', value: :symbol_value }
          ]
        }

        validator = klass.new(invalid_data)
        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError)
      end
    end
  end

  describe 'error handling' do
    context 'when InvalidDataError is raised' do
      let(:invalid_data) do
        {
          mappings: [
            { key: nil, value: 'value1' }
          ]
        }
      end

      it 'preserves the error structure' do
        validator = klass.new(invalid_data)

        begin
          validator.validate
        rescue WorkflowNodes::Errors::InvalidDataError => e
          expect(e.errors).to respond_to(:keys)
          expect(e.errors[:mappings]).to respond_to(:each)
          expect(e.message).to be_a(String)
        end
      end

      it 'has readable error messages' do
        validator = klass.new(invalid_data)

        expect { validator.validate }.to raise_error(WorkflowNodes::Errors::InvalidDataError) do |error|
          expect(error.errors[:mappings].first).to match(/Key .* must be a String/)
        end
      end
    end
  end
end
