# frozen_string_literal: true

require 'spec_helper'

RSpec.describe TaskEvaluatorTransformer, type: :unit do
  let(:transformer) { described_class.new }
  let(:result_hash) { {} }
  let(:options) { {} }

  describe '#transform' do
    context 'when task has custom fields with various types' do
      let(:task) { double('Task') }

      it 'transforms string custom fields correctly' do
        custom_fields = [
          { name: 'text_field', value: 'Sample Text', type: 'text' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:text_field]).to eq('Sample Text')
      end

      it 'transforms numeric custom fields correctly' do
        custom_fields = [
          { name: 'number_field', value: 42, type: 'number' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:number_field]).to eq(42)
      end

      it 'transforms multiple custom fields correctly' do
        custom_fields = [
          { name: 'field_one', value: 'Value One', type: 'text' },
          { name: 'field_two', value: 'Value Two', type: 'text' },
          { name: 'field_three', value: 100, type: 'number' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:field_one]).to eq('Value One')
        expect(result_hash[:field_two]).to eq('Value Two')
        expect(result_hash[:field_three]).to eq(100)
      end
    end

    context 'when task has date type custom fields' do
      let(:task) { double('Task') }
      let(:date_time) { Time.zone.local(2024, 10, 26, 12, 30, 45) }
      let(:utc_time) { date_time.utc }

      it 'converts date field value to UTC when value responds to utc' do
        custom_fields = [
          { name: 'date_field', value: date_time, type: 'date' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:date_field]).to eq(utc_time)
      end

      it 'converts multiple date fields to UTC' do
        start_date = Time.zone.local(2024, 1, 15, 10, 0, 0)
        end_date = Time.zone.local(2024, 12, 31, 23, 59, 59)

        custom_fields = [
          { name: 'start_date', value: start_date, type: 'date' },
          { name: 'end_date', value: end_date, type: 'date' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:start_date]).to eq(start_date.utc)
        expect(result_hash[:end_date]).to eq(end_date.utc)
      end

      it 'does not convert date field value when it does not respond to utc' do
        date_string = '2024-10-26'
        custom_fields = [
          { name: 'date_field', value: date_string, type: 'date' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:date_field]).to eq(date_string)
      end

      it 'handles nil date field value' do
        custom_fields = [
          { name: 'date_field', value: nil, type: 'date' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:date_field]).to be_nil
      end

      it 'verifies nil does not respond to utc method' do
        custom_fields = [
          { name: 'date_field', value: nil, type: 'date' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)
        transformer.transform(result_hash, task, options)
        expect(nil.respond_to?(:utc)).to be false
        expect(result_hash[:date_field]).to be_nil
      end

      it 'does not convert nil date field value' do
        custom_fields = [
          { name: 'date_field', value: nil, type: 'date' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)
        transformer.transform(result_hash, task, options)
        expect(result_hash[:date_field]).to be_nil
      end

      it 'does not convert date field when type is date but value is a plain number' do
        custom_fields = [
          { name: 'date_field', value: 12345, type: 'date' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)
        transformer.transform(result_hash, task, options)
        expect(result_hash[:date_field]).to eq(12345)
      end
    end

    context 'when task has mixed field types including dates' do
      let(:task) { double('Task') }
      let(:date_time) { Time.zone.local(2024, 10, 26, 14, 30, 0) }

      it 'transforms all fields correctly with proper type handling' do
        custom_fields = [
          { name: 'task_name', value: 'My Task', type: 'text' },
          { name: 'priority', value: 3, type: 'number' },
          { name: 'due_date', value: date_time, type: 'date' },
          { name: 'completed', value: false, type: 'boolean' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:task_name]).to eq('My Task')
        expect(result_hash[:priority]).to eq(3)
        expect(result_hash[:due_date]).to eq(date_time.utc)
        expect(result_hash[:completed]).to eq(false)
      end
    end

    context 'when task has empty custom fields' do
      let(:task) { double('Task') }

      it 'does not add any keys to result_hash' do
        allow(task).to receive(:custom_field_hash_v2).and_return([])

        transformer.transform(result_hash, task, options)

        expect(result_hash).to be_empty
      end
    end

    context 'when field names need symbolization' do
      let(:task) { double('Task') }

      it 'converts field names to symbols correctly' do
        custom_fields = [
          { name: 'field_with_underscores', value: 'Value', type: 'text' },
          { name: 'CamelCaseField', value: 'Another Value', type: 'text' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash).to have_key(:field_with_underscores)
        expect(result_hash).to have_key(:CamelCaseField)
        expect(result_hash[:field_with_underscores]).to eq('Value')
        expect(result_hash[:CamelCaseField]).to eq('Another Value')
      end
    end

    context 'when result_hash already has existing keys' do
      let(:task) { double('Task') }
      let(:result_hash) { { existing_key: 'existing_value' } }

      it 'preserves existing keys and adds new ones' do
        custom_fields = [
          { name: 'new_field', value: 'New Value', type: 'text' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:existing_key]).to eq('existing_value')
        expect(result_hash[:new_field]).to eq('New Value')
      end
    end

    context 'when custom field type is not date' do
      let(:task) { double('Task') }

      it 'does not call utc on non-date type fields even if value responds to utc' do
        Time.use_zone('Eastern Time (US & Canada)') do # EST/EDT
          date_time = Time.zone.local(2024, 10, 26, 12, 30, 45)

          custom_fields = [
            { name: 'text_field', value: date_time, type: 'text' }
          ]
          allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

          transformer.transform(result_hash, task, options)
          expect(result_hash[:text_field]).to eq(date_time)
          expect(result_hash[:text_field].zone).to eq(date_time.zone)
          expect(result_hash[:text_field].zone).not_to eq('UTC')
          expect(result_hash[:text_field].utc_offset).to eq(date_time.utc_offset)
          expect(result_hash[:text_field].utc_offset).not_to eq(0)
        end
      end

      it 'handles string type field with string value' do
        custom_fields = [
          { name: 'string_field', value: 'test string', type: 'string' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:string_field]).to eq('test string')
      end
    end

    context 'edge cases' do
      let(:task) { double('Task') }

      it 'handles empty string values' do
        custom_fields = [
          { name: 'empty_field', value: '', type: 'text' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:empty_field]).to eq('')
      end

      it 'handles zero numeric values' do
        custom_fields = [
          { name: 'zero_field', value: 0, type: 'number' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:zero_field]).to eq(0)
      end

      it 'handles array values' do
        custom_fields = [
          { name: 'array_field', value: [1, 2, 3], type: 'array' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:array_field]).to eq([1, 2, 3])
      end

      it 'handles hash values' do
        hash_value = { key: 'value' }
        custom_fields = [
          { name: 'hash_field', value: hash_value, type: 'hash' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:hash_field]).to eq(hash_value)
      end
    end

    context 'when explicitly testing line 8 else branch - condition is false' do
      let(:task) { double('Task') }

      it 'does not modify field_value when type is not date - else branch' do
        Time.use_zone('Pacific Time (US & Canada)') do # PST/PDT - clearly not UTC
          date_time = Time.zone.local(2024, 10, 26, 15, 45, 30)
          custom_fields = [
            { name: 'some_field', value: date_time, type: 'not_date' }
          ]
          allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

          transformer.transform(result_hash, task, options)
          expect(result_hash[:some_field]).to eq(date_time)
          expect(result_hash[:some_field].zone).to eq(date_time.zone)
          expect(result_hash[:some_field].zone).not_to eq('UTC')
          expect(result_hash[:some_field].utc_offset).to eq(date_time.utc_offset)
          expect(result_hash[:some_field].utc_offset).not_to eq(0) # UTC has offset 0
        end
      end

      it 'does not modify field_value when value does not respond to utc - else branch' do
        string_date = '2024-10-26'
        custom_fields = [
          { name: 'date_string', value: string_date, type: 'date' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)
        expect(result_hash[:date_string]).to eq(string_date)
        expect(result_hash[:date_string]).to be_a(String)
      end

      it 'does not modify nil field_value when type is date but nil does not respond to utc - else branch' do
        custom_fields = [
          { name: 'nil_date', value: nil, type: 'date' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:nil_date]).to be_nil
      end

      it 'keeps boolean false value unchanged when condition is false - else branch' do
        custom_fields = [
          { name: 'boolean_field', value: false, type: 'boolean' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:boolean_field]).to eq(false)
      end

      it 'keeps integer value unchanged when type is date but integer does not respond to utc - else branch' do
        custom_fields = [
          { name: 'timestamp', value: 1698336000, type: 'date' }
        ]
        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:timestamp]).to eq(1698336000)
      end

      it 'handles safe navigation operator else branch when field_value is nil - line 8' do
        nil_like_value = nil
        custom_fields = [
          { name: 'nullable_date', value: nil_like_value, type: 'date' }
        ]

        allow(nil_like_value).to receive(:respond_to?).with(:utc).and_return(true)

        allow(task).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, task, options)

        expect(result_hash[:nullable_date]).to be_nil
      end
    end
  end
end
