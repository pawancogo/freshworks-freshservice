# frozen_string_literal: false
require 'spec_helper'

describe 'Business Object Unit Tests' do
  include Itil::BoLegoHelper
  include Catalog::ItemHelper

  it 'should resolve the values for dependant dropdown, normal dropdown and cover lib functions' do
    # arrange
    local_ent_data = dummy_lego_entity_data(
      form_options: { 'fs_identity_fields' => 'identity', 'unique_attributes' => 'name' }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end

    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'dropdown_resolver', label: 'Dropdown Resolver', type: 'AUTO_COMPLETE', position: 2, field_options: {
        'field_id' => 74, 'field_type' => '2', 'source_id' => '0' } )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 3 )
    local_ent_fld_data4 = dummy_entity_field_data( name: 'category', label: 'Category', type: 'SECTION', position: 4,
      fields:  [{ name: 'category', label: 'Category', type: 'AUTO_COMPLETE', position: 1 },
                      { name: 'sub_category', label: 'Sub-Category', type: 'AUTO_COMPLETE', position: 2 },
                      { name: 'item_category', label: 'Item', type: 'AUTO_COMPLETE', position: 3 }]
      )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3,
      local_ent_fld_data4
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
      dummy_entity_records_data(
        data: {
          'bo_display_id' => 1,
          'dropdown_resolver' => 1,
          'identity' => 'dummy_id_text',
          'category' => 1,
          'sub_category' => 2,
          'item_category' => 3
        }
      )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )

    test_instance = Itil::BusinessObject::DropdownValueResolver.new(local_entity)
    allow(test_instance).to receive(:fetch_paginated_lego_records).and_return(local_entity_records)
    allow(test_instance).to receive(:construct_dependent_field_hash).and_return([{id: 20, display_id: 1, value: "Hardware", nested_options: [{id: 21, display_id: 2, value: "Computer", nested_options: [{id: 22, display_id: 3, value: "Mac"}, {id: 23, display_id: 4, value: "PC"}]}, {id: 24, display_id: 5, value: "Printer", nested_options: []}, {id: 25, display_id: 6, value: "Phone", nested_options: []}, {id: 26, display_id: 7, value: "Peripherals", nested_options: [{id: 27, display_id: 8, value: "Router"}, {id: 28, display_id: 9, value: "Switch"}, {id: 29, display_id: 10, value: "Access point"}]}]}])

    # Dependancy field
    field = local_entity.fields.last

    # positive case - choose label based on value
    output1 = test_instance.safe_send( :resolve_value, field, "1", level:"1", inverse:true )
    expect(output1).to eq('Hardware')

    # Valid depedent fields check
    valid_dp_field = test_instance.safe_send( :valid_dep_dd?, field, {"category" => ["1"], "sub_category" => ["2"], "item_category" => ["3"]} )
    expect(valid_dp_field.count).to eq(3)

    # Valid depedent fields empty check
    invalid_dp_field = test_instance.safe_send( :valid_dep_dd?, field, {} )
    expect(invalid_dp_field.count).to eq(0)

    # Valid depedent fields wrong value check
    invali_dp_field2 = test_instance.safe_send( :valid_dep_dd?, field, {"category" => ["100"], "sub_category" => ["2"], "item_category" => ["3"]} )
    expect(invali_dp_field2).to eq(false)

    # Valid Asset check
    expect(test_instance.safe_send(:valid_asset?, @account.config_items.first.id)).to eq(true)
    expect(test_instance.safe_send(:valid_requester?, @account.users.first.id)).to eq(true)
    expect(test_instance.safe_send(:valid_agent?, @account.technicians.first.id)).to eq(true)
    expect(test_instance.safe_send(:valid_department?, @account.departments.first.id)).to eq(true)
    expect(test_instance.safe_send(:valid_group?, @account.groups.first.id)).to eq(true)
    expect(test_instance.safe_send(:valid_location?, @account.cmdb_locations.first.id)).to eq(true)
    expect(test_instance.safe_send(:valid_cab?, @account.cabs.first.id)).to eq(true)
    expect(test_instance.safe_send(:valid_service_item?, @account.catalog_items.first.id)).to eq(true)
    expect(test_instance.safe_send(:values_equal?, 'hello', 'hello')).to eq(true)
    expect(test_instance.safe_send(:values_equal?, 'hello', 'test')).to eq(false)
    expect(test_instance.safe_send(:values_equal?, 1, 1)).to eq(true)
    expect(test_instance.safe_send(:values_equal?, '', 1)).to eq(false)
    expect(test_instance.safe_send(:get_matching_option, [{id: 20, display_id: 1, value: "Hardware"}], %w[1 2], 'display_id')).to eq(nil)
    expect(test_instance.safe_send(:get_matching_option, [{id: 20, display_id: 1, value: "Hardware"}], "1", 'display_id')).to eq(nil)
    expect(test_instance.safe_send(:valid_custom_object?, 1)).to be(false)

    # selected value empty case
    test_instance.safe_send(:resolve_value, field, "100", level:"1" )
    expect(test_instance.errors[:errors].first[:message]).to eq('Invalid dropdown value')

    # Dropdown field
    # positive case - choose label based on value
    allow(test_instance).to receive(:custom_dropdown_field?).and_return(false)
    allow(test_instance).to receive(:construct_dropdown_hash).and_return([{id: 1, value: "Low"}, {id: 2, value: "Medium"}, {id: 3, value: "High"}, {id: 4, value: "Urgent"}])

    output5 = test_instance.safe_send( :resolve_value, local_entity.fields.second, "1", level:nil, inverse:true )
    expect(output5).to eq('Low')

    test_instance.safe_send( :resolve_value, local_entity.fields.second, "1", level:nil, inverse:false )

    # Array type
    output6 = test_instance.safe_send( :resolve_value, local_entity.fields.second, %w[1 2], level:nil, inverse:true )
    expect(output6.count).to eq(2)
    expect(output6.first).to eq('Low')
    expect(output6.second).to eq('Medium')

    # Array type
    output6 = test_instance.safe_send( :resolve_value, local_entity.fields.second, %w[8 9], level:nil, inverse:true )
    expect(output6).to eq(nil)

    # Test valid lookup with hash
    allow(test_instance).to receive(:valid_asset?) do |param|
      expect(param).to eq(1)
    end
    test_instance.safe_send( :valid_lookup?, local_entity.fields.second, { "id" => "1", "value" => "IT" } )

    # Test valid lookup with int
    allow(test_instance).to receive(:valid_asset?) do |param|
      expect(param).to eq(1)
    end
    test_instance.safe_send( :valid_lookup?, local_entity.fields.second, "1")

    # Test convert to lego display id
    Account.current.enable_co_lookup_field_type!

    test_instance.safe_send( :convert_to_lego_display_id, local_entity.fields.second, "1")

    field = local_entity.fields.second
    field.field_options['source_id'] = "-1"
    allow(test_instance).to receive(:load_record_by_display_id).and_return(local_entity)
    test_instance.safe_send( :convert_to_lego_display_id, field, "1")

    allow(test_instance).to receive(:load_record_by_display_id).and_return(nil)
    test_instance.safe_send( :convert_to_lego_display_id, field, "1")

    # Test convert to lego display id without flag
    Account.current.toggle_co_lookup_field_type!
    test_instance.safe_send( :convert_to_lego_display_id, local_entity.fields.second, "1")

    field = local_entity.fields.second
    field.field_options['source_id'] = "-1"
    test_instance.safe_send( :convert_to_lego_display_id, field, "1")

    # cleanup
    dummy_bo.delete
  end

  it 'should resolve the blank values for dependant dropdown, normal dropdown' do
    # arrange
    local_ent_data = dummy_lego_entity_data(
      form_options: { 'fs_identity_fields' => 'identity', 'unique_attributes' => 'name' }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end

    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'dropdown_resolver', label: 'Dropdown Resolver', type: 'AUTO_COMPLETE', position: 2, field_options: {
        'field_id' => 74, 'field_type' => '2', 'source_id' => '0' } )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 3 )
    local_ent_fld_data4 = dummy_entity_field_data( name: 'category', label: 'Category', type: 'SECTION', position: 4,
      fields:  [{ name: 'category', label: 'Category', type: 'AUTO_COMPLETE', position: 1 },
                      { name: 'sub_category', label: 'Sub-Category', type: 'AUTO_COMPLETE', position: 2 },
                      { name: 'item_category', label: 'Item', type: 'AUTO_COMPLETE', position: 3 }]
      )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3,
      local_ent_fld_data4
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
      dummy_entity_records_data(
        data: {
          'bo_display_id' => 1,
          'dropdown_resolver' => 1,
          'identity' => 'dummy_id_text',
          'category' => 1,
          'sub_category' => 2,
          'item_category' => 3
        }
      )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )

    test_instance = Itil::BusinessObject::DropdownValueResolver.new(local_entity)
    allow(test_instance).to receive(:fetch_paginated_lego_records).and_return(local_entity_records)
    allow(test_instance).to receive(:construct_dependent_field_hash).and_return([])

    # allow(test_instance).to receive(:service_item_dropdown?).and_return(false)

    # Dependancy field
    field = local_entity.fields.last

    # negative case - when selected values is blank
    output1 = test_instance.safe_send( :resolve_value, field, "1", level:"1", inverse:true )
    expect(output1).to eq(false)

    # Dropdown field
    # negative case - blank values
    allow(test_instance).to receive(:custom_dropdown_field?).and_return(false)
    allow(test_instance).to receive(:requester_dropdown?).and_return(true)
    allow(test_instance).to receive(:construct_dropdown_hash).and_return([])

    test_instance.safe_send( :resolve_value, local_entity.fields.second, "1", level:nil, inverse:true )
    expect(test_instance.errors[:errors].count).to eq(1)

    # cleanup
    dummy_bo.delete
  end

  it 'Requester drop down' do
    # arrange
    local_ent_data = dummy_lego_entity_data(
      form_options: { 'fs_identity_fields' => 'identity', 'unique_attributes' => 'name' }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end

    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'dropdown_resolver', label: 'Dropdown Resolver', type: 'AUTO_COMPLETE', position: 2, field_options: {
        'field_id' => 74, 'field_type' => '2', 'source_id' => '4' } )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 3 )
    local_ent_fld_data4 = dummy_entity_field_data( name: 'category', label: 'Category', type: 'SECTION', position: 4,
      fields:  [{ name: 'category', label: 'Category', type: 'AUTO_COMPLETE', position: 1 },
                      { name: 'sub_category', label: 'Sub-Category', type: 'AUTO_COMPLETE', position: 2 },
                      { name: 'item_category', label: 'Item', type: 'AUTO_COMPLETE', position: 3 }]
      )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3,
      local_ent_fld_data4
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
      dummy_entity_records_data(
        data: {
          'bo_display_id' => 1,
          'dropdown_resolver' => 1,
          'identity' => 'dummy_id_text',
          'category' => 1,
          'sub_category' => 2,
          'item_category' => 3
        }
      )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )

    test_instance = Itil::BusinessObject::DropdownValueResolver.new(local_entity)
    allow(test_instance).to receive(:fetch_paginated_lego_records).and_return(local_entity_records)
    allow(test_instance).to receive(:construct_dependent_field_hash).and_return([{id: 1, value: "Low"}, {id: 2, value: "Medium"}, {id: 3, value: "High"}, {id: 4, value: "Urgent"}])

    # allow(test_instance).to receive(:service_item_dropdown?).and_return(false)

    # Dependancy field
    field = local_entity.fields.second

    # negative requester_dropdown case
    output1 = test_instance.safe_send( :resolve_value, field, "1", level:"1", inverse:true )
    expect(output1).to eq(nil)

    # False custom object case
    test_instance.instance_variable_set( '@lookup_field', local_entity.fields.first )
    output = test_instance.safe_send( :valid_custom_object?, Faker::Number.number(digits: 4) )
    expect(output).to eq(false)

    # cleanup
    dummy_bo.delete
  end

  it 'validate values for look_up fields' do
    local_ent_data = dummy_lego_entity_data(
      form_options: { 'fs_identity_fields' => 'identity', 'unique_attributes' => 'name' }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end

    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'dropdown_resolver', label: 'Dropdown Resolver', type: 'AUTO_COMPLETE', position: 2, field_options: { 'field_id' => 74, 'field_type' => '2', 'source_id' => '0' } )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 3 )

    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(local_ent_fld_data1, local_ent_fld_data2, local_ent_fld_data3)

    local_entity = Lego::LegoEntity.new(local_ent_data)

    test_instance = Itil::BusinessObject::DropdownValueResolver.new(local_entity)

    val = test_instance.safe_send( :valid_lookup?, local_entity.fields.second, [1, 2])
    expect(val).to eq(false)

    val = test_instance.safe_send( :valid_lookup?, local_entity.fields.second, 2)
    expect(val).to eq('2')

    val = test_instance.safe_send( :valid_lookup?, local_entity.fields.second, { 'id' => '1', 'value' => 'IT' })
    expect(val).to eq('1')

    # cleanup
    dummy_bo.delete
  end
end
