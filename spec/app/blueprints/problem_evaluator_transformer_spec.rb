# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ProblemEvaluatorTransformer, type: :unit do
  let(:transformer) { described_class.new }
  let(:result_hash) { {} }
  let(:options) { {} }

  describe '#transform' do
    context 'when problem has custom fields with various types' do
      let(:problem) { double('Problem') }

      it 'transforms string custom fields correctly' do
        custom_fields = [
          { name: 'text_field', value: 'Sample Text', type: 'text' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:text_field]).to eq('Sample Text')
      end

      it 'transforms numeric custom fields correctly' do
        custom_fields = [
          { name: 'number_field', value: 42, type: 'number' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:number_field]).to eq(42)
      end

      it 'transforms multiple custom fields correctly' do
        custom_fields = [
          { name: 'field_one', value: 'Value One', type: 'text' },
          { name: 'field_two', value: 'Value Two', type: 'text' },
          { name: 'field_three', value: 100, type: 'number' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:field_one]).to eq('Value One')
        expect(result_hash[:field_two]).to eq('Value Two')
        expect(result_hash[:field_three]).to eq(100)
      end
    end

    context 'when problem has date type custom fields' do
      let(:problem) { double('Problem') }
      let(:date_time) { Time.zone.local(2024, 10, 26, 12, 30, 45) }
      let(:utc_time) { date_time.utc }

      it 'converts date field value to UTC when value responds to utc' do
        custom_fields = [
          { name: 'date_field', value: date_time, type: 'date' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:date_field]).to eq(utc_time)
      end

      it 'converts multiple date fields to UTC' do
        date_time1 = Time.zone.local(2024, 1, 15, 10, 0, 0)
        date_time2 = Time.zone.local(2024, 12, 31, 23, 59, 59)

        custom_fields = [
          { name: 'start_date', value: date_time1, type: 'date' },
          { name: 'end_date', value: date_time2, type: 'date' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:start_date]).to eq(date_time1.utc)
        expect(result_hash[:end_date]).to eq(date_time2.utc)
      end

      it 'does not convert date field value when it does not respond to utc' do
        date_string = '2024-10-26'
        custom_fields = [
          { name: 'date_field', value: date_string, type: 'date' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:date_field]).to eq(date_string)
      end

      it 'handles nil date field value' do
        custom_fields = [
          { name: 'date_field', value: nil, type: 'date' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:date_field]).to be_nil
      end

      it 'verifies nil does not respond to utc method' do
        custom_fields = [
          { name: 'date_field', value: nil, type: 'date' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)
        transformer.transform(result_hash, problem, options)
        expect(nil.respond_to?(:utc)).to be false
        expect(result_hash[:date_field]).to be_nil
      end

      it 'does not convert date field when type is date but value is a plain number' do
        custom_fields = [
          { name: 'date_field', value: 12345, type: 'date' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)
        transformer.transform(result_hash, problem, options)
        expect(result_hash[:date_field]).to eq(12345)
      end
    end

    context 'when problem has mixed field types including dates' do
      let(:problem) { double('Problem') }
      let(:date_time) { Time.zone.local(2024, 10, 26, 14, 30, 0) }

      it 'transforms all fields correctly with proper type handling' do
        custom_fields = [
          { name: 'problem_name', value: 'My Problem', type: 'text' },
          { name: 'priority', value: 3, type: 'number' },
          { name: 'due_date', value: date_time, type: 'date' },
          { name: 'completed', value: false, type: 'boolean' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:problem_name]).to eq('My Problem')
        expect(result_hash[:priority]).to eq(3)
        expect(result_hash[:due_date]).to eq(date_time.utc)
        expect(result_hash[:completed]).to eq(false)
      end
    end

    context 'when problem has empty custom fields' do
      let(:problem) { double('Problem') }

      it 'does not add any keys to result_hash' do
        allow(problem).to receive(:custom_field_hash_v2).and_return([])

        transformer.transform(result_hash, problem, options)

        expect(result_hash).to be_empty
      end
    end

    context 'when field names need symbolization' do
      let(:problem) { double('Problem') }

      it 'converts field names to symbols correctly' do
        custom_fields = [
          { name: 'field_with_underscores', value: 'Value', type: 'text' },
          { name: 'CamelCaseField', value: 'Another Value', type: 'text' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash).to have_key(:field_with_underscores)
        expect(result_hash).to have_key(:CamelCaseField)
        expect(result_hash[:field_with_underscores]).to eq('Value')
        expect(result_hash[:CamelCaseField]).to eq('Another Value')
      end
    end

    context 'when result_hash already has existing keys' do
      let(:problem) { double('Problem') }
      let(:result_hash) { { existing_key: 'existing_value' } }

      it 'preserves existing keys and adds new ones' do
        custom_fields = [
          { name: 'new_field', value: 'New Value', type: 'text' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:existing_key]).to eq('existing_value')
        expect(result_hash[:new_field]).to eq('New Value')
      end
    end

    context 'when custom field type is not date' do
      let(:problem) { double('Problem') }

      it 'does not call utc on non-date type fields even if value responds to utc' do
        Time.use_zone('Eastern Time (US & Canada)') do
          date_time = Time.zone.local(2024, 10, 26, 12, 30, 45)
          custom_fields = [
            { name: 'text_field', value: date_time, type: 'text' }
          ]
          allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

          transformer.transform(result_hash, problem, options)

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
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:string_field]).to eq('test string')
      end
    end

    context 'edge cases' do
      let(:problem) { double('Problem') }

      it 'handles empty string values' do
        custom_fields = [
          { name: 'empty_field', value: '', type: 'text' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:empty_field]).to eq('')
      end

      it 'handles zero numeric values' do
        custom_fields = [
          { name: 'zero_field', value: 0, type: 'number' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:zero_field]).to eq(0)
      end

      it 'handles array values' do
        custom_fields = [
          { name: 'array_field', value: [1, 2, 3], type: 'array' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:array_field]).to eq([1, 2, 3])
      end

      it 'handles hash values' do
        hash_value = { key: 'value' }
        custom_fields = [
          { name: 'hash_field', value: hash_value, type: 'hash' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:hash_field]).to eq(hash_value)
      end

      it 'handles boolean false values' do
        custom_fields = [
          { name: 'boolean_field', value: false, type: 'boolean' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:boolean_field]).to eq(false)
      end

      it 'handles boolean true values' do
        custom_fields = [
          { name: 'boolean_field', value: true, type: 'boolean' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:boolean_field]).to eq(true)
      end
    end

    context 'comprehensive branch coverage' do
      let(:problem) { double('Problem') }

      it 'covers the true branch when type equals date and value responds to utc' do
        date_time = Time.zone.local(2024, 10, 26, 12, 30, 45)
        custom_fields = [
          { name: 'scheduled_date', value: date_time, type: 'date' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        # Should enter the true branch and convert to UTC
        expect(result_hash[:scheduled_date]).to eq(date_time.utc)
        expect(result_hash[:scheduled_date].zone).to eq('UTC')
      end

      it 'covers the false branch when type is not date' do
        custom_fields = [
          { name: 'text_field', value: 'some text', type: 'text' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        # Should enter the else branch
        expect(result_hash[:text_field]).to eq('some text')
      end

      it 'covers the false branch when type is date but value does not respond to utc' do
        custom_fields = [
          { name: 'date_string', value: '2024-10-26', type: 'date' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        # Should enter the else branch because string doesn't respond to utc
        expect(result_hash[:date_string]).to eq('2024-10-26')
      end

      it 'covers the false branch when type is date but value is nil' do
        custom_fields = [
          { name: 'nullable_date', value: nil, type: 'date' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        # Should enter the else branch (nil doesn't respond to utc)
        expect(result_hash[:nullable_date]).to be_nil
      end

      it 'iterates through all custom fields when multiple are present' do
        date_time1 = Time.zone.local(2024, 1, 1, 10, 0, 0)
        date_time2 = Time.zone.local(2024, 6, 15, 15, 30, 0)

        custom_fields = [
          { name: 'field1', value: 'text value', type: 'text' },
          { name: 'field2', value: 42, type: 'number' },
          { name: 'field3', value: date_time1, type: 'date' },
          { name: 'field4', value: true, type: 'boolean' },
          { name: 'field5', value: date_time2, type: 'date' },
          { name: 'field6', value: nil, type: 'text' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        # Verify all fields were processed correctly
        expect(result_hash[:field1]).to eq('text value')
        expect(result_hash[:field2]).to eq(42)
        expect(result_hash[:field3]).to eq(date_time1.utc)
        expect(result_hash[:field4]).to eq(true)
        expect(result_hash[:field5]).to eq(date_time2.utc)
        expect(result_hash[:field6]).to be_nil
      end
    end

    context 'when checking respond_to? behavior explicitly' do
      let(:problem) { double('Problem') }

      it 'verifies Time objects respond to utc' do
        time = Time.zone.local(2024, 10, 26, 12, 30, 45)
        expect(time.respond_to?(:utc)).to be true
      end

      it 'verifies DateTime objects respond to utc' do
        datetime = DateTime.new(2024, 10, 26, 12, 30, 45)
        expect(datetime.respond_to?(:utc)).to be true
      end

      it 'verifies String objects do not respond to utc' do
        string = '2024-10-26'
        expect(string.respond_to?(:utc)).to be false
      end

      it 'verifies Integer objects do not respond to utc' do
        integer = 12345
        expect(integer.respond_to?(:utc)).to be false
      end
    end

    context 'when testing type equality with eql?' do
      let(:problem) { double('Problem') }

      it 'uses eql? for type comparison which is strict equality' do
        date_time = Time.zone.local(2024, 10, 26, 12, 30, 45)
        custom_fields = [
          { name: 'exact_date', value: date_time, type: 'date' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)
        expect(result_hash[:exact_date]).to eq(date_time.utc)
      end

      it 'does not match when type is similar but not exact' do
        Time.use_zone('Pacific Time (US & Canada)') do
          date_time = Time.zone.local(2024, 10, 26, 12, 30, 45)
          custom_fields = [
            { name: 'custom_date', value: date_time, type: 'custom_date' }
          ]
          allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

          transformer.transform(result_hash, problem, options)

          expect(result_hash[:custom_date]).to eq(date_time)
          expect(result_hash[:custom_date].zone).to eq(date_time.zone)
          expect(result_hash[:custom_date].zone).not_to eq('UTC')
          expect(result_hash[:custom_date].utc_offset).to eq(date_time.utc_offset)
          expect(result_hash[:custom_date].utc_offset).not_to eq(0)
        end
      end
    end

    context 'when date conversion with direct utc call' do
      let(:problem) { double('Problem') }

      it 'calls utc directly on valid date objects' do
        date_time = Time.zone.local(2024, 10, 26, 12, 30, 45)
        custom_fields = [
          { name: 'date_field', value: date_time, type: 'date' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:date_field]).to eq(date_time.utc)
        expect(result_hash[:date_field].zone).to eq('UTC')
      end

      it 'converts DateTime to UTC correctly' do
        datetime = DateTime.new(2024, 10, 26, 12, 30, 45)
        custom_fields = [
          { name: 'datetime_field', value: datetime, type: 'date' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, problem, options)

        expect(result_hash[:datetime_field]).to eq(datetime.utc)
      end
    end

    context 'when testing both conditions of the if statement' do
      let(:problem) { double('Problem') }

      it 'requires both conditions to be true for UTC conversion' do
        date_time = Time.zone.local(2024, 10, 26, 12, 30, 45)

        custom_fields = [
          { name: 'valid_date', value: date_time, type: 'date' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)
        transformer.transform(result_hash, problem, options)
        expect(result_hash[:valid_date]).to eq(date_time.utc)
      end

      it 'does not convert when first condition fails (type is not date)' do
        Time.use_zone('Central Time (US & Canada)') do
          date_time = Time.zone.local(2024, 10, 26, 12, 30, 45)

          custom_fields = [
            { name: 'datetime_field', value: date_time, type: 'datetime' }
          ]
          allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)
          result_hash.clear
          transformer.transform(result_hash, problem, options)
          expect(result_hash[:datetime_field]).to eq(date_time)
          expect(result_hash[:datetime_field].zone).to eq(date_time.zone)
          expect(result_hash[:datetime_field].zone).not_to eq('UTC')
          expect(result_hash[:datetime_field].utc_offset).to eq(date_time.utc_offset)
          expect(result_hash[:datetime_field].utc_offset).not_to eq(0)
        end
      end

      it 'does not convert when second condition fails (value does not respond to utc)' do
        custom_fields = [
          { name: 'date_string', value: '2024-10-26', type: 'date' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)
        result_hash.clear
        transformer.transform(result_hash, problem, options)
        expect(result_hash[:date_string]).to eq('2024-10-26')
      end

      it 'does not convert when both conditions fail' do
        custom_fields = [
          { name: 'text_field', value: 'some string', type: 'text' }
        ]
        allow(problem).to receive(:custom_field_hash_v2).and_return(custom_fields)
        result_hash.clear
        transformer.transform(result_hash, problem, options)
        expect(result_hash[:text_field]).to eq('some string')
      end
    end
  end
end
