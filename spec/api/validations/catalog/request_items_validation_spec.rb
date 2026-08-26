# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Catalog::RequestItemsValidation, type: :model do
  describe '#custom_fields_validation' do
    let(:item) { double('Catalog::Item', display_id: 1, loaned?: false) }
    let(:requester) { double('Requester') }
    let(:params) { ActionController::Parameters.new('quantity' => 1, 'email' => 'a@b.com', 'custom_fields' => { 'cf_quantity_1' => 5 }) }

    before do
      allow_any_instance_of(described_class).to receive(:validate_params)
      allow_any_instance_of(described_class).to receive(:validate_requested_for)
      allow_any_instance_of(described_class).to receive(:parent_field_type)
      allow_any_instance_of(described_class).to receive(:child_item)
      allow_any_instance_of(described_class).to receive(:child_field_type)
    end

    it 'calls build_attributes_for_field_validation, process_custom_validation with attributes, and add_custom_validation_errors with item when custom_fields present' do
      validator = described_class.new(params, item, requester)
      failing_field = double('field', api_name: 'cf_quantity', field_options: { 'validation_error_message' => 'Must be > 0' })
      attributes = { 'cf_quantity_1' => 5 }

      allow(validator).to receive(:build_attributes_for_field_validation).with(item, params['custom_fields']).and_return(attributes)
      allow(validator).to receive(:process_custom_validation).with(item, attributes).and_return([failing_field])
      expect(validator).to receive(:add_custom_validation_errors).with([failing_field], item)

      validator.send(:custom_fields_validation)
    end

    it 'does not call process_custom_validation when custom_fields is absent' do
      params_without_cf = ActionController::Parameters.new('quantity' => 1, 'email' => 'a@b.com')
      validator = described_class.new(params_without_cf, item, requester)

      expect(validator).not_to receive(:process_custom_validation)
      validator.send(:custom_fields_validation)
    end

    it 'does not call add_custom_validation_errors when process_custom_validation returns empty' do
      validator = described_class.new(params, item, requester)
      attributes = { 'cf_quantity_1' => 5 }
      allow(validator).to receive(:build_attributes_for_field_validation).with(item, params['custom_fields']).and_return(attributes)
      allow(validator).to receive(:process_custom_validation).with(item, attributes).and_return([])

      expect(validator).not_to receive(:add_custom_validation_errors)
      validator.send(:custom_fields_validation)
    end
  end

  describe '#custom_fields_validation with child items' do
    let(:item) { double('Catalog::Item', display_id: 1, loaned?: false) }
    let(:requester) { double('Requester') }
    let(:params) do
      ActionController::Parameters.new(
        'quantity' => 1,
        'email' => 'a@b.com',
        'custom_fields' => {},
        'child_items' => [
          { 'service_item_id' => 10, 'custom_fields' => { 'cf_quantity_1' => 0 } }
        ]
      )
    end

    before do
      allow_any_instance_of(described_class).to receive(:validate_params)
      allow_any_instance_of(described_class).to receive(:validate_requested_for)
      allow_any_instance_of(described_class).to receive(:parent_field_type)
      allow_any_instance_of(described_class).to receive(:child_item)
      allow_any_instance_of(described_class).to receive(:child_field_type)
    end

    it 'for each child calls build_attributes_for_field_validation, process_custom_validation with attributes, and add_custom_validation_errors with item, is_child_item and child_index' do
      validator = described_class.new(params, item, requester)
      child_item = double('Catalog::Item', display_id: 10)
      failing_field = double('field', api_name: 'cf_quantity', field_options: { 'validation_error_message' => 'Must be > 0' })
      child_attributes = { 'cf_quantity_1' => 0 }

      allow(validator).to receive(:build_attributes_for_field_validation).with(item, {}).and_return({})
      allow(validator).to receive(:process_custom_validation).with(item, {}).and_return([])
      allow(Catalog::Item).to receive(:find_by).with(display_id: 10).and_return(child_item)
      allow(validator).to receive(:build_attributes_for_field_validation).with(child_item, { 'cf_quantity_1' => 0 }).and_return(child_attributes)
      allow(validator).to receive(:process_custom_validation).with(child_item, child_attributes).and_return([failing_field])
      expect(validator).to receive(:add_custom_validation_errors).with([failing_field], child_item, is_child_item: true, child_index: 0)

      validator.send(:custom_fields_validation)
    end

    it 'does not call add_custom_validation_errors for child when process_custom_validation returns empty for that child' do
      validator = described_class.new(params, item, requester)
      child_item = double('Catalog::Item', display_id: 10)
      child_attributes = { 'cf_quantity_1' => 0 }

      allow(validator).to receive(:build_attributes_for_field_validation).with(item, {}).and_return({})
      allow(validator).to receive(:process_custom_validation).with(item, {}).and_return([])
      allow(Catalog::Item).to receive(:find_by).with(display_id: 10).and_return(child_item)
      allow(validator).to receive(:build_attributes_for_field_validation).with(child_item, { 'cf_quantity_1' => 0 }).and_return(child_attributes)
      allow(validator).to receive(:process_custom_validation).with(child_item, child_attributes).and_return([])

      expect(validator).not_to receive(:add_custom_validation_errors)
      validator.send(:custom_fields_validation)
    end
  end
end
