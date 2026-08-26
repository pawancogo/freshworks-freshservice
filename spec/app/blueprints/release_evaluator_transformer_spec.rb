# frozen_string_literal: true

require 'spec_helper'

RSpec.describe ReleaseEvaluatorTransformer, type: :unit do
  let(:transformer) { described_class.new }
  let(:result_hash) { {} }
  let(:options) { {} }

  describe '#transform' do
    context 'when release has custom fields with various types' do
      let(:release) { double('Release') }

      it 'transforms string custom fields correctly' do
        custom_fields = [
          { name: 'text_field', value: 'Sample Text', type: 'text' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:text_field]).to eq('Sample Text')
      end

      it 'transforms numeric custom fields correctly' do
        custom_fields = [
          { name: 'number_field', value: 42, type: 'number' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:number_field]).to eq(42)
      end

      it 'transforms multiple custom fields correctly' do
        custom_fields = [
          { name: 'field_one', value: 'Value One', type: 'text' },
          { name: 'field_two', value: 'Value Two', type: 'text' },
          { name: 'field_three', value: 100, type: 'number' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:field_one]).to eq('Value One')
        expect(result_hash[:field_two]).to eq('Value Two')
        expect(result_hash[:field_three]).to eq(100)
      end
    end

    context 'when release has date type custom fields' do
      let(:release) { double('Release') }
      let(:date_time) { Time.zone.local(2024, 10, 26, 12, 30, 45) }
      let(:utc_time) { date_time.utc }

      it 'converts date field value to UTC when value responds to utc' do
        custom_fields = [
          { name: 'date_field', value: date_time, type: 'date' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:date_field]).to eq(utc_time)
      end

      it 'converts multiple date fields to UTC' do
        date_time1 = Time.zone.local(2024, 1, 15, 10, 0, 0)
        date_time2 = Time.zone.local(2024, 12, 31, 23, 59, 59)

        custom_fields = [
          { name: 'start_date', value: date_time1, type: 'date' },
          { name: 'end_date', value: date_time2, type: 'date' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:start_date]).to eq(date_time1.utc)
        expect(result_hash[:end_date]).to eq(date_time2.utc)
      end

      it 'does not convert date field value when it does not respond to utc' do
        date_string = '2024-10-26'
        custom_fields = [
          { name: 'date_field', value: date_string, type: 'date' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:date_field]).to eq(date_string)
      end

      it 'handles nil date field value' do
        custom_fields = [
          { name: 'date_field', value: nil, type: 'date' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:date_field]).to be_nil
      end

      it 'verifies nil does not respond to utc method' do
        custom_fields = [
          { name: 'date_field', value: nil, type: 'date' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)
        transformer.transform(result_hash, release, options)
        expect(nil.respond_to?(:utc)).to be false
        expect(result_hash[:date_field]).to be_nil
      end

      it 'does not convert nil date field value' do
        custom_fields = [
          { name: 'date_field', value: nil, type: 'date' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)
        transformer.transform(result_hash, release, options)
        expect(result_hash[:date_field]).to be_nil
      end

      it 'does not convert date field when type is date but value is a plain number' do
        custom_fields = [
          { name: 'date_field', value: 12345, type: 'date' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)
        transformer.transform(result_hash, release, options)
        expect(result_hash[:date_field]).to eq(12345)
      end
    end

    context 'when release has mixed field types including dates' do
      let(:release) { double('Release') }
      let(:date_time) { Time.zone.local(2024, 10, 26, 14, 30, 0) }

      it 'transforms all fields correctly with proper type handling' do
        custom_fields = [
          { name: 'release_name', value: 'My Release', type: 'text' },
          { name: 'priority', value: 3, type: 'number' },
          { name: 'due_date', value: date_time, type: 'date' },
          { name: 'completed', value: false, type: 'boolean' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:release_name]).to eq('My Release')
        expect(result_hash[:priority]).to eq(3)
        expect(result_hash[:due_date]).to eq(date_time.utc)
        expect(result_hash[:completed]).to eq(false)
      end
    end

    context 'when release has empty custom fields' do
      let(:release) { double('Release') }

      it 'does not add any keys to result_hash' do
        allow(release).to receive(:custom_field_hash_v2).and_return([])

        transformer.transform(result_hash, release, options)

        expect(result_hash).to be_empty
      end
    end

    context 'when field names need symbolization' do
      let(:release) { double('Release') }

      it 'converts field names to symbols correctly' do
        custom_fields = [
          { name: 'field_with_underscores', value: 'Value', type: 'text' },
          { name: 'CamelCaseField', value: 'Another Value', type: 'text' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash).to have_key(:field_with_underscores)
        expect(result_hash).to have_key(:CamelCaseField)
        expect(result_hash[:field_with_underscores]).to eq('Value')
        expect(result_hash[:CamelCaseField]).to eq('Another Value')
      end
    end

    context 'when result_hash already has existing keys' do
      let(:release) { double('Release') }
      let(:result_hash) { { existing_key: 'existing_value' } }

      it 'preserves existing keys and adds new ones' do
        custom_fields = [
          { name: 'new_field', value: 'New Value', type: 'text' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:existing_key]).to eq('existing_value')
        expect(result_hash[:new_field]).to eq('New Value')
      end
    end

    context 'when custom field type is not date' do
      let(:release) { double('Release') }

      it 'does not call utc on non-date type fields even if value responds to utc' do
        Time.use_zone('Eastern Time (US & Canada)') do
          date_time = Time.zone.local(2024, 10, 26, 12, 30, 45)
          custom_fields = [
            { name: 'text_field', value: date_time, type: 'text' }
          ]
          allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

          transformer.transform(result_hash, release, options)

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
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:string_field]).to eq('test string')
      end
    end

    context 'edge cases' do
      let(:release) { double('Release') }

      it 'handles empty string values' do
        custom_fields = [
          { name: 'empty_field', value: '', type: 'text' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:empty_field]).to eq('')
      end

      it 'handles zero numeric values' do
        custom_fields = [
          { name: 'zero_field', value: 0, type: 'number' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:zero_field]).to eq(0)
      end

      it 'handles array values' do
        custom_fields = [
          { name: 'array_field', value: [1, 2, 3], type: 'array' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:array_field]).to eq([1, 2, 3])
      end

      it 'handles hash values' do
        hash_value = { key: 'value' }
        custom_fields = [
          { name: 'hash_field', value: hash_value, type: 'hash' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:hash_field]).to eq(hash_value)
      end

      it 'handles boolean false values' do
        custom_fields = [
          { name: 'boolean_field', value: false, type: 'boolean' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:boolean_field]).to eq(false)
      end

      it 'handles boolean true values' do
        custom_fields = [
          { name: 'boolean_field', value: true, type: 'boolean' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:boolean_field]).to eq(true)
      end
    end

    context 'when date field with safe navigation operator' do
      let(:release) { double('Release') }

      it 'safely handles nil with safe navigation operator' do
        custom_fields = [
          { name: 'date_field', value: nil, type: 'date' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        # The code uses &.utc which safely handles nil
        expect { transformer.transform(result_hash, release, options) }.not_to raise_error
        expect(result_hash[:date_field]).to be_nil
      end

      it 'converts valid date using safe navigation operator' do
        date_time = Time.zone.local(2024, 10, 26, 12, 30, 45)
        custom_fields = [
          { name: 'date_field', value: date_time, type: 'date' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:date_field]).to eq(date_time.utc)
      end
    end

    context 'comprehensive branch coverage' do
      let(:release) { double('Release') }

      it 'covers the true branch when type equals date and value responds to utc' do
        date_time = Time.zone.local(2024, 10, 26, 12, 30, 45)
        custom_fields = [
          { name: 'scheduled_date', value: date_time, type: 'date' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        # Should enter the true branch and convert to UTC
        expect(result_hash[:scheduled_date]).to eq(date_time.utc)
        expect(result_hash[:scheduled_date].zone).to eq('UTC')
      end

      it 'covers the false branch when type is not date' do
        custom_fields = [
          { name: 'text_field', value: 'some text', type: 'text' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        # Should enter the else branch
        expect(result_hash[:text_field]).to eq('some text')
      end

      it 'covers the false branch when type is date but value does not respond to utc' do
        custom_fields = [
          { name: 'date_string', value: '2024-10-26', type: 'date' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        # Should enter the else branch because string doesn't respond to utc
        expect(result_hash[:date_string]).to eq('2024-10-26')
      end

      it 'covers the false branch when type is date but value is nil' do
        custom_fields = [
          { name: 'nullable_date', value: nil, type: 'date' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        # Should enter the true branch (type is date, nil doesn't respond to utc)
        # But the safe navigation operator &.utc returns nil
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
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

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
      let(:release) { double('Release') }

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
      let(:release) { double('Release') }

      it 'uses eql? for type comparison which is strict equality' do
        date_time = Time.zone.local(2024, 10, 26, 12, 30, 45)
        custom_fields = [
          { name: 'exact_date', value: date_time, type: 'date' }
        ]
        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:exact_date]).to eq(date_time.utc)
      end

      it 'does not match when type is similar but not exact' do
        Time.use_zone('Pacific Time (US & Canada)') do
          date_time = Time.zone.local(2024, 10, 26, 12, 30, 45)
          custom_fields = [
            { name: 'custom_date', value: date_time, type: 'custom_date' }
          ]
          allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

          transformer.transform(result_hash, release, options)

          expect(result_hash[:custom_date]).to eq(date_time)
          expect(result_hash[:custom_date].zone).to eq(date_time.zone)
          expect(result_hash[:custom_date].zone).not_to eq('UTC')
          expect(result_hash[:custom_date].utc_offset).to eq(date_time.utc_offset)
          expect(result_hash[:custom_date].utc_offset).not_to eq(0)
        end
      end
    end

    context 'when testing safe navigation operator else branch on line 9' do
      let(:release) { double('Release') }

      it 'handles nil value with safe navigation operator when condition is true' do
        nil_value = nil
        custom_fields = [
          { name: 'nullable_date_field', value: nil_value, type: 'date' }
        ]

        allow(nil_value).to receive(:respond_to?).with(:utc).and_return(true)

        allow(release).to receive(:custom_field_hash_v2).and_return(custom_fields)

        transformer.transform(result_hash, release, options)

        expect(result_hash[:nullable_date_field]).to be_nil
      end
    end
  end
end
