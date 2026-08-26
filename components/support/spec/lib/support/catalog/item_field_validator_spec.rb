# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Support::Catalog::ItemsFieldValidator do
  describe '#valid?' do
    context 'when field_type is custom_text' do
      context 'when length of value is less than 255' do
        it 'returns true' do
          field = double('field', field_type: 'custom_text', requester_can_edit?: true, dependent?: false, field_options: {})
          value = 'xcvbnm'
          field_name = 'ExampleFieldName'
          validator = Support::Catalog::ItemsFieldValidator.new(field: field, value: value, field_name: field_name, max_byte_validation_enabled: true)
          expect(validator.valid?).to eq(true)
        end
      end

      context 'when length of value is more than 255' do
        it 'returns false' do
          field = double('field', field_type: 'custom_text', requester_can_edit?: false, dependent?: false, field_options: {})
          value = 'A' * 260
          field_name = 'ExampleFieldName'

          validator = Support::Catalog::ItemsFieldValidator.new(field: field, value: value, field_name: field_name, max_byte_validation_enabled: true)
          expect(validator.valid?).to eq(false)
        end
      end
    end

    context 'when field_type is custom_paragraph' do
      context 'when length of value is less than 65536' do
        it 'returns true' do
          field = double('field', field_type: 'custom_paragraph', requester_can_edit?: true, dependent?: false, field_options: {})
          value = 'xcvbnm'
          field_name = 'ExampleFieldName'

          validator = Support::Catalog::ItemsFieldValidator.new(field: field, value: value, field_name: field_name, max_byte_validation_enabled: true)
          expect(validator.valid?).to eq(true)
        end
      end

      context 'when length of value is more than 65536' do
        it 'returns false' do
          field = double('field', field_type: 'custom_paragraph', requester_can_edit?: false, dependent?: false, field_options: {})
          value = 'A' * 66536
          field_name = 'ExampleFieldName'

          validator = Support::Catalog::ItemsFieldValidator.new(field: field, value: value, field_name: field_name, max_byte_validation_enabled: true)
          expect(validator.valid?).to eq(false)
        end
      end
    end
  end

  describe '#attachment_field_validation_errors' do
    let(:catalog_items) { instance_double('CatalogItemsRelation') }

    before do
      allow(Account).to receive(:current).and_return(double('Account', catalog_items: catalog_items))
    end

    it 'returns nil when requested_item_values is blank' do
      expect(described_class.attachment_field_validation_errors(params: {})).to be_nil
      expect(described_class.attachment_field_validation_errors(params: { requested_item_values: {} })).to be_nil
    end

    it 'returns attachment validation errors for the item' do
      catalog_item = instance_double('Catalog::Item')
      att_field = instance_double('Catalog::ItemFormField', attachment_field?: true)
      non_att_field = instance_double('Catalog::ItemFormField', attachment_field?: false)
      allow(catalog_item).to receive(:flat_fields).and_return([att_field, non_att_field])
      allow(catalog_items).to receive(:find_by).with(id: 42).and_return(catalog_item)

      errors_obj = double('Errors', full_messages: ['Custom field attachments is invalid'], any?: true)
      allow(::Catalog::RequestItemsFieldValidation).to receive(:new).and_wrap_original do |_orig, field_request_params, fields, default_field_names, support_portal, options|
        expect(field_request_params).to be_a(ActionController::Parameters)
        expect(field_request_params.permit!).to be_a(ActionController::Parameters)
        expect(fields).to eq([att_field])
        expect(default_field_names).to eq([])
        expect(support_portal).to eq(true)
        expect(options).to eq({ journey_validator: true, attachments: [11, 12] })
        instance_double('Catalog::RequestItemsFieldValidation', valid?: false, errors: errors_obj)
      end

      params = {
        requested_item_values: {
          133 => { item_id: '42', requested_item_value_attributes: { cf_attachment: [1] } }
        },
        attachments: { 133 => '11,12' }
      }

      result = described_class.attachment_field_validation_errors(params: params)
      expect(result).to eq([['Custom field attachments is invalid']])
    end

    it 'continues processing other items when one raises' do
      catalog_item = instance_double('Catalog::Item')
      att_field = instance_double('Catalog::ItemFormField', attachment_field?: true)
      allow(catalog_item).to receive(:flat_fields).and_return([att_field])

      errors_obj = double('Errors', full_messages: ['Custom field attachments is invalid'], any?: true)
      validator = instance_double('Catalog::RequestItemsFieldValidation', valid?: false, errors: errors_obj)
      allow(::Catalog::RequestItemsFieldValidation).to receive(:new).and_return(validator)

      allow(catalog_items).to receive(:find_by) do |id:|
        raise 'boom' if id == 999
        catalog_item
      end
      allow(Rails.logger).to receive(:info)

      params = {
        requested_item_values: {
          133 => { item_id: 42, requested_item_value_attributes: { cf_attachment: [1] } },
          134 => { item_id: 999, requested_item_value_attributes: { cf_attachment: [1] } }
        },
        attachments: { 133 => '11,12', 134 => '1,2' }
      }

      result = described_class.attachment_field_validation_errors(params: params)
      expect(result).to eq([['Custom field attachments is invalid']])
      expect(Rails.logger).to have_received(:info).with(/Attachment field validation error: boom/)
    end

    it 'parses default attachments from attachments params' do
      expect(described_class.send(:default_attachments_from, { attachments: { 133 => '' } }, item_display_id: 133)).to eq([])
      expect(described_class.send(:default_attachments_from, { attachments: { 133 => '1,2,03' } }, item_display_id: 133)).to eq([1, 2, 3])
    end

    it 'extracts requested item id from hash and ActionController::Parameters' do
      expect(described_class.send(:extract_requested_item_id, { item_id: 12 })).to eq(12)
      expect(described_class.send(:extract_requested_item_id, { 'item_id' => 13 })).to eq(13)
      expect(described_class.send(:extract_requested_item_id, ActionController::Parameters.new('item_id' => 14))).to eq(14)
      expect(described_class.send(:extract_requested_item_id, 'nope')).to be_nil
    end

    it 'wraps requested_item_value_attributes in ActionController::Parameters' do
      params = described_class.send(:requested_item_value_attributes_params, { requested_item_value_attributes: { a: 1 } })
      expect(params).to be_a(ActionController::Parameters)
      expect(params['a']).to eq(1)

      already = ActionController::Parameters.new(a: 1)
      params2 = described_class.send(:requested_item_value_attributes_params, { requested_item_value_attributes: already })
      expect(params2).to eq(already)
    end

    it 'returns [] from validate_attachment_fields_for_item_values when there is nothing to validate' do
      expect(described_class.send(:validate_attachment_fields_for_item_values, nil, default_attachments: [])).to eq([])

      allow(catalog_items).to receive(:find_by).with(id: 42).and_return(nil)
      expect(described_class.send(:validate_attachment_fields_for_item_values, { item_id: 42 }, default_attachments: [])).to eq([])

      catalog_item = instance_double('Catalog::Item', flat_fields: [])
      allow(catalog_items).to receive(:find_by).with(id: 42).and_return(catalog_item)
      expect(described_class.send(:validate_attachment_fields_for_item_values, { item_id: 42 }, default_attachments: [])).to eq([])
    end

    it 'returns [] when validator is valid or errors are blank' do
      catalog_item = instance_double('Catalog::Item')
      att_field = instance_double('Catalog::ItemFormField', attachment_field?: true)
      allow(catalog_item).to receive(:flat_fields).and_return([att_field])
      allow(catalog_items).to receive(:find_by).with(id: 42).and_return(catalog_item)

      allow(::Catalog::RequestItemsFieldValidation).to receive(:new).and_return(
        instance_double('Catalog::RequestItemsFieldValidation', valid?: true, errors: double('Errors', any?: false))
      )
      expect(described_class.send(:validate_attachment_fields_for_item_values, { item_id: 42, requested_item_value_attributes: {} }, default_attachments: [])).to eq([])

      allow(::Catalog::RequestItemsFieldValidation).to receive(:new).and_return(
        instance_double('Catalog::RequestItemsFieldValidation', valid?: false, errors: double('Errors', any?: false))
      )
      expect(described_class.send(:validate_attachment_fields_for_item_values, { item_id: 42, requested_item_value_attributes: {} }, default_attachments: [])).to eq([])
    end
  end
end
