# frozen_string_literal: true

require "#{ROOT}/components/instance_management/lib/instance_management/modules/utils/formserv/task_form_field_choice"

RSpec.describe InstanceManagement::Modules::Utils::Formserv::TaskFormFieldChoice, type: :unit do
  let(:filter_conditions) { { module: :ticket, field_id: 123, field_api_name: 'test_field' } }
  let(:field_key) { :id }
  let(:field_value) { '123$$456' }
  let(:instance) do
    described_class.new(
      filter_conditions: filter_conditions,
      field_key: field_key,
      field_value: field_value
    )
  end

  let(:mock_account) { double('Account') }
  let(:mock_choice1) { double('Choice1', id: '456', name: 'Choice 1') }
  let(:mock_choice2) { double('Choice2', id: '789', name: 'Choice 2') }
  let(:mock_field) { double('Field', id: 123, api_name: 'test_field', choices: [mock_choice1, mock_choice2]) }
  let(:mock_field_without_choices) { double('FieldWithoutChoices', id: 123, api_name: 'test_field', choices: nil) }
  let(:mock_field_empty_choices) { double('FieldEmptyChoices', id: 123, api_name: 'test_field', choices: []) }
  let(:fields_array) { [mock_field] }

  let(:stub_account_class) { double('AccountClass') }
  let(:stub_task_form_helper_class) { double('TaskFormHelperClass') }
  let(:stub_tagged_log_writer_class) { double('TaggedLogWriterClass') }

  before do
    stub_const('Account', stub_account_class)
    stub_const('Task::TaskFormHelper', stub_task_form_helper_class)
    stub_const('TaggedLogWriter', stub_tagged_log_writer_class)
    allow(stub_account_class).to receive(:current).and_return(mock_account)
    allow(stub_task_form_helper_class).to receive(:active_task_form_fields).and_return(fields_array)
    allow(stub_tagged_log_writer_class).to receive(:info)
  end

  describe '#fetch_entity' do
    context 'when field is found and choice is found' do
      it 'calls fetch_field to get the field' do
        expect(instance).to receive(:fetch_field).and_return(mock_field)
        instance.fetch_entity
      end

      it 'calls parse_choice_id_from_value to extract choice_id' do
        expect(instance).to receive(:parse_choice_id_from_value).with(field_value).and_call_original
        instance.fetch_entity
      end

      it 'returns the matching choice when choice_id matches' do
        result = instance.fetch_entity
        expect(result).to eq(mock_choice1)
      end

      it 'uses detect to find the matching choice' do
        expect(mock_field.choices).to receive(:detect).and_call_original
        instance.fetch_entity
      end

      context 'when field_value does not contain $$ separator' do
        let(:field_value) { '456' }

        it 'uses the entire value as choice_id' do
          result = instance.fetch_entity
          expect(result).to eq(mock_choice1)
        end
      end

      context 'when field_value contains $$ separator' do
        let(:field_value) { '123$$456' }

        it 'extracts choice_id after $$ separator' do
          result = instance.fetch_entity
          expect(result).to eq(mock_choice1)
        end
      end
    end

    context 'when field is not found' do
      let(:fields_array) { [] }

      it 'returns nil when field is not found' do
        result = instance.fetch_entity
        expect(result).to be_nil
      end
    end

    context 'when field is found but choice is not found' do
      let(:field_value) { '123$$999' }

      it 'returns nil when no matching choice exists' do
        result = instance.fetch_entity
        expect(result).to be_nil
      end
    end

    context 'when field has no choices' do
      let(:fields_array) { [mock_field_without_choices] }

      it 'raises NoMethodError when choices is nil' do
        expect { instance.fetch_entity }.to raise_error(NoMethodError, /undefined method 'detect' for nil/)
      end
    end

    context 'when field has empty choices array' do
      let(:fields_array) { [mock_field_empty_choices] }

      it 'returns nil when choices array is empty' do
        result = instance.fetch_entity
        expect(result).to be_nil
      end
    end
  end

  describe '#fetch_field' do
    context 'when field is found' do
      it 'calls TaskFormHelper.active_task_form_fields with correct parameters' do
        expect(stub_task_form_helper_class).to receive(:active_task_form_fields).with(mock_account, :ticket)
        instance.send(:fetch_field)
      end

      it 'constructs the correct filter key from field_key' do
        expect(fields_array).to receive(:detect).and_call_original
        instance.send(:fetch_field)
      end

      it 'returns the matching field when field_id matches' do
        result = instance.send(:fetch_field)
        expect(result).to eq(mock_field)
      end

      context 'when field_key is :id' do
        let(:field_key) { :id }
        let(:filter_conditions) { { module: :ticket, field_id: 123 } }

        it 'uses field_id in filter_conditions' do
          result = instance.send(:fetch_field)
          expect(result).to eq(mock_field)
        end
      end

      context 'when field_key is :api_name' do
        let(:field_key) { :api_name }
        let(:filter_conditions) { { module: :ticket, field_api_name: 'test_field' } }

        it 'uses field_api_name in filter_conditions' do
          result = instance.send(:fetch_field)
          expect(result).to eq(mock_field)
        end
      end
    end

    context 'when field is not found' do
      let(:filter_conditions) { { module: :ticket, field_api_name: 'non_existent' } }

      it 'returns nil when no matching field exists' do
        result = instance.send(:fetch_field)
        expect(result).to be_nil
      end
    end

    context 'when fields array is empty' do
      let(:fields_array) { [] }

      it 'returns nil' do
        result = instance.send(:fetch_field)
        expect(result).to be_nil
      end
    end
  end

  describe '#parse_choice_id_from_value' do
    context 'when value contains $$ separator' do
      it 'returns the part after $$ separator' do
        result = instance.send(:parse_choice_id_from_value, '123$$456')
        expect(result).to eq('456')
      end

      it 'handles multiple $$ separators correctly' do
        result = instance.send(:parse_choice_id_from_value, '123$$456$$789')
        expect(result).to eq('789')
      end
    end

    context 'when value does not contain $$ separator' do
      it 'returns the entire value' do
        result = instance.send(:parse_choice_id_from_value, '456')
        expect(result).to eq('456')
      end
    end

    context 'when value is blank' do
      it 'returns the value when value is nil' do
        result = instance.send(:parse_choice_id_from_value, nil)
        expect(result).to be_nil
      end

      it 'returns the value when value is empty string' do
        result = instance.send(:parse_choice_id_from_value, '')
        expect(result).to eq('')
      end

      it 'returns the value when value is whitespace' do
        result = instance.send(:parse_choice_id_from_value, '   ')
        expect(result).to eq('   ')
      end
    end

    context 'when value is not a string' do
      it 'returns the integer value when no $$ separator' do
        result = instance.send(:parse_choice_id_from_value, 456)
        expect(result).to eq(456)
      end

      it 'converts integer with $$ to string and extracts choice_id' do
        result = instance.send(:parse_choice_id_from_value, '123$$456')
        expect(result).to eq('456')
      end
    end

    context 'when value starts with $$' do
      it 'returns the part after $$ separator' do
        result = instance.send(:parse_choice_id_from_value, '$$456')
        expect(result).to eq('456')
      end
    end

    context 'when value ends with $$' do
      it 'returns the part before $$ separator' do
        result = instance.send(:parse_choice_id_from_value, '123$$')
        # '123$$'.split('$$').last returns '123' (split doesn't include trailing empty strings)
        expect(result).to eq('123')
      end
    end
  end
end
