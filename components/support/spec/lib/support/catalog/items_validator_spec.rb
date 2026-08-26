# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Support::Catalog::ItemsValidator do
  include Catalog::ItemHelper

  def create_catalog_item_with_custom_fields(field_types: [])
    category = create_service_category
    item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    item_fields = field_types.map { |type| get_field({ type: type, required: true }) }
    item_fields << get_field({ type: :custom_date_time, date_only: true })
    item_fields << get_field({ type: :custom_date_time, date_only: false })
    item.fields = item_fields
    item.save
    item
  end

  describe '#valid?' do
    context 'when all custom fields are valid' do
      it 'returns true' do
        @agent.make_current
        item = create_catalog_item_with_custom_fields(field_types: [:custom_text, :custom_paragraph])
        fields = item.custom_fields.map { |field| { name: field.name, value: 'random text' } }
        fields.pop
        params = {
          responses: [
            {
              intent_meta: {
                service_item_id: item.id,
                fields: fields
              }
            }
          ]
        }
        validator = Support::Catalog::ItemsValidator.new(item: item, params: params)
        expect(validator.valid?).to eq(true)
      end
    end

    context 'when some custom fields are invalid' do
      it 'returns false' do
        @agent.make_current
        item = create_catalog_item_with_custom_fields(field_types: [:custom_text, :custom_paragraph])
        fields = item.custom_fields.map { |field| { name: field.name, value: 'random text' } }
        fields.pop
        # Simulate an invalid field by setting up a validator that returns false
        allow_any_instance_of(Support::Catalog::ItemsFieldValidator).to receive(:valid?).and_return(false)
        params = {
          responses: [
            {
              intent_meta: {
                service_item_id: item.id,
                fields: fields
              }
            }
          ]
        }
        validator = Support::Catalog::ItemsValidator.new(item: item, params: params)
        expect(validator.valid?).to eq(false)
      end
    end
  end

  describe 'attachment field validation' do
    let(:item) { instance_double('Catalog::Item', display_id: 133, custom_fields: [], additional_items: []) }
    let(:params) { { requested_item_values: { '133' => { 'requested_item_value_attributes' => {} } } } }
    let(:account) { instance_double('Account') }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:service_catalog_custom_validation?).and_return(false)
      allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(true)
      allow(account).to receive(:itsm_sr_new_fields?).and_return(true)
      allow(account).to receive(:support_v2?).and_return(true)
    end

    it 'calls attachment field validator when enabled' do
      allow(Support::Catalog::ItemsFieldValidator).to receive(:attachment_field_validation_errors).and_return(nil)
      validator = described_class.new(item: item, params: params)
      expect(validator.valid?).to eq(true)
      expect(Support::Catalog::ItemsFieldValidator).to have_received(:attachment_field_validation_errors).with(params: params)
    end

    it 'adds attachment errors to @errors when present' do
      allow(Support::Catalog::ItemsFieldValidator).to receive(:attachment_field_validation_errors).and_return([['Custom field attachments is invalid']])
      validator = described_class.new(item: item, params: params)
      expect(validator.valid?).to eq(false)
      expect(validator.errors).to eq(['Custom field attachments is invalid'])
    end

    it 'does not call attachment field validator when not enabled' do
      allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
      allow(Support::Catalog::ItemsFieldValidator).to receive(:attachment_field_validation_errors)
      validator = described_class.new(item: item, params: params)
      expect(validator.valid?).to eq(true)
      expect(Support::Catalog::ItemsFieldValidator).not_to have_received(:attachment_field_validation_errors)
    end

    it 'memoizes attachment_field_validation_enabled? result' do
      validator = described_class.new(item: item, params: params)
      expect(account).to receive(:features_included?).with(:formula_attachment_fields).once.and_return(true)
      expect(account).to receive(:itsm_sr_new_fields?).once.and_return(true)
      expect(account).to receive(:support_v2?).once.and_return(true)
      2.times { validator.send(:attachment_field_validation_enabled?) }
    end
  end

  describe 'custom validation' do
    let(:item) { instance_double('Catalog::Item', display_id: 30, id: 30, custom_fields: [], additional_items: []) }
    let(:params) do
      {
        requested_item_values: {
          '30' => {
            'item_id' => '30',
            'selected' => true,
            'requested_item_value_attributes' => ActionController::Parameters.new('cf_custom_text_1' => 'test')
          }
        }
      }
    end
    let(:account) { instance_double('Account') }

    before do
      allow(Account).to receive(:current).and_return(account)
      allow(account).to receive(:features_included?).with(:formula_attachment_fields).and_return(false)
      allow(account).to receive(:support_v2?).and_return(true)
    end

    it 'does not call ValidationEvaluator when service_catalog_custom_validation is disabled' do
      allow(account).to receive(:service_catalog_custom_validation?).and_return(false)
      expect(FormService::Expression::Evaluators::ValidationEvaluator).not_to receive(:call)

      validator = described_class.new(item: item, params: params)
      validator.valid?
    end

    it 'does not call ValidationEvaluator when support_v2 is disabled' do
      allow(account).to receive(:service_catalog_custom_validation?).and_return(true)
      allow(account).to receive(:support_v2?).and_return(false)
      expect(FormService::Expression::Evaluators::ValidationEvaluator).not_to receive(:call)

      validator = described_class.new(item: item, params: params)
      validator.valid?
    end

    it 'calls ValidationEvaluator when service_catalog_custom_validation is enabled' do
      allow(account).to receive(:service_catalog_custom_validation?).and_return(true)
      allow(FormService::Expression::Evaluators::ValidationEvaluator).to receive(:call).and_return([])

      validator = described_class.new(item: item, params: params)
      expect(validator.valid?).to eq(true)
      expect(FormService::Expression::Evaluators::ValidationEvaluator).to have_received(:call)
    end

    # Classification: Medium Importance
    # Type: Edge Case
    # Scenario: Custom validation fails for a field with no owning catalog item (_parent_form nil)
    # Impact: Avoids corrupt item_field_name_error keys; errors still surface in API-style @errors
    it 'does not push to item_field_name_error when field has no _parent_form' do
      orphan_field = double(
        'field',
        name: 'cf_custom_text_1',
        field_options: { 'validation_error_message' => 'Orphan field error' }
      )
      allow(orphan_field).to receive(:try).with(:_parent_form).and_return(nil)
      allow(account).to receive(:service_catalog_custom_validation?).and_return(true)
      allow(FormService::Expression::Evaluators::ValidationEvaluator).to receive(:call).and_return([orphan_field])

      validator = described_class.new(item: item, params: params)
      expect(validator.valid?).to eq(false)
      expect(validator.item_field_name_error).to eq({})
      expect(validator.errors).to include(
        hash_including(field: 'cf_custom_text_1', code: 'invalid_value', meta: { type: 'inline' })
      )
    end

    it 'returns false and adds errors when custom validation fails' do
      failing_field = double(
        'field',
        name: 'cf_custom_text_1',
        field_options: { 'validation_error_message' => 'Must be a number' }
      )
      allow(failing_field).to receive(:try).with(:_parent_form).and_return(item)
      allow(account).to receive(:service_catalog_custom_validation?).and_return(true)
      allow(FormService::Expression::Evaluators::ValidationEvaluator).to receive(:call).and_return([failing_field])

      validator = described_class.new(item: item, params: params)
      expect(validator.valid?).to eq(false)
      expect(validator.item_field_name_error).to eq(
        '30' => [
          { error_key: 'cf_custom_text_1', error_value: :custom_validation, field_name: 'cf_custom_text_1' }
        ]
      )
      expect(validator.errors).to include(
        hash_including(
          field: 'cf_custom_text_1',
          message: 'Must be a number',
          code: 'invalid_value',
          meta: { type: 'inline' }
        )
      )
    end

    it 'uses child_items_N_field format with item_id and field_name in meta for child item errors' do
      main_item = instance_double('Catalog::Item', display_id: 30, id: 30, custom_fields: [], additional_items: [])
      child_item = instance_double('Catalog::Item', display_id: 29, id: 29, custom_fields: [], additional_items: [])
      allow(main_item).to receive(:additional_items).and_return([child_item])

      params_with_child = {
        requested_item_values: {
          '30' => { 'item_id' => '30', 'selected' => true, 'requested_item_value_attributes' => ActionController::Parameters.new({}) },
          '29' => { 'item_id' => '29', 'selected' => true, 'requested_item_value_attributes' => ActionController::Parameters.new('cf_custom_text_1' => 'bad') }
        }
      }

      failing_field = double(
        'field',
        api_name: 'cf_custom_text_1',
        name: 'cf_custom_text_1',
        field_options: { 'validation_error_message' => 'Error for child field' }
      )
      allow(failing_field).to receive(:try).with(:_parent_form).and_return(child_item)
      allow(account).to receive(:service_catalog_custom_validation?).and_return(true)
      allow(FormService::Expression::Evaluators::ValidationEvaluator).to receive(:call).and_return([], [failing_field])

      validator = described_class.new(item: main_item, params: params_with_child)
      expect(validator.valid?).to eq(false)
      expect(validator.item_field_name_error).to eq(
        '29' => [
          {
            error_key: 'child_items_0_cf_custom_text_1',
            error_value: :custom_validation,
            field_name: 'cf_custom_text_1'
          }
        ]
      )
      expect(validator.errors).to include(
        hash_including(
          field: 'child_items_0_cf_custom_text_1',
          message: 'Error for child field',
          code: 'invalid_value',
          meta: { type: 'inline', item_id: 29, field_name: 'cf_custom_text_1' }
        )
      )
    end

    it 'skips child items that are not selected' do
      main_item = instance_double('Catalog::Item', display_id: 30, id: 30, custom_fields: [], additional_items: [])
      child_item = instance_double('Catalog::Item', display_id: 29, id: 29, custom_fields: [], additional_items: [])
      allow(main_item).to receive(:additional_items).and_return([child_item])

      params_with_unselected_child = {
        requested_item_values: {
          '30' => { 'item_id' => '30', 'selected' => true, 'requested_item_value_attributes' => ActionController::Parameters.new({}) },
          '29' => { 'item_id' => '29', 'selected' => false, 'requested_item_value_attributes' => ActionController::Parameters.new('cf_custom_text_1' => 'bad') }
        }
      }

      allow(account).to receive(:service_catalog_custom_validation?).and_return(true)
      expect(FormService::Expression::Evaluators::ValidationEvaluator).to receive(:call).once.and_return([])

      validator = described_class.new(item: main_item, params: params_with_unselected_child)
      expect(validator.valid?).to eq(true)
    end

    it 'returns empty hash when requested_item_values for item is blank' do
      item = instance_double('Catalog::Item', display_id: 99, id: 99, custom_fields: [], additional_items: [])
      params = { requested_item_values: { 'other_item' => { 'selected' => true } } }
      allow(Account).to receive(:current).and_return(instance_double('Account', service_catalog_custom_validation?: false))

      validator = described_class.new(item: item, params: params)
      expect(validator.send(:custom_attributes_for_item, item)).to eq({})
    end
  end
end
