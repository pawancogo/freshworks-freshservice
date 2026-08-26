# frozen_string_literal: true

require 'rails_helper'

RSpec.describe RequestedItemValidation, type: :model do
  describe '#custom_fields_validation' do
    let(:item) { double('RequestedItem', loaned?: false, attributes: {}, item_fields: []) }
    let(:catalog_item) { double('Catalog::Item', loaned?: false) }
    let(:params) { ActionController::Parameters.new('custom_fields' => { 'cf_quantity_1' => 5 }) }
    let(:validator) do
      described_class.new(params, [], item, catalog_item, :update, true, false)
    end

    before do
      allow(Account).to receive(:current).and_return(double('Account', itam_powered_from_device42?: false))
      allow(item).to receive(:custom_fields_hash).with(strip_id: false, raw_lookup: true).and_return({})
      allow(catalog_item).to receive(:fs_visible_fields).and_return([])
    end

    it 'calls build_attributes_for_field_validation, merges with item custom_fields_hash, process_custom_validation with merged attrs, and add_custom_validation_errors when catalog_item is present and params include the custom_fields key' do
      failing_field = double('field', api_name: 'cf_quantity', field_options: { 'validation_error_message' => 'Must be > 0' })
      attributes = { 'cf_quantity_1' => 5 }

      allow(validator).to receive(:build_attributes_for_field_validation).with(catalog_item, params['custom_fields']).and_return(attributes)
      allow(validator).to receive(:process_custom_validation).with(catalog_item, attributes).and_return([failing_field])
      expect(validator).to receive(:add_custom_validation_errors).with([failing_field], catalog_item, support_portal: false)

      validator.send(:custom_fields_validation)
    end

    it 'does not call process_custom_validation when catalog_item is nil' do
      item_with_attrs = double('RequestedItem', loaned?: false, attributes: {}, item_fields: [])
      validator_nil_catalog = described_class.new(params, [], item_with_attrs, nil, :update, true, false)
      expect(validator_nil_catalog).not_to receive(:process_custom_validation)
      validator_nil_catalog.send(:custom_fields_validation)
    end

    it 'does not call process_custom_validation when the custom_fields string key is absent from params' do
      params_blank_cf = ActionController::Parameters.new({})
      item_with_attrs = double('RequestedItem', loaned?: false, attributes: {}, item_fields: [])
      validator_blank = described_class.new(params_blank_cf, [], item_with_attrs, catalog_item, :update, true, false)
      expect(params_blank_cf.key?('custom_fields')).to be false
      expect(validator_blank).not_to receive(:process_custom_validation)
      validator_blank.send(:custom_fields_validation)
    end

    it 'does not call process_custom_validation when params only have :custom_fields symbol key (string key required)' do
      params_symbol_only = { custom_fields: {} }
      item_with_attrs = double('RequestedItem', loaned?: false, attributes: {}, item_fields: [])
      validator_symbol = described_class.new(params_symbol_only, [], item_with_attrs, catalog_item, :update, true, false)
      expect(params_symbol_only.key?('custom_fields')).to be false
      expect(validator_symbol).not_to receive(:process_custom_validation)
      validator_symbol.send(:custom_fields_validation)
    end

    it 'calls process_custom_validation when the custom_fields string key is present with a nil value' do
      params_nil_cf = ActionController::Parameters.new('custom_fields' => nil)
      item_with_attrs = double('RequestedItem', loaned?: false, attributes: {}, item_fields: [])
      allow(item_with_attrs).to receive(:custom_fields_hash).with(strip_id: false, raw_lookup: true).and_return({})
      validator_nil_cf = described_class.new(params_nil_cf, [], item_with_attrs, catalog_item, :update, true, false)
      expect(validator_nil_cf).to receive(:build_attributes_for_field_validation).with(catalog_item, nil).and_return({})
      expect(validator_nil_cf).to receive(:process_custom_validation).with(catalog_item, {}).and_return([])

      validator_nil_cf.send(:custom_fields_validation)
    end

    it 'calls process_custom_validation when the custom_fields string key is present with an empty hash' do
      params_empty_cf = ActionController::Parameters.new('custom_fields' => {})
      item_with_attrs = double('RequestedItem', loaned?: false, attributes: {}, item_fields: [])
      allow(item_with_attrs).to receive(:custom_fields_hash).with(strip_id: false, raw_lookup: true).and_return({})
      validator_empty = described_class.new(params_empty_cf, [], item_with_attrs, catalog_item, :update, true, false)
      attributes = {}
      expect(validator_empty).to receive(:build_attributes_for_field_validation).with(catalog_item, {}).and_return(attributes)
      expect(validator_empty).to receive(:process_custom_validation).with(catalog_item, {}).and_return([])

      validator_empty.send(:custom_fields_validation)
    end

    it 'does not call add_custom_validation_errors when process_custom_validation returns empty' do
      attributes = { 'cf_quantity_1' => 5 }
      allow(validator).to receive(:build_attributes_for_field_validation).with(catalog_item, params['custom_fields']).and_return(attributes)
      allow(validator).to receive(:process_custom_validation).with(catalog_item, attributes).and_return([])
      expect(validator).not_to receive(:add_custom_validation_errors)
      validator.send(:custom_fields_validation)
    end

    it 'merges build_attributes with item custom_fields_hash and passes merged hash to process_custom_validation' do
      item_with_existing = double('RequestedItem', loaned?: false, attributes: {}, item_fields: [])
      allow(item_with_existing).to receive(:custom_fields_hash).with(strip_id: false, raw_lookup: true).and_return('cf_name_1' => 'John')
      validator_with_item = described_class.new(params, [], item_with_existing, catalog_item, :update, true, false)
      attributes = { 'cf_quantity_1' => 5 }
      merged_attrs = { 'cf_name_1' => 'John', 'cf_quantity_1' => 5 }

      allow(validator_with_item).to receive(:build_attributes_for_field_validation).with(catalog_item, params['custom_fields']).and_return(attributes)
      expect(validator_with_item).to receive(:process_custom_validation).with(catalog_item, merged_attrs).and_return([])

      validator_with_item.send(:custom_fields_validation)
    end

    it 'uses empty hash for requested_item_value_attributes when item is nil (create flow)' do
      validator_no_item = described_class.new(params, [], nil, catalog_item, :create, true, false)
      attributes = { 'cf_quantity_1' => 5 }

      allow(validator_no_item).to receive(:build_attributes_for_field_validation).with(catalog_item, params['custom_fields']).and_return(attributes)
      expect(validator_no_item).to receive(:process_custom_validation).with(catalog_item, attributes).and_return([])

      validator_no_item.send(:custom_fields_validation)
    end
  end

  describe '#validate_source_for_custom_validation?' do
    let(:catalog_item) { double('Catalog::Item', loaned?: false) }
    let(:params) { ActionController::Parameters.new('custom_fields' => {}) }

    it 'returns false when service_request is nil' do
      validator = described_class.new(params, [], nil, catalog_item, :create, service_request: nil)
      expect(validator.send(:validate_source_for_custom_validation?)).to be false
    end

    it 'returns false when service_request is from onboarding' do
      sr = double('ServiceRequest', onboarding?: true, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal])
      item = double('RequestedItem', loaned?: false, attributes: {}, item_fields: [])
      validator = described_class.new(params, [], item, catalog_item, :create, service_request: sr)
      expect(validator.send(:validate_source_for_custom_validation?)).to be false
    end

    it 'returns false when service_request is from journey' do
      sr = double('ServiceRequest', onboarding?: false, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:journey])
      item = double('RequestedItem', loaned?: false, attributes: {}, item_fields: [])
      validator = described_class.new(params, [], item, catalog_item, :create, service_request: sr)
      expect(validator.send(:validate_source_for_custom_validation?)).to be false
    end

    it 'returns true when service_request is from portal' do
      sr = double('ServiceRequest', onboarding?: false, source: TicketConstants::SOURCE_KEYS_BY_TOKEN[:portal])
      item = double('RequestedItem', loaned?: false, attributes: {}, item_fields: [])
      validator = described_class.new(params, [], item, catalog_item, :create, service_request: sr)
      expect(validator.send(:validate_source_for_custom_validation?)).to be true
    end
  end
end
