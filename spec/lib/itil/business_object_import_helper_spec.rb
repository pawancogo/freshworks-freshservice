# frozen_string_literal: false
require 'spec_helper'

describe 'Business Object Import Helper Methods' do
  include Itil::BoLegoHelper
  include Cmdb::CmdbTestHelper
  include Itil::ItilModuleHelper
  include Catalog::ItemHelper

  it '#load_business_object should fetch lego entity' do
    local_ent_data = dummy_lego_entity_data
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = false
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    local_entity = Lego::LegoEntity.new(local_ent_data)

    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    allow(test_instance).to receive(:load_entity).and_return(local_entity)

    test_instance.safe_send(:load_business_object, dummy_bo.id)
    expect(test_instance.instance_variable_get('@lego_entity').class).to eq(Lego::LegoEntity)

    dummy_bo.delete
  end

  it '#load_business_object should raise exception if lego API fails' do
    local_ent_data = dummy_lego_entity_data
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = false
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end

    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    allow(test_instance).to receive(:load_entity).and_return(false)

    expect { test_instance.safe_send(:load_business_object, dummy_bo.id) }.to raise_error

    dummy_bo.delete
  end

  it '#field_value_present? should correctly validate record value' do
    local_ent_data = dummy_lego_entity_data
    local_ent_fld_data = dummy_entity_field_data(type: 'SECTION')

    local_ent_fld_data['fields'] ||= []
    local_ent_fld_data['fields'].push(dummy_entity_field_data(name: "#{local_ent_fld_data['name']}_dd1", type: 'AUTO_COMPLETE', required: true))
    local_ent_fld_data['fields'].push(dummy_entity_field_data(name: "#{local_ent_fld_data['name']}_dd2", type: 'AUTO_COMPLETE', required: true))
    local_ent_fld_data['fields'].push(dummy_entity_field_data(name: "#{local_ent_fld_data['name']}_dd3", type: 'AUTO_COMPLETE', required: true))

    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(local_ent_fld_data)

    local_entity = Lego::LegoEntity.new(local_ent_data.deep_dup)
    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)

    field_value = Faker::Lorem.characters(number: 5)
    record_data = { "#{local_ent_fld_data['name']}_dd1".to_sym => field_value }

    output = test_instance.safe_send(:field_value_present?, local_entity.fields.first, record_data)

    expect(output).to eq(true)
    expect(test_instance.instance_variable_get('@field_value')).to eq(field_value)
  end

  it '#field_value_present? should validate empty record value' do
    local_ent_data = dummy_lego_entity_data
    local_ent_fld_data = dummy_entity_field_data(type: 'SECTION')

    local_ent_fld_data['fields'] ||= []
    local_ent_fld_data['fields'].push(dummy_entity_field_data(name: "#{local_ent_fld_data['name']}_dd1", type: 'AUTO_COMPLETE', required: true))
    local_ent_fld_data['fields'].push(dummy_entity_field_data(name: "#{local_ent_fld_data['name']}_dd2", type: 'AUTO_COMPLETE', required: true))
    local_ent_fld_data['fields'].push(dummy_entity_field_data(name: "#{local_ent_fld_data['name']}_dd3", type: 'AUTO_COMPLETE', required: true))

    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(local_ent_fld_data)

    local_entity = Lego::LegoEntity.new(local_ent_data.deep_dup)
    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    allow(test_instance).to receive(:add_error).and_return(nil)
    test_instance.instance_variable_set('@lego_record', {})

    output = test_instance.safe_send(:field_value_present?, local_entity.fields.first, {})

    expect(output).to eq(false)
    expect(test_instance.instance_variable_get('@field_value').blank?).to eq(true)
    expect(test_instance.instance_variable_get('@lego_record').key?(local_ent_fld_data['name'])).to eq(true)
  end

  it '#business_object_hash should populate lookup field value to display id mapping' do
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
    local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2, field_options: {
        'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' } )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 3 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3
    )
    local_entity = Lego::LegoEntity.new(local_ent_data.deep_dup)
    local_records_data = [
      dummy_entity_records_data(
        data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text' } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    test_instance.instance_variable_set('@lookup_source', {})
    test_instance.instance_variable_set('@lookup_values', { -1 => { dummy_bo.id => [1] } })
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_paginated_lego_records).and_return(local_entity_records)

    test_instance.safe_send(:business_object_hash, -1, local_entity.fields.detect { |field| field.name.eql?('lookup') })

    lkp_src = test_instance.instance_variable_get('@lookup_source')
    expect(lkp_src.key?(-1)).to eq(true)
    expect(lkp_src[-1].key?(dummy_bo.id)).to eq(true)
    expect(lkp_src.dig(-1, dummy_bo.id, 'dummy_id_text')).to eq(1)

    dummy_bo.delete
  end

  it '#build_error_file should create error file' do
    local_ent_data = dummy_lego_entity_data
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = false
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    local_ent_fld_data = dummy_entity_field_data
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(local_ent_fld_data)

    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    test_instance.instance_variable_set('@item', dummy_bo)
    test_instance.instance_variable_set('@failure_records', { 1 => [local_ent_fld_data['name'], 'dummy_error_message'] })
    test_instance.instance_variable_set('@import_params', { file_info: { 'file_name' => 'dummy_file_name' } })

    test_instance.safe_send(:build_error_file)

    file_path = test_instance.instance_variable_get('@failed_file_path')
    expect(file_path.present?).to eq(true)
    expect(file_path.match(/dummy_file_name/).present?).to eq(true)
    expect(File).to exist(file_path)

    dummy_bo.delete
    FileUtils.rm_f(file_path)
  end

  it '#asset_hash populate name to id mapping' do
    config_item = create_config_item({ci_type_id: @account.ci_types.first.id})
    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    test_instance.instance_variable_set('@lookup_values', { 0 => [config_item.name]})
    test_instance.instance_variable_set('@lookup_source', { 0 => {} })

    test_instance.safe_send(:asset_hash, 0)

    lkup_values = test_instance.instance_variable_get('@lookup_source')
    expect(lkup_values.dig(0, config_item.name)).to eq(config_item.id)

    config_item.destroy
  end

  it '#requester_hash populate name to id mapping' do
    user = Account.current.users.first
    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    test_instance.instance_variable_set('@lookup_values', { 1 => [user.email]})
    test_instance.instance_variable_set('@lookup_source', { 1 => {} })

    test_instance.safe_send(:requester_hash, 1)

    lkup_values = test_instance.instance_variable_get('@lookup_source')
    expect(lkup_values.dig(1, user.email)).to eq(user.id)
  end

  it '#agent_hash populate name to id mapping' do
    agent = Account.current.technicians.first
    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    test_instance.instance_variable_set('@lookup_values', { 2 => [agent.email]})
    test_instance.instance_variable_set('@lookup_source', { 2 => {} })

    test_instance.safe_send(:agent_hash, 2)

    lkup_values = test_instance.instance_variable_get('@lookup_source')
    expect(lkup_values.dig(2, agent.email)).to eq(agent.id)
  end

  it '#department_hash populate name to id mapping' do
    department = Account.current.departments.first
    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    test_instance.instance_variable_set('@lookup_values', { 3 => [department.name]})
    test_instance.instance_variable_set('@lookup_source', { 3 => {} })

    test_instance.safe_send(:department_hash, 3)

    lkup_values = test_instance.instance_variable_get('@lookup_source')
    expect(lkup_values.dig(3, department.name)).to eq(department.id)
  end

  it '#service_item_hash populate name to id mapping' do
    category = create_service_category
    item = create_service_item(category.id, visibility: Catalog::ItemConstants::VISIBILITY_KEYS_BY_TOKEN[:published], workspace_id: Account.current.workspaces.first.id)
    Account.current.workspaces.first.make_current
    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    test_instance.instance_variable_set('@lookup_values', { 4 => [item.name]})
    test_instance.instance_variable_set('@lookup_source', { 4 => {} })
    test_instance.instance_variable_set('@current_workspace', Account.current.workspaces.first)

    test_instance.safe_send(:service_item_hash, 4)

    lkup_values = test_instance.instance_variable_get('@lookup_source')
    expect(lkup_values.dig(4, item.name)).to eq(item.id)
  end

  it '#group_hash populate name to id mapping' do
    group = Account.current.groups.first
    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    test_instance.instance_variable_set('@lookup_values', { 5 => [group.name]})
    test_instance.instance_variable_set('@lookup_source', { 5 => {} })

    test_instance.safe_send(:group_hash, 5)

    lkup_values = test_instance.instance_variable_get('@lookup_source')
    expect(lkup_values.dig(5, group.name)).to eq(group.id)
  end

  it '#location_hash populate name to id mapping' do
    location = Account.current.cmdb_locations.first
    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    test_instance.instance_variable_set('@lookup_values', { 6 => [location.name]})
    test_instance.instance_variable_set('@lookup_source', { 6 => {} })

    test_instance.safe_send(:location_hash, 6)

    lkup_values = test_instance.instance_variable_get('@lookup_source')
    expect(lkup_values.dig(6, location.name)).to eq(location.id)
  end

  it '#cab_hash populate name to id mapping' do
    cab = create_itil_cab
    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    test_instance.instance_variable_set('@lookup_values', { 7 => [cab.name]})
    test_instance.instance_variable_set('@lookup_source', { 7 => {} })

    test_instance.safe_send(:cab_hash, 7)

    lkup_values = test_instance.instance_variable_get('@lookup_source')
    expect(lkup_values.dig(7, cab.name)).to eq(cab.id)

    cab.delete
  end

  it '#only_numeric? should check type' do
    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    expect(test_instance.safe_send(:only_numeric?, 7)).to eq(true)
    expect(test_instance.safe_send(:only_numeric?, 'invalid_float')).to eq(false)
  end

  it '#current_workspace return business object workspace' do
    local_ent_data = dummy_lego_entity_data
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = false
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    test_instance.instance_variable_set('@import_params', { business_object: dummy_bo.id })
    expect(test_instance.safe_send(:current_workspace).present?).to eq(true)
  end

  it '#current_workspace return current account when business object is not present ' do
    test_instance = Object.new.extend(Itil::BusinessObjectImportHelper)
    test_instance.instance_variable_set('@import_params', { business_object: Faker::Number.number(digits: 1).to_i })
    expect(test_instance.safe_send(:current_workspace)).to eq(Account.current)
  end
end
