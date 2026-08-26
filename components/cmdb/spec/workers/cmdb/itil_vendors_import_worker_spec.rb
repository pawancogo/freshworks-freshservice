# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Cmdb::ItilVendorsImportWorker, type: :worker do
  setup :activate_authlogic
  include Cmdb::VendorHelper

  let(:params) { { user_id: @agent.id, vendors: { fields: {} } } }
  let(:worker) { described_class.new(params) }
  let(:vendor_form) { @account.vendor_form }

  let(:dropdown_field_attributes) do
    {
      id: SecureRandom.hex(18),
      label: 'Test Dropdown',
      name: 'cf_custom_dropdown',
      type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown],
      column_name: 'cf_number01',
      account_id: @account.id,
      form_id: vendor_form.id,
      position: 1,
      default: false
    }
  end

  let(:text_field_attributes) do
    {
      id: SecureRandom.hex(18),
      label: 'Test Text',
      name: 'cf_custom_text',
      type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_text],
      column_name: 'cf_str01',
      account_id: @account.id,
      form_id: vendor_form.id,
      position: 2,
      default: false
    }
  end

  before_all do
    RequestStore.clear!
  end

  before(:each) do
    @account.reload
    login_admin
    worker.instance_variable_set(:@account, @account)
    worker.instance_variable_set(:@data_hash, { 'custom_field' => {} })
  end

  describe '#process_custom_field_value' do
    let(:mock_choice1) { double(id: 1, value: 'First Choice') }
    let(:mock_choice2) { double(id: 2, value: 'Second Choice') }
    let(:mock_choice3) { double(id: 3, value: 'Third Choice') }
    let(:mock_choices) { [mock_choice1, mock_choice2, mock_choice3] }

    let(:dropdown_field) do
      field = Itil::VendorFormField.new(
        dropdown_field_attributes.merge(
          choices: [
            ['First Choice', 'First Choice'],
            ['Second Choice', 'Second Choice'],
            ['Third Choice', 'Third Choice']
          ]
        )
      )
      vendor_form.fields.push(field)
      vendor_form.save!
      allow(field).to receive(:choices).and_return(mock_choices)
      field
    end

    let(:text_field) do
      field = Itil::VendorFormField.new(text_field_attributes)
      vendor_form.fields.push(field)
      vendor_form.save!
      vendor_form.fields.find { |f| f.name == 'cf_custom_text' }
    end

    context 'when field is a dropdown' do
      it 'returns choice id when value matches choice display name exactly' do
        result = worker.send(:process_custom_field_value, dropdown_field, 'First Choice')
        expect(result).to eq(mock_choice1.id)
      end

      it 'returns nil when value does not match case-sensitively' do
        result = worker.send(:process_custom_field_value, dropdown_field, 'FIRST CHOICE')
        expect(result).to be_nil
      end

      it 'returns nil when value matches choice display name with different case' do
        result = worker.send(:process_custom_field_value, dropdown_field, 'first choice')
        expect(result).to be_nil
      end

      it 'returns choice id when value has whitespace and matches display name' do
        result = worker.send(:process_custom_field_value, dropdown_field, '  First Choice  ')
        expect(result).to eq(mock_choice1.id)
      end

      it 'returns nil when no match is found' do
        result = worker.send(:process_custom_field_value, dropdown_field, 'Non-existent Choice')
        expect(result).to be_nil
      end

      it 'returns nil when value is an integer id that does not match' do
        non_existent_id = 99999
        result = worker.send(:process_custom_field_value, dropdown_field, non_existent_id)
        expect(result).to be_nil
      end

      it 'returns nil for empty string value' do
        result = worker.send(:process_custom_field_value, dropdown_field, '')
        expect(result).to be_nil
      end

      it 'returns nil for whitespace-only value' do
        result = worker.send(:process_custom_field_value, dropdown_field, '   ')
        expect(result).to be_nil
      end

      it 'returns nil for nil value' do
        result = worker.send(:process_custom_field_value, dropdown_field, nil)
        expect(result).to be_nil
      end
    end

    context 'when field is not a dropdown' do
      it 'returns value as-is for text field' do
        result = worker.send(:process_custom_field_value, text_field, 'Some Text Value')
        expect(result).to eq('Some Text Value')
      end

      it 'returns numeric value as-is' do
        numeric_field = Itil::VendorFormField.new(
          id: SecureRandom.hex(18),
          label: 'Test Number',
          name: 'cf_custom_big_number',
          type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_big_number],
          column_name: 'cf_bigint01',
          account_id: @account.id,
          form_id: @account.vendor_form.id,
          position: 3
        )
        result = worker.send(:process_custom_field_value, numeric_field, '12345')
        expect(result).to eq('12345')
      end

      it 'returns checkbox value as-is' do
        checkbox_field = Itil::VendorFormField.new(
          id: SecureRandom.hex(18),
          label: 'Test Checkbox',
          name: 'cf_custom_checkbox',
          type: Itil::VendorFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_checkbox],
          column_name: 'cf_boolean01',
          account_id: @account.id,
          form_id: @account.vendor_form.id,
          position: 4
        )
        result = worker.send(:process_custom_field_value, checkbox_field, '1')
        expect(result).to eq('1')
      end
    end
  end

  describe '#load_custom_fields' do
    let(:mock_test_choice) { double(id: 10, value: 'Test Choice') }
    let(:mock_test_choices) { [mock_test_choice] }

    before(:each) do
      dropdown_field = Itil::VendorFormField.new(
        dropdown_field_attributes.merge(choices: [['Test Choice', 'Test Choice']])
      )
      text_field = Itil::VendorFormField.new(text_field_attributes)
      vendor_form.fields.push(dropdown_field, text_field)
      vendor_form.save!
      allow(@account.vendor_form).to receive(:custom_fields).and_wrap_original do |method|
        fields = method.call
        fields.each do |field|
          if field.name == 'cf_custom_dropdown'
            allow(field).to receive(:field_type).and_return(:custom_dropdown)
            allow(field).to receive(:choices).and_return(mock_test_choices)
          end
        end
        fields
      end
      dropdown_field_obj = @account.vendor_form.custom_fields.find { |f| f.name == 'cf_custom_dropdown' }
      text_field_obj = @account.vendor_form.custom_fields.find { |f| f.name == 'cf_custom_text' }
      expect(dropdown_field_obj).not_to be_nil
      expect(text_field_obj).not_to be_nil
      @dropdown_field_position = dropdown_field_obj.position.to_s
      @text_field_position = text_field_obj.position.to_s
      @dropdown_field = dropdown_field_obj
      @text_field = text_field_obj
    end

    context 'when processing dropdown fields' do
      it 'converts display name to choice id' do
        row = [mock_test_choice.value, '', 'Some Text']
        fields = { @dropdown_field_position => '0' }
        worker.send(:load_custom_fields, row, fields)
        expect(worker.instance_variable_get(:@data_hash)['custom_field']['cf_custom_dropdown']).to eq(mock_test_choice.id)
      end
    end

    context 'when processing non-dropdown fields' do
      it 'stores value as-is for text fields' do
        expect(@text_field.field_type).not_to eq(:custom_dropdown)
        row = ['Some Text Value', '', '']
        fields = { @text_field_position => '0' }
        worker.send(:load_custom_fields, row, fields)
        expect(worker.instance_variable_get(:@data_hash)['custom_field']['cf_custom_text']).to eq('Some Text Value')
      end
    end

    context 'when field mapping is missing' do
      it 'skips fields that are not mapped' do
        row = %w[Value1 Value2]
        fields = { '1' => '0' }
        worker.send(:load_custom_fields, row, fields)
        expect(worker.instance_variable_get(:@data_hash)['custom_field']).not_to have_key('cf_custom_text')
      end

      it 'skips fields with blank mapping' do
        row = %w[Value1 Value2]
        fields = { '1' => '', '2' => nil }
        worker.send(:load_custom_fields, row, fields)
        expect(worker.instance_variable_get(:@data_hash)['custom_field']).to be_empty
      end

      it 'skips fields with empty string mapping' do
        row = %w[Value1 Value2]
        fields = { '1' => '   ', '2' => '' }
        worker.send(:load_custom_fields, row, fields)
        expect(worker.instance_variable_get(:@data_hash)['custom_field']).to be_empty
      end
    end

    context 'when CSV value is blank' do

      it 'skips fields with blank CSV values' do
        row = ['', '', 'Valid Value']
        fields = { @dropdown_field_position => '0', @text_field_position => '1' }
        worker.send(:load_custom_fields, row, fields)
        expect(worker.instance_variable_get(:@data_hash)['custom_field']).not_to have_key('cf_custom_dropdown')
        expect(worker.instance_variable_get(:@data_hash)['custom_field']).not_to have_key('cf_custom_text')
      end

      it 'skips fields with nil CSV values' do
        row = [nil, 'Valid Value']
        fields = { @dropdown_field_position => '0' }
        worker.send(:load_custom_fields, row, fields)
        expect(worker.instance_variable_get(:@data_hash)['custom_field']).not_to have_key('cf_custom_dropdown')
      end

      it 'skips fields with whitespace-only CSV values' do
        row = ['   ', 'Valid Value']
        fields = { @text_field_position => '0' }
        worker.send(:load_custom_fields, row, fields)
        expect(worker.instance_variable_get(:@data_hash)['custom_field']).not_to have_key('cf_custom_text')
      end
    end
  end
end
