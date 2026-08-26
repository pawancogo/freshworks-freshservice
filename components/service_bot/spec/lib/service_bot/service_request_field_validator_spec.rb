# frozen_string_literal: true
require 'spec_helper'

RSpec.describe ServiceBot::ServiceRequestFieldValidator do
  include Catalog::ItemHelper
  def create_catalog_item_with_custom_fields(field_types: [])
    category = create_service_category
    item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published])
    item_fields = field_types.map { |type| get_field({type: type, required: true }) }
    item_fields << get_field({type: :custom_date_time, date_only: true })
    item_fields << get_field({type: :custom_date_time, date_only: false })
    item.fields = item_fields
    item.save
    item
  end

  describe '#valid?' do
    context 'when item is visible to user' do
      context 'when all mandatory fields passed' do
        context 'when number of passed and required fields are equal' do
          it 'returns true' do
            @agent.make_current
            item = create_catalog_item_with_custom_fields(field_types: [:custom_text, :custom_paragraph])
            fields = item.mandatory_fields.map { |field| {name: field.name, value: '2023-07-20'} }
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
            expect(ServiceBot::ServiceRequestFieldValidator.new(params: params).valid?).to eq(true)
          end
        end
      end
      context 'when mandatory fields are not passed' do
        it 'returns false' do
          @agent.make_current
          item = create_catalog_item_with_custom_fields(field_types: [:custom_text, :custom_paragraph])
          fields = item.mandatory_fields.map { |field| {name: field.name, value: 'random text'} }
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
          expect(ServiceBot::ServiceRequestFieldValidator.new(params: params).valid?).to eq(false)
        end
      end
    end
    context 'when item is not visible to user' do
      it 'returns false' do
        @agent.make_current
        params = ActionController::Parameters.new(
          responses: [
            {
              intent_meta: {
                service_item_id: -1
                }
            }
          ]
        )
        expect(ServiceBot::ServiceRequestFieldValidator.new(params: params).valid?).to be_falsey
      end
    end
  end

  describe '#valid_fields' do
    context 'when item not visible to user' do
      it 'returns empty hash' do
        @agent.make_current
        params = ActionController::Parameters.new(
          responses: [
            {
              intent_meta: {
                service_item_id: -1
              }
            }
          ]
        )
        expect(ServiceBot::ServiceRequestFieldValidator.new(params: params).valid_fields).to eq({})
      end
    end
  end

  describe '#valid_label_field_values' do
    it 'returns array of hashes with name, label, and value for valid fields' do
      @agent.make_current
      item = create_catalog_item_with_custom_fields(field_types: [:custom_text, :custom_paragraph, :custom_checkbox])
      fields = item.mandatory_fields.map do |field|
        field.field_type.eql?('custom_checkbox') ? { name: field.name, value: true } : { name: field.name, value: '2022-07-20' }
      end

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

      label_field_values = item.mandatory_fields.map do |field|
        value =
          if field.field_type.eql?('custom_date')
            field.date_only? ? 'Wed, 20 Jul, 2022' : 'Wed, 20 Jul 12:00 AM'
          elsif field.field_type.eql?('custom_checkbox')
            'Yes'
          else
            '2022-07-20'
          end
        { name: field.name, label: field.label, value: value }
      end

      result = ServiceBot::ServiceRequestFieldValidator.new(params: params).valid_label_field_values
      expect(result).to eq(label_field_values)
    end
    context 'when checkbox field has false value' do
      it 'returns No' do
        @agent.make_current
        item = create_catalog_item_with_custom_fields(field_types: [:custom_checkbox])
        fields = item.mandatory_fields.map do |field|
          field.field_type.eql?('custom_checkbox') ? { name: field.name, value: false } : { name: field.name, value: '2022-07-20' }
        end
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
        label_field_values = item.mandatory_fields.map do |field|
          value =
            if field.field_type.eql?('custom_date')
              field.date_only? ? 'Wed, 20 Jul, 2022' : 'Wed, 20 Jul 12:00 AM'
            elsif field.field_type.eql?('custom_checkbox')
              'No'
            else
              '2022-07-20'
            end
          { name: field.name, label: field.label, value: value }
        end
        expect_any_instance_of(ServiceBot::ServiceRequestFieldValidator).to receive(:valid_fields).and_return(fields)
        result = ServiceBot::ServiceRequestFieldValidator.new(params: params).valid_label_field_values
        expect(label_field_values).to eq(result)
      end
    end
    it 'skips fields that are not found in item_fields_map' do
      @agent.make_current
      params = { responses: [{ intent_meta: { service_item_id: 1, fields: [{'name': 'name', 'value': 'value'}]}}]}
      validator = ServiceBot::ServiceRequestFieldValidator.new(params: params)
      allow(validator).to receive(:valid_fields).and_return([{ name: :field1, value: 'value1' }, { name: :field2, value: 'value2' }])
      allow(validator).to receive(:item_fields_map).and_return({})
      result = validator.valid_label_field_values
      expect(result).to be_empty
    end
  end
end
