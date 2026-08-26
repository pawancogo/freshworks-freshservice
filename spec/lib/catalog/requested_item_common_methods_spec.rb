# frozen_string_literal: true
require 'spec_helper'

describe Catalog::RequestedItemCommonMethods do
  include Catalog::ItemHelper

  it 'Should return single lookupfield value' do
    test_instance = Object.new.extend(Catalog::RequestedItemCommonMethods)
    category_id = Account.current.catalog_categories.last.id
    sr_item = create_service_item_with_all_users_lookup_fields(category_id)
    field = sr_item.fields.last
    user_id = Account.current.users.last.id
    response = test_instance.safe_send(:set_placeholder_value, {strip_item_id(field.name) => user_id.to_s}, field)
    expected = LookupFields::ViewHandler.get_datasource_value(field.data_source, user_id)
    expect(response).to eq(expected)
    sr_item.destroy
  end
  it 'Should return multi lookupfield value' do
    test_instance = Object.new.extend(Catalog::RequestedItemCommonMethods)
    category_id = Account.current.catalog_categories.last.id
    sr_item = create_service_item_with_all_users_lookup_fields(category_id, {type: :custom_multi_lookup})
    field = sr_item.fields.last
    user_id = Account.current.users.last.id
    response = test_instance.safe_send(:set_placeholder_value, {strip_item_id(field.name) => user_id.to_s}, field)
    choices = user_id.to_s.split(',')
    values = LookupFields::ViewHandler.get_datasource_value(field.data_source, choices)
    expected = values.map { |val| val[1] }.join(', ')
    expect(response).to eq(expected)
    sr_item.destroy
  end

  describe '#validate_field_values' do
    context 'when field type is checkbox' do
      let(:subject) { Class.new { extend Catalog::RequestedItemCommonMethods } }
      let(:customfield) { double(name: 'checkbox_field', col_type: 'checkbox') }

      context 'when custom field value is true, on or 1' do
        it 'set yes in the custom field' do
          custom_field_hash_with_true = { checkbox_field: true }.with_indifferent_access
          custom_field_hash_with_on = { checkbox_field: 'on' }.with_indifferent_access
          custom_field_hash_with_one = { checkbox_field: '1' }.with_indifferent_access
          response = subject.safe_send(:validate_field_values, customfield, custom_field_hash_with_true)
          expect(response).to eq('Yes')
          response = subject.safe_send(:validate_field_values, customfield, custom_field_hash_with_on)
          expect(response).to eq('Yes')
          response = subject.safe_send(:validate_field_values, customfield, custom_field_hash_with_one)
          expect(response).to eq('Yes')
        end
      end

      context 'when custom field value is false, off or 0' do
        it 'set no in the custom field' do
          custom_field_hash_with_false = { checkbox_field: false }.with_indifferent_access
          custom_field_hash_with_off = { checkbox_field: 'off' }.with_indifferent_access
          custom_field_hash_with_zero = { checkbox_field: '0' }.with_indifferent_access
          response = subject.safe_send(:validate_field_values, customfield, custom_field_hash_with_false)
          expect(response).to eq('No')
          response = subject.safe_send(:validate_field_values, customfield, custom_field_hash_with_off)
          expect(response).to eq('No')
          response = subject.safe_send(:validate_field_values, customfield, custom_field_hash_with_zero)
          expect(response).to eq('No')
        end
      end
    end
  end

  private

  def strip_item_id(str)
    rindex = str.rindex(/_\d+\z/)
    rindex ? str[0...rindex] : str
  end
end
