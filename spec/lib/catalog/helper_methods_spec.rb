# frozen_string_literal: true
require 'spec_helper'

describe Catalog::HelperMethods do
  include Catalog::ItemHelper

  it 'Should construct lookup field with data' do
    test_instance = Object.new.extend(Catalog::HelperMethods)
    category_id = Account.current.catalog_categories.last.id
    sr_item = create_service_item_with_all_users_lookup_fields(category_id)
    field = sr_item.fields.last
    test_instance.instance_variable_set(:@field_obj, field)
    allow(test_instance).to receive(:text_field).and_return('field input')
    response = test_instance.safe_send(:construct_lookup_field)
    expect(response).to eq('field input')
    sr_item.destroy
  end

  it 'should construct paragraph field' do
    test_instance = Object.new.extend(Catalog::HelperMethods)
    category_id = Account.current.catalog_categories.last.id
    sr_item = create_service_item_with_custom_paragraph(category_id, {required: true})
    field = sr_item.fields.first
    test_instance.instance_variable_set(:@field_obj, field)
    allow(test_instance).to receive(:text_area).and_return('field paragraph')
    result = test_instance.construct_paragraph_field
    expect(result).to eq("field paragraph")
  ensure
    sr_item.destroy
  end

  it 'should construct dropdown field with choices' do
    test_instance = Object.new.extend(Catalog::HelperMethods)
    category_id = Account.current.catalog_categories.last.id
    label_value = Faker::Lorem.word
    sr_item = create_service_item_with_custom_dropdown_fields(category_id, { label_value: label_value })
    field = sr_item.fields.detect { |field| field.label == label_value }
    expect(test_instance.ui_choices(field)).to eq(field.ui_choices)
  ensure
    sr_item.destroy
  end

  it 'Should support portal construct section fields with data' do
    test_instance = Object.new.extend(Catalog::HelperMethods)
    category_id = Account.current.catalog_categories.last.id
    sr_item = create_service_item_with_one_dynamic_section(category_id)
    field = sr_item.fields.last
    test_instance.instance_variable_set(:@field_obj, field)
    allow(test_instance).to receive(:label_tag).and_return('field label')
    allow(test_instance).to receive(:text_field).and_return('field input')
    allow(test_instance).to receive(:text_area_tag).and_return('field input')
    allow(test_instance).to receive(:content_tag).and_return('field content')
    response = test_instance.safe_send(:construct_section_fields, field, "requested_item_values[#{sr_item.display_id}][requested_item_value_attributes]", true, item_id: sr_item.id)
    expect(response).to eq('field inputfield inputfield input')
    sr_item.destroy
  end

  it 'supports portal construct section fields with data when edit access is removed' do
    test_instance = Object.new.extend(Catalog::HelperMethods)
    category_id = Account.current.catalog_categories.last.id
    sr_item = create_service_item_with_one_dynamic_section(category_id)
    field = sr_item.fields.last
    remove_edit_access(field.portal_sec_fields.first)
    test_instance.instance_variable_set(:@field_obj, field)
    allow(test_instance).to receive(:label_tag).and_return('field label')
    allow(test_instance).to receive(:text_field).and_return('field input')
    allow(test_instance).to receive(:text_area_tag).and_return('field input')
    allow(test_instance).to receive(:content_tag).and_return('field content')
    response = test_instance.safe_send(:construct_section_fields, field, "requested_item_values[#{sr_item.display_id}][requested_item_value_attributes]", true, item_id: sr_item.id)
    expect(response).to eq('field inputfield inputfield input')
    sr_item.destroy
  end

  it 'Should construct section fields with data' do
    test_instance = Object.new.extend(Catalog::HelperMethods)
    category_id = Account.current.catalog_categories.last.id
    sr_item = create_service_item_with_one_dynamic_section(category_id)
    field = sr_item.fields.last
    test_instance.instance_variable_set(:@field_obj, field)
    allow(test_instance).to receive(:label_tag).and_return('field label')
    allow(test_instance).to receive(:text_field).and_return('field input')
    allow(test_instance).to receive(:text_area_tag).and_return('field input')
    allow(test_instance).to receive(:content_tag).and_return('field content')
    response = test_instance.safe_send(:construct_section_fields, field, "requested_item_values[#{sr_item.display_id}][requested_item_value_attributes]", false, item_id: sr_item.id)
    expect(response).to eq('field inputfield inputfield input')
    sr_item.destroy
  end

  it 'Should not construct section field with data' do
    test_instance = Object.new.extend(Catalog::HelperMethods)
    category_id = Account.current.catalog_categories.last.id
    sr_item = create_service_item_with_dummy_dynamic_section(category_id)
    field = sr_item.fields.last
    test_instance.instance_variable_set(:@field_obj, field)
    allow(test_instance).to receive(:label_tag).and_return('field label')
    allow(test_instance).to receive(:text_field).and_return('field input')
    allow(test_instance).to receive(:text_area_tag).and_return('field input')
    allow(test_instance).to receive(:content_tag).and_return('field content')
    response = test_instance.safe_send(:construct_section_fields, field, "requested_item_values[#{sr_item.display_id}][requested_item_value_attributes]", false, item_id: sr_item.id)
    expect(response).to eq('field inputfield inputfield input')
    sr_item.destroy
  end

  it 'skips section fields when skip_field_type? is true (non-portal)' do
    test_instance = Object.new.extend(Catalog::HelperMethods)
    category_id = Account.current.catalog_categories.last.id
    sr_item = create_service_item_with_one_dynamic_section(category_id)
    field = sr_item.fields.last
    section_info = JSON.parse(field.field_options[:section_info])
    first_sec_field_id = section_info.first['sectionFields'].first
    skip_double = double('sec_field', skip_field_type?: true)
    allow(field).to receive(:fetch_sec_field_with_content_field_by_id).and_call_original
    allow(field).to receive(:fetch_sec_field_with_content_field_by_id).with(first_sec_field_id).and_return(skip_double)
    allow(test_instance).to receive(:label_tag).and_return('field label')
    allow(test_instance).to receive(:text_field).and_return('field input')
    allow(test_instance).to receive(:text_area_tag).and_return('field input')
    allow(test_instance).to receive(:content_tag).and_return('field content')
    allow(test_instance).to receive(:construct_fields).and_call_original
    response = test_instance.safe_send(:construct_section_fields, field, "requested_item_values[#{sr_item.display_id}][requested_item_value_attributes]", false, item_id: sr_item.id)
    expect(test_instance).to have_received(:construct_fields).exactly(5).times
    expect(response).to eq('field inputfield inputfield input')
    sr_item.destroy
  end

  it 'skips section fields when skip_field_type? is true (portal)' do
    test_instance = Object.new.extend(Catalog::HelperMethods)
    category_id = Account.current.catalog_categories.last.id
    sr_item = create_service_item_with_one_dynamic_section(category_id)
    field = sr_item.fields.last
    section_info = JSON.parse(field.field_options[:section_info])
    first_sec_field_id = section_info.first['sectionFields'].first
    skip_double = double('sec_field', skip_field_type?: true, requester_can_edit?: true)
    allow(field).to receive(:fetch_portal_sec_field_with_content_field_by_id).and_call_original
    allow(field).to receive(:fetch_portal_sec_field_with_content_field_by_id).with(first_sec_field_id).and_return(skip_double)
    allow(test_instance).to receive(:label_tag).and_return('field label')
    allow(test_instance).to receive(:text_field).and_return('field input')
    allow(test_instance).to receive(:text_area_tag).and_return('field input')
    allow(test_instance).to receive(:content_tag).and_return('field content')
    allow(test_instance).to receive(:construct_fields).and_call_original
    response = test_instance.safe_send(:construct_section_fields, field, "requested_item_values[#{sr_item.display_id}][requested_item_value_attributes]", true, item_id: sr_item.id)
    expect(test_instance).to have_received(:construct_fields).exactly(5).times
    expect(response).to eq('field inputfield inputfield input')
    sr_item.destroy
  end
end
