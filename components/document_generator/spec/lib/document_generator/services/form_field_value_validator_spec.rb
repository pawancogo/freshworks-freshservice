# frozen_string_literal: true

require 'rails_helper'

RSpec.describe DocumentGenerator::Services::FormFieldValueValidator, type: :unit do
  let(:resolved_properties) { {} }
  let(:requested_item) { nil }
  let(:requested_doc) { nil }

  describe '.validate_and_save' do
    it 'calls instance method validate_and_save' do
      instance = double('FormFieldValueValidator')
      allow(described_class).to receive(:new).and_return(instance)
      allow(instance).to receive(:validate_and_save).and_return({})
      described_class.validate_and_save({}, double, double)
      expect(instance).to have_received(:validate_and_save)
    end
  end

  describe '.transform_and_validate' do
    it 'calls instance method transform_and_validate' do
      instance = double('FormFieldValueValidator')
      allow(described_class).to receive(:new).and_return(instance)
      allow(instance).to receive(:transform_and_validate).and_return({})
      described_class.transform_and_validate({}, [])
      expect(instance).to have_received(:transform_and_validate)
    end
  end

  describe '#initialize' do
    it 'initializes instance variables' do
      validator = described_class.new(resolved_properties, requested_item, requested_doc)
      expect(validator.instance_variable_get(:@resolved_properties)).to eq({})
      expect(validator.instance_variable_get(:@requested_item)).to be_nil
      expect(validator.instance_variable_get(:@requested_doc)).to be_nil
      expect(validator.errors).to be_a(ActiveModel::Errors)
    end

    it 'handles nil resolved_properties' do
      validator = described_class.new(nil)
      expect(validator.instance_variable_get(:@resolved_properties)).to eq({})
    end
  end

  describe '#validate_and_save' do
    it 'returns resolved_properties when should_validate? is false' do
      validator = described_class.new(resolved_properties)
      expect(validator.validate_and_save).to eq({})
    end

    it 'returns resolved_properties when form_fields are blank' do
      requested_item = double('RequestedItem', item: double('Item', document_template: double('DocumentTemplate', form: double('Form', fields: []))))
      requested_doc = double('RequestedDocument')
      validator = described_class.new({ 'key' => 'value' }, requested_item, requested_doc)
      expect(validator.validate_and_save).to eq({ 'key' => 'value' })
    end

    it 'validates and saves when all conditions are met' do
      form_field = double('FormField', name: 'cf_text', type: 1, required: false)
      form = double('Form', fields: [form_field])
      doc_template = double('DocumentTemplate', form: form)
      item = double('Item', document_template: doc_template)
      requested_item = double('RequestedItem', item: item)
      requested_doc = double('RequestedDocument')
      allow(requested_doc).to receive(:placeholder_meta).and_return({})
      allow(requested_doc).to receive(:placeholder_meta=)
      allow(requested_doc).to receive(:assign_attributes)
      validator = described_class.new({ 'cf_text' => 'value' }, requested_item, requested_doc)
      allow(validator).to receive(:transform_and_validate).and_return({ 'cf_text' => 'value' })
      result = validator.validate_and_save
      expect(result).to eq({ 'cf_text' => 'value' })
    end
  end

  describe '#transform_and_validate' do
    let(:resolved_properties) { {} }
    let(:validator) { described_class.new(resolved_properties) }

    context 'when resolved_properties is empty' do
      it 'returns empty hash' do
        result = validator.transform_and_validate([])
        expect(result).to eq({})
      end
    end

    it 'handles all field types and validation errors' do
      stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 1 => :text, 2 => :dropdown, 8 => :number, 13 => :decimal, 7 => :date_time, 5 => :checkbox, 20 => :lookup })
      date_account = double('Account')
      allow(Account).to receive(:current).and_return(date_account)
      allow(date_account).to receive(:date_type).with(:short_account_date).and_return('%d-%m-%Y')
      handler_module = Module.new do
        def validate_lookup_field_value(*args); true; end
      end
      stub_const('LookupFields::HandlerMethods', handler_module)
      allow(LookupFields::ViewHandler).to receive(:get_datasource_value).and_return('Lookup Value')
      choice1 = double('Choice', id: '1', value: 'Option A')
      choice2 = double('Choice', id: '2', value: 'Option B')
      fields = [
        double('Field', name: 'cf_text', type: 1),
        double('Field', name: 'cf_dropdown', type: 2, choices: [choice1, choice2]),
        double('Field', name: 'cf_number', type: 8),
        double('Field', name: 'cf_decimal', type: 13),
        double('Field', name: 'cf_date', type: 7),
        double('Field', name: 'cf_checkbox', type: 5),
        double('Field', name: 'cf_lookup', type: 20, field_options: { 'data_source' => 1 })
      ]
      validator.instance_variable_set(:@resolved_properties, {
        'cf_text' => 'text',
        'cf_dropdown' => '1',
        'cf_number' => '123',
        'cf_decimal' => '123.45',
        'cf_date' => '2024-01-15',
        'cf_checkbox' => 'true',
        'cf_lookup' => '123'
      })
      validator.instance_variable_set(:@form_fields, fields)
      result = validator.transform_and_validate
      expect(result['cf_text']).to eq('text')
      expect(result['cf_dropdown']).to eq('Option A')
      expect(result['cf_number']).to eq(123)
      expect(result['cf_decimal']).to be_a(BigDecimal)
      expect(result['cf_date']).to be_a(String)
      expect(result['cf_date']).to eq('15-01-2024')
      expect(result['cf_checkbox']).to eq(false)
      expect(result['cf_lookup']).to eq('Lookup Value')
    end

    context 'when errors object is provided' do
      let(:field) { double('Field', name: 'cf_number_field', type: 8, required: false) }
      let(:form_fields) { [field] }

      it 'adds validation error when value fails validation' do
        resolved_properties['cf_number_field'] = 'not_a_number'

        allow(I18n).to receive(:t).with(
          'js_translations.document_template.field_value_type_mismatch',
          hash_including(:field_name, :field_type, :value)
        ).and_return('Validation error message')

        result = validator.transform_and_validate(form_fields)

        expect(result['cf_number_field']).to eq('')
        expect(validator.errors).not_to be_empty
      end
    end

    context 'when errors object is nil' do
      let(:field) { double('Field', name: 'cf_text_field', type: 1, required: false) }
      let(:form_fields) { [field] }
      let(:validator) { described_class.new(resolved_properties, form_fields, nil) }

      it 'does not raise error when adding validation error' do
        resolved_properties['cf_text_field'] = 'Test'

        expect { validator.transform_and_validate(form_fields) }.not_to raise_error
        result = validator.transform_and_validate(form_fields)
        expect(result['cf_text_field']).to eq('Test')
      end
    end

    context 'error handling' do
      let(:field) { double('Field', name: 'cf_text_field', type: 1, required: false) }
      let(:form_fields) { [field] }

      it 'logs error and returns nil on conversion exception' do
        resolved_properties['cf_text_field'] = 'Test'

        allow(validator).to receive(:convert_to_field_type).and_raise(StandardError.new('Conversion error'))
        allow(Rails.logger).to receive(:error)

        result = validator.transform_and_validate(form_fields)

        expect(result['cf_text_field']).to eq("")
        expect(Rails.logger).to have_received(:error).with(/FormFieldValueValidator: Failed to convert .*: Conversion error/)
      end
    end
  end

  describe '#validate_mandatory_fields' do
    it 'validates required fields' do
      field = double('Field', name: 'cf_required', required: true, type: 1)
      stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 1 => :text })
      validator = described_class.new({ 'cf_required' => '' })
      validator.instance_variable_set(:@form_fields, [field])
      validator.send(:validate_mandatory_fields)
      expect(validator.errors).not_to be_empty
    end

    it 'adds mandatory field error when required field value is blank (nil or empty)' do
      field = double('Field', name: 'cf_required', required: true, type: 1)
      stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 1 => :text })
      validator = described_class.new({ 'cf_required' => nil })
      validator.instance_variable_set(:@form_fields, [field])
      validator.send(:validate_mandatory_fields)
      expect(validator.errors[:mandatory_field_missing]).not_to be_empty
      expect(validator.errors[:mandatory_field_missing].first).to include('cf_required')
    end

    it 'adds mandatory field error when property is a hash with blank value key' do
      field = double('Field', name: 'cf_required', required: true, type: 1)
      stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 1 => :text })
      validator = described_class.new({ 'cf_required' => { 'value' => '' } })
      validator.instance_variable_set(:@form_fields, [field])
      validator.send(:validate_mandatory_fields)
      expect(validator.errors[:mandatory_field_missing]).not_to be_empty
      expect(validator.errors[:mandatory_field_missing].first).to include('cf_required')
    end

    it 'adds mandatory field error when property hash has nil value' do
      field = double('Field', name: 'cf_required', required: true, type: 1)
      stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 1 => :text })
      validator = described_class.new({ 'cf_required' => { 'value' => nil } })
      validator.instance_variable_set(:@form_fields, [field])
      validator.send(:validate_mandatory_fields)
      expect(validator.errors[:mandatory_field_missing]).not_to be_empty
    end

    it 'does not add error when property hash has a present value' do
      field = double('Field', name: 'cf_required', required: true, type: 1)
      stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 1 => :text })
      validator = described_class.new({ 'cf_required' => { 'value' => 'some text' } })
      validator.instance_variable_set(:@form_fields, [field])
      validator.send(:validate_mandatory_fields)
      expect(validator.errors[:mandatory_field_missing]).to be_empty
    end
  end

  describe '#preserve_table_and_html_placeholders' do
    it 'preserves placeholders not in form_fields' do
      validator = described_class.new({ 'table_key' => { 'type' => 'table' }, 'html_key' => { 'type' => 'html_table' }, 'other' => 'value' })
      validator.instance_variable_set(:@form_fields, [double('Field', name: 'cf_text')])
      result = validator.send(:preserve_table_and_html_placeholders, {})
      expect(result['table_key']).to eq({ 'type' => 'table' })
      expect(result['html_key']).to eq({ 'type' => 'html_table' })
      expect(result['other']).to be_nil
    end
  end

  describe '#table_placeholder? and #html_placeholder?' do
    it 'checks for table and html_table types' do
      validator = described_class.new({})
      expect(validator.send(:table_placeholder?, { 'type' => 'table' })).to be_truthy
      expect(validator.send(:html_placeholder?, { 'type' => 'html_table' })).to be_truthy
      expect(validator.send(:table_placeholder?, 'not_hash')).to be_falsey
    end
  end

  describe '#save_validated_properties' do
    it 'saves to placeholder_meta and flexifield' do
      requested_doc = double('RequestedDocument')
      allow(requested_doc).to receive(:placeholder_meta).and_return({})
      allow(requested_doc).to receive(:placeholder_meta=)
      allow(requested_doc).to receive(:assign_attributes)
      form = double('Form', fields: [])
      document_template = double('DocumentTemplate', form: form)
      requested_item = double('RequestedItem', item: double('Item', document_template: document_template))
      validator = described_class.new({}, requested_item, requested_doc)
      validator.send(:save_validated_properties, { 'key' => 'value' })
      expect(requested_doc).to have_received(:placeholder_meta=).with({ resolved_properties: { 'key' => 'value' } })
    end
  end

  describe '#save_to_flexifield' do
    let(:requested_doc) { double('RequestedDocument', assign_attributes: nil) }
    let(:form_fields) { [] }
    let(:form) { double('Form', fields: form_fields) }
    let(:document_template) { double('DocumentTemplate', form: form) }
    let(:item) { double('Item', document_template: document_template) }
    let(:requested_item) { double('RequestedItem', item: item) }

    it 'returns early when validated_props is blank' do
      validator = described_class.new({}, requested_item, requested_doc)
      expect(requested_doc).not_to receive(:assign_attributes)
      validator.send(:save_to_flexifield, nil)
      validator.send(:save_to_flexifield, {})
    end

    it 'returns early when form is blank' do
      allow(document_template).to receive(:form).and_return(nil)
      validator = described_class.new({}, requested_item, requested_doc)
      expect(requested_doc).not_to receive(:assign_attributes)
      validator.send(:save_to_flexifield, { 'cf_text' => 'value' })
    end

    it 'uses value as-is for non-dropdown non-lookup fields' do
      form_fields = [double('Field', name: 'cf_text', type: 1)]
      allow(form).to receive(:fields).and_return(form_fields)
      stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 1 => :text })
      validator = described_class.new({ 'cf_text' => 'resolved' }, requested_item, requested_doc)
      validator.send(:save_to_flexifield, { 'cf_text' => 'transformed value' })
      expect(requested_doc).to have_received(:assign_attributes).with({ 'cf_text' => 'transformed value' })
    end

    it 'uses raw_value id for dropdown/lookup when resolved_properties has hash with id' do
      lookup_field = double('Field', name: 'cf_lookup', type: 20)
      form_fields = [lookup_field]
      allow(form).to receive(:fields).and_return(form_fields)
      stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 20 => :lookup })
      validator = described_class.new({ 'cf_lookup' => "42"}, requested_item, requested_doc)
      validator.send(:save_to_flexifield, { 'cf_lookup' => 'Display' })
      expect(requested_doc).to have_received(:assign_attributes).with({ 'cf_lookup' => 42 })
    end

    it 'uses transformed value for dropdown/lookup when resolved_properties value is not a hash' do
      dropdown_field = double('Field', name: 'cf_dropdown', type: 2)
      form_fields = [dropdown_field]
      allow(form).to receive(:fields).and_return(form_fields)
      stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 2 => :dropdown })
      validator = described_class.new({ 'cf_dropdown' => 'sample-uuid' }, requested_item, requested_doc)
      validator.send(:save_to_flexifield, { 'cf_dropdown' => 'Choice 1' })
      expect(requested_doc).to have_received(:assign_attributes).with({ 'cf_dropdown' => 'sample-uuid' })
    end

    it 'builds flexifield_props for mixed field types and calls assign_attributes' do
      text_field = double('Field', name: 'cf_text', type: 1)
      lookup_field = double('Field', name: 'cf_lookup', type: 20)
      form_fields = [text_field, lookup_field]
      allow(form).to receive(:fields).and_return(form_fields)
      stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 1 => :text, 20 => :lookup })
      validator = described_class.new(
        { 'cf_text' => 'hello', 'cf_lookup' => { 'id' => "10", 'value' => 'Location', 'type' => 'lookup' } },
        requested_item,
        requested_doc
      )
      validator.send(:save_to_flexifield, { 'cf_text' => 'hello', 'cf_lookup' => 'Location' })
      expect(requested_doc).to have_received(:assign_attributes).with({ 'cf_text' => 'hello', 'cf_lookup' => 10 })
    end

    it 'assigns nil for lookup when raw_value is nil or blank (does not persist 0)' do
      lookup_field = double('Field', name: 'cf_lookup', type: 20)
      form_fields = [lookup_field]
      allow(form).to receive(:fields).and_return(form_fields)
      stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 20 => :lookup })
      validator = described_class.new({ 'cf_lookup' => nil }, requested_item, requested_doc)
      validator.send(:save_to_flexifield, { 'cf_lookup' => '' })
      expect(requested_doc).to have_received(:assign_attributes).with({ 'cf_lookup' => nil })
    end

    it 'calls parse_date_for_db for date_time fields and stores date in ISO yyyy-mm-dd format' do
      date_field = double('Field', name: 'cf_start_date', type: 7)
      allow(form).to receive(:fields).and_return([date_field])
      stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 7 => :date_time })
      account = double('Account')
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:date_type).with(:short_account_date).and_return('%d-%m-%Y')
      validator = described_class.new({ 'cf_start_date' => '2024-01-15' }, requested_item, requested_doc)
      # validated_props carries the account-formatted string produced by convert_to_date
      validator.send(:save_to_flexifield, { 'cf_start_date' => '15-01-2024' })
      expect(requested_doc).to have_received(:assign_attributes).with({ 'cf_start_date' => '2024-01-15' })
    end

    it 'stores nil in flexifield for date_time field when validated value is blank' do
      date_field = double('Field', name: 'cf_start_date', type: 7)
      allow(form).to receive(:fields).and_return([date_field])
      stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 7 => :date_time })
      validator = described_class.new({ 'cf_start_date' => '' }, requested_item, requested_doc)
      validator.send(:save_to_flexifield, { 'cf_start_date' => '' })
      expect(requested_doc).to have_received(:assign_attributes).with({ 'cf_start_date' => nil })
    end
  end

  describe '#flexifield_id_value' do
    let(:validator) { described_class.new({}) }

    it 'returns nil when raw_value is nil' do
      expect(validator.send(:flexifield_id_value, nil, :integer)).to be_nil
    end

    it 'returns nil when raw_value is empty string' do
      expect(validator.send(:flexifield_id_value, '', :integer)).to be_nil
    end

    it 'returns nil when hash has blank id' do
      expect(validator.send(:flexifield_id_value, { 'id' => nil, 'value' => 'X' }, :integer)).to be_nil
      expect(validator.send(:flexifield_id_value, { 'id' => '', 'value' => 'X' }, :integer)).to be_nil
    end

    it 'returns integer id when raw_value is present' do
      expect(validator.send(:flexifield_id_value, { 'id' => '42', 'value' => 'Location' }, :integer)).to eq(42)
      expect(validator.send(:flexifield_id_value, 42, :integer)).to eq(42)
    end

    it 'returns value as-is for :as_is id_type when present' do
      expect(validator.send(:flexifield_id_value, { 'id' => 'uuid-1', 'value' => 'A' }, :as_is)).to eq('uuid-1')
    end
  end

  describe '#parse_date_string' do
    let(:validator) { described_class.new({}) }

    it 'returns a Date when given a parseable date string' do
      result = validator.send(:parse_date_string, '2024-01-15')
      expect(result).to be_a(Date)
      expect(result).to eq(Date.new(2024, 1, 15))
    end

    it 'returns nil when value is blank' do
      expect(validator.send(:parse_date_string, nil)).to be_nil
      expect(validator.send(:parse_date_string, '')).to be_nil
    end

    it 'returns nil when value length is 4 or less' do
      expect(validator.send(:parse_date_string, '2024')).to be_nil
    end

    it 'falls back to DateTime.parse when Time.zone.parse returns nil' do
      allow(Time.zone).to receive(:parse).with('15-Jan-2024').and_return(nil)
      allow(DateTime).to receive(:parse).with('15-Jan-2024').and_return(DateTime.new(2024, 1, 15))

      result = validator.send(:parse_date_string, '15-Jan-2024')
      expect(result).to eq(Date.new(2024, 1, 15))
    end

    it 'returns nil when string is unparseable (DateTime.parse would raise ArgumentError)' do
      expect(validator.send(:parse_date_string, 'not-a-date')).to be_nil
      expect(validator.send(:parse_date_string, 'xyz')).to be_nil
      expect(validator.send(:parse_date_string, 'invalid')).to be_nil
    end

    it 'returns nil when Time.zone.parse returns nil and DateTime.parse raises' do
      allow(Time.zone).to receive(:parse).with('garbage').and_return(nil)
      expect(validator.send(:parse_date_string, 'garbage')).to be_nil
    end

    it 'returns nil for non-string value via TypeError rescue' do
      result = validator.send(:parse_date_string, :'2024-06-01')
      expect(result).to be_nil
    end

    it 'returns nil when both Time.zone.parse and DateTime.parse return nil' do
      allow(Time.zone).to receive(:parse).and_return(nil)
      allow(DateTime).to receive(:parse).and_return(nil)

      expect(validator.send(:parse_date_string, '12345')).to be_nil
    end
  end

  describe '#format_date_for_document' do
    let(:validator) { described_class.new({}) }
    let(:sample_date) { Date.new(2024, 1, 15) }

    it 'formats using Account short_account_date strftime pattern' do
      account = double('Account')
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:date_type).with(:short_account_date).and_return('%d-%m-%Y')

      expect(validator.send(:format_date_for_document, sample_date)).to eq('15-01-2024')
    end

    it 'raises NoMethodError when date is nil' do
      account = double('Account')
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:date_type).with(:short_account_date).and_return('%d-%m-%Y')

      expect { validator.send(:format_date_for_document, nil) }.to raise_error(NoMethodError)
    end

    it 'raises TypeError when Account.current is nil (strftime(nil))' do
      allow(Account).to receive(:current).and_return(nil)

      expect { validator.send(:format_date_for_document, sample_date) }.to raise_error(TypeError)
    end

    it 'raises TypeError when short_account_date format is nil' do
      account = double('Account')
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:date_type).with(:short_account_date).and_return(nil)

      expect { validator.send(:format_date_for_document, sample_date) }.to raise_error(TypeError)
    end

    it 'returns empty string when short_account_date format is blank (strftime(""))' do
      account = double('Account')
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:date_type).with(:short_account_date).and_return('')

      expect(validator.send(:format_date_for_document, sample_date)).to eq('')
    end
  end

  describe '#convert_to_date' do
    let(:validator) { described_class.new({}) }

    before do
      account = double('Account')
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:date_type).with(:short_account_date).and_return('%d-%m-%Y')
    end

    it 'formats Date via format_date_for_document (account short_account_date)' do
      date = Date.new(2024, 6, 15)
      expect(validator.send(:convert_to_date, date)).to eq('15-06-2024')
    end

    it 'raises NoMethodError when underlying date resolves to nil (nil input, non-date type, blank string)' do
      expect { validator.send(:convert_to_date, nil) }.to raise_error(NoMethodError)
      expect { validator.send(:convert_to_date, 123) }.to raise_error(NoMethodError)
      expect { validator.send(:convert_to_date, '') }.to raise_error(NoMethodError)
    end

    it 'formats parseable ISO date string as localized account string' do
      result = validator.send(:convert_to_date, '2024-01-15')
      expect(result).to be_a(String)
      expect(result).to eq('15-01-2024')
    end

    it 'normalizes Time to application timezone before formatting (not UTC)' do
      time_utc = Time.utc(2024, 1, 1, 5, 0, 0)
      Time.use_zone('Eastern Time (US & Canada)') do
        result = validator.send(:convert_to_date, time_utc)
        expect(result).to eq('01-01-2024')
      end
    end

    it 'normalizes DateTime to application timezone before formatting (not UTC)' do
      dt = DateTime.new(2024, 1, 1, 0, 0, 0, '+0')
      Time.use_zone('Eastern Time (US & Canada)') do
        result = validator.send(:convert_to_date, dt)
        expect(result).to eq('31-12-2023')
      end
    end

    it 'yields the same formatted string for aligned string vs Time instants' do
      Time.use_zone('Eastern Time (US & Canada)') do
        from_string = validator.send(:convert_to_date, '2024-01-01 00:00:00')
        from_time   = validator.send(:convert_to_date, Time.utc(2024, 1, 1, 5, 0, 0))
        expect(from_string).to eq('01-01-2024')
        expect(from_time).to eq('01-01-2024')
        expect(from_string).to eq(from_time)
      end
    end

    it 'yields the same formatted string near timezone boundary for string vs Time input' do
      Time.use_zone('Eastern Time (US & Canada)') do
        from_string = validator.send(:convert_to_date, '2023-12-31 23:00:00')
        from_time   = validator.send(:convert_to_date, Time.utc(2024, 1, 1, 4, 0, 0))
        expect(from_string).to eq('31-12-2023')
        expect(from_time).to eq('31-12-2023')
        expect(from_string).to eq(from_time)
      end
    end
  end

  describe '#extract_field_value' do
    it 'returns raw_value as-is when resolved_properties use plain values (no hash)' do
      validator = described_class.new({})
      expect(validator.send(:extract_field_value, 'SR-218', :text)).to eq('SR-218')
      expect(validator.send(:extract_field_value, '6', :lookup)).to eq('6')
      expect(validator.send(:extract_field_value, '1', :dropdown)).to eq('1')
      expect(validator.send(:extract_field_value, 'true', :checkbox)).to eq('true')
    end

    it 'returns raw_value when value is not a hash' do
      validator = described_class.new({})
      expect(validator.send(:extract_field_value, 'Mon, 19 Jan, 2026', :date_time)).to eq('Mon, 19 Jan, 2026')
      expect(validator.send(:extract_field_value, '4', :number)).to eq('4')
    end

    it 'extracts id from hash for lookup/dropdown when raw_value is a hash' do
      validator = described_class.new({})
      expect(validator.send(:extract_field_value, { 'id' => 10, 'value' => 'Location' }, :lookup)).to eq(10)
      expect(validator.send(:extract_field_value, { 'id' => '1', 'value' => 'Option A' }, :dropdown)).to eq('1')
    end

    it 'extracts value from hash for other field types when raw_value is a hash' do
      validator = described_class.new({})
      expect(validator.send(:extract_field_value, { 'value' => 'Some text' }, :text)).to eq('Some text')
    end
  end

  describe '#convert_to_dropdown' do
    it 'returns choice display value when choice id is valid' do
      choice = double('Choice', id: '1', value: 'Option A')
      field = double('Field', name: 'cf_dropdown', choices: [choice])
      validator = described_class.new({})
      result = validator.send(:convert_to_dropdown, '1', field, 'cf_dropdown')
      expect(result).to eq('Option A')
    end

    it 'returns empty string and adds error when choice id is invalid' do
      choice = double('Choice', id: '1', value: 'Option A')
      field = double('Field', name: 'cf_dropdown', choices: [choice])
      validator = described_class.new({})
      result = validator.send(:convert_to_dropdown, '999', field, 'cf_dropdown')
      expect(result).to eq('')
      expect(validator.errors[:invalid_dropdown]).not_to be_empty
    end

    it 'returns nil when value is blank' do
      field = double('Field', choices: [double('Choice', id: 1, value: 'A')])
      validator = described_class.new({})
      expect(validator.send(:convert_to_dropdown, '', field, 'cf_dropdown')).to be_nil
      expect(validator.send(:convert_to_dropdown, nil, field, 'cf_dropdown')).to be_nil
    end

    it 'returns nil when choices are blank' do
      field = double('Field', name: 'cf_dropdown', choices: [])
      validator = described_class.new({})
      expect(validator.send(:convert_to_dropdown, '1', field, 'cf_dropdown')).to be_nil
    end
  end

  describe '#find_dropdown_choice' do
    let(:choices) do
      [
        double('Choice', id: '1', value: 'Option A'),
        double('Choice', id: '2', value: 'Option B')
      ]
    end

    it 'finds choice by string id' do
      validator = described_class.new({})
      choice = validator.send(:find_dropdown_choice, '1', choices)
      expect(choice).to be_present
      expect(choice.value).to eq('Option A')
    end

    it 'returns nil when choice id is not found' do
      validator = described_class.new({})
      expect(validator.send(:find_dropdown_choice, '99', choices)).to be_nil
    end

    it 'returns nil when value is nil or blank' do
      validator = described_class.new({})
      expect(validator.send(:find_dropdown_choice, nil, choices)).to be_nil
      expect(validator.send(:find_dropdown_choice, '  ', choices)).to be_nil
    end

    it 'returns nil when choices are blank' do
      validator = described_class.new({})
      expect(validator.send(:find_dropdown_choice, '1', [])).to be_nil
    end
  end

  describe '#add_invalid_dropdown_error' do
    it 'adds error message to errors' do
      validator = described_class.new({})
      validator.send(:add_invalid_dropdown_error, 'cf_dropdown')
      expect(validator.errors[:invalid_dropdown]).not_to be_empty
      expect(validator.errors[:invalid_dropdown].first).to include('cf_dropdown')
      expect(validator.errors[:invalid_dropdown].first).to include('Invalid dropdown choice')
    end
  end

  describe '#parse_date_for_db' do
    let(:validator) { described_class.new({}) }

    context 'when formatted_date_str is blank' do
      it 'returns nil for nil input' do
        expect(validator.send(:parse_date_for_db, nil)).to be_nil
      end

      it 'returns nil for empty string' do
        expect(validator.send(:parse_date_for_db, '')).to be_nil
      end

      it 'returns nil for whitespace-only string' do
        expect(validator.send(:parse_date_for_db, '   ')).to be_nil
      end
    end

    context 'when Account.current is nil' do
      it 'raises TypeError because time_format resolves to nil and strptime receives nil format' do
        allow(Account).to receive(:current).and_return(nil)
        expect { validator.send(:parse_date_for_db, '15-01-2024') }.to raise_error(TypeError)
      end
    end

    context 'when time_format is blank' do
      it 'raises TypeError when date_type returns nil' do
        account = double('Account')
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:date_type).with(:short_account_date).and_return(nil)
        expect { validator.send(:parse_date_for_db, '15-01-2024') }.to raise_error(TypeError)
      end

      it 'raises ArgumentError when date_type returns empty string (strptime with blank format)' do
        account = double('Account')
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:date_type).with(:short_account_date).and_return('')
        expect { validator.send(:parse_date_for_db, '15-01-2024') }.to raise_error(ArgumentError)
      end
    end

    context 'with non-US account format (%d-%m-%Y)' do
      before do
        account = double('Account')
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:date_type).with(:short_account_date).and_return('%d-%m-%Y')
      end

      it 'converts dd-mm-yyyy formatted string to ISO yyyy-mm-dd' do
        expect(validator.send(:parse_date_for_db, '15-01-2024')).to eq('2024-01-15')
      end

      it 'correctly handles end-of-month dates' do
        expect(validator.send(:parse_date_for_db, '31-12-2023')).to eq('2023-12-31')
      end
    end

    context 'with US account format (%m-%d-%Y)' do
      before do
        account = double('Account')
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:date_type).with(:short_account_date).and_return('%m-%d-%Y')
      end

      it 'converts mm-dd-yyyy formatted string to ISO yyyy-mm-dd' do
        expect(validator.send(:parse_date_for_db, '01-15-2024')).to eq('2024-01-15')
      end
    end

    context 'with Japan account format (%Y-%m-%d)' do
      before do
        account = double('Account')
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:date_type).with(:short_account_date).and_return('%Y-%m-%d')
      end

      it 'converts yyyy-mm-dd formatted string back to ISO yyyy-mm-dd unchanged' do
        expect(validator.send(:parse_date_for_db, '2024-01-15')).to eq('2024-01-15')
      end
    end

    context 'when the date string does not match the time_format' do
      before do
        account = double('Account')
        allow(Account).to receive(:current).and_return(account)
        allow(account).to receive(:date_type).with(:short_account_date).and_return('%d-%m-%Y')
      end

      it 'raises ArgumentError for a completely invalid string' do
        expect { validator.send(:parse_date_for_db, 'not-a-date') }.to raise_error(ArgumentError)
      end

      it 'raises ArgumentError when format is mismatched (US date given to non-US parser)' do
        # '01-15-2024' parsed as dd-mm-yyyy gives month 15 which is invalid
        expect { validator.send(:parse_date_for_db, '01-15-2024') }.to raise_error(ArgumentError)
      end
    end
  end

  describe 'transform_and_validate with plain resolved_properties format' do
    it 'transforms dropdown to display value and lookup to display value (plain string ids)' do
      stub_const('DocumentTemplateForm::TYPE_TO_NAME', { 2 => :dropdown, 20 => :lookup })
      handler_module = Module.new { def validate_lookup_field_value(*args); true; end }
      stub_const('LookupFields::HandlerMethods', handler_module)
      allow(LookupFields::ViewHandler).to receive(:get_datasource_value).and_return('Customer Name')
      choice = double('Choice', id: '6', value: 'Credit Card')
      dropdown_field = double('Field', name: 'cf_payment_method', type: 2, choices: [choice])
      lookup_field = double('Field', name: 'cf_customer', type: 20, field_options: { 'data_source' => 1 })
      validator = described_class.new({
        'cf_payment_method' => '6',
        'cf_customer' => '6'
      })
      result = validator.transform_and_validate([dropdown_field, lookup_field])
      expect(result['cf_payment_method']).to eq('Credit Card')
      expect(result['cf_customer']).to eq('Customer Name')
    end
  end
end
