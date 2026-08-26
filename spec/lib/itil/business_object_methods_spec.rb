# frozen_string_literal: false
require 'spec_helper'

describe 'Business Object Unit Tests' do
  include Itil::BoLegoHelper
  include Catalog::ItemHelper
  include WorkspacesHelper


  it ':list_of_custom_object should return list of custom objects for lookups' do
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
    local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2, field_options: {
        'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' } )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 3 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
      dummy_entity_records_data(
        data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text' } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    method_param = { field_name: { 'lookup' => dummy_bo.id.to_s }, rec_ids: { dummy_bo.id.to_s => ['1'] } }
    test_instance = Object.new.extend(Itil::BusinessObject::Lookup)
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_paginated_lego_records).and_return(local_entity_records)

    # act
    output = test_instance.safe_send(:list_of_custom_object, method_param)

    # assert
    expect(output.class).to eq(Hash)
    expect(output.dig(:lookup, 1)).to eq('dummy_id_text')

    # cleanup
    dummy_bo.delete
  end

  it ':update_lego_entity should update lego entity with identity fields' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::LegoUtil)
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
    local_ent_fld_data1 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 1, field_options: {
      'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' } )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 2 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    allow(test_instance).to receive(:load_entity).and_return(local_entity)

    # act
    output = test_instance.safe_send(
      :update_lego_entity,
      local_entity.id,
      local_ent_data.with_indifferent_access
    )

    # assert
    expect(output.class).to eq(Lego::LegoEntity)

    # cleanup
    dummy_bo.delete
  end

  it ':update_lego_entity should update lego entity without identity fields' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::LegoUtil)
    local_ent_data = dummy_lego_entity_data(
      form_options: { 'unique_attributes' => 'name' }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(dummy_entity_field_data)
    local_entity = Lego::LegoEntity.new(local_ent_data)
    allow(test_instance).to receive(:load_entity).and_return(local_entity)

    # act
    output = test_instance.safe_send(
      :update_lego_entity,
      local_entity.id,
      local_ent_data.with_indifferent_access
    )

    # assert
    expect(output.class).to eq(Lego::LegoEntity)

    # cleanup
    dummy_bo.delete
  end

  it ':fetch_lego_records_by_cond, :fetch_multiple_lego_records should fetch records' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::LegoUtil)
    local_records_data = [
      dummy_entity_records_data( data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text' } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_records_data.first['entity_id'].to_i
    )
    allow(Lego::LegoRecord).to receive(:where).and_return(local_entity_records)

    # act
    output1 = test_instance.safe_send(
      :fetch_lego_records_by_cond,
      local_records_data.first['entity_id'],
      {}
    )

    output2 = test_instance.safe_send(
      :fetch_multiple_lego_records,
      local_records_data.first['entity_id'],
      []
    )

    # assert
    expect(output1.class).to eq(LegoRecords)
    expect(output2.class).to eq(LegoRecords)
  end

  it ':list_all_fields should list all fields' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::Fields)
    allow(test_instance).to receive(:current_account).and_return(Account.current)

    # act
    output = test_instance.safe_send(:list_all_fields)

    # assert
    expect(output.class).to eq(Hash)
    expect(output[:lookup].class).to eq(Array)
  end

  it ':list_all_fields should list all dropdown fields and lookup_sources_list' do
    # arrange
    Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
    test_instance = Object.new.extend(Itil::BusinessObject::Fields)
    allow(test_instance).to receive(:current_account).and_return(Account.current)

    # act
    output1 = test_instance.safe_send(:list_all_dropdown_fields)
    output2 = test_instance.safe_send(:ws_lookup_sources)

    # assert
    expect(output1.class).to eq(Array)
    expect(output2.class).to eq(Array)
  end

  it ':ws_sources should respect esm_cloud_type true' do
    Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
    test_instance = Object.new.extend(Itil::BusinessObject::Fields)
    allow(test_instance).to receive(:current_account).and_return(Account.current)
    allow(Account).to receive(:current).and_return(
      double(itil_enabled?: false, old_sandbox?: false, features_included?: false, itsm_custom_object_shared_fields?: true)
    )
    dropdown_sources = test_instance.safe_send(:ws_dropdown_sources)
    lookup_sources = test_instance.safe_send(:ws_lookup_sources)
    expected_drop_down_names = Itil::BusinessObject::BoConstants::DROP_DOWN_SOURCE_FOR_BUSINESS_WS.map { |s| s[:name] }
    expected_drop_down_names -= [:service_item, :service_catalog_shared_fields]
    actual_drop_down_names = dropdown_sources.map { |s| s[:name] }
    expect(actual_drop_down_names).to match_array(expected_drop_down_names)
    expected_look_up_names = Itil::BusinessObject::BoConstants::LOOKUP_SOURCE_FOR_BUSINESS_WS.map { |s| s[:name] }
    expected_look_up_names -= [:asset, :service_item, :group]
    actual_look_up_names = lookup_sources.map { |s| s[:name] }
    expect(actual_look_up_names).to match_array(expected_look_up_names)
  end

  it ':ws_sources should respect esm_cloud_type is false itil enabled in -> itsm' do
    Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
    test_instance = Object.new.extend(Itil::BusinessObject::Fields)
    ::Subscription::CloudTypes.set_current_as(:itsm)
    Account.current.features.cmdb.destroy
    Account.current.features.itil_modules.create
    allow(test_instance).to receive(:current_account).and_return(Account.current)
    dropdown_sources = test_instance.safe_send(:ws_dropdown_sources)
    lookup_sources = test_instance.safe_send(:ws_lookup_sources)
    expected_drop_down_names = Itil::BusinessObject::BoConstants::DROP_DOWN_SOURCE.map { |s| s[:name] }
    expected_drop_down_names -= [:service_item, :service_catalog_shared_fields]
    actual_drop_down_names = dropdown_sources.map { |s| s[:name] }
    expect(actual_drop_down_names).to match_array(expected_drop_down_names)
    expected_look_up_names = Itil::BusinessObject::BoConstants::LOOKUP_SOURCE.map { |s| s[:name] }
    expected_look_up_names -= [:asset, :service_item, :group]
    actual_look_up_names = lookup_sources.map { |s| s[:name] }
    expect(actual_look_up_names).to match_array(expected_look_up_names)
  end

  it ':ws_sources should respect esm_cloud_type true for non-global business template without asset feature' do
    # Set a non-global workspace with a business template
    test_workspace1 = create_workspace(primary: false, name: Faker::Name.name)
    test_workspace1.make_current
    Account.current.features.cmdb.destroy
    test_instance = Object.new.extend(Itil::BusinessObject::Fields)
    allow(test_instance).to receive(:current_account).and_return(Account.current)
    allow(Account.current).to receive(:itsm_custom_object_shared_fields?).and_return(false) # ESM mode - flag should be false
    ::Subscription::CloudTypes.set_current_as(:esm)
    dropdown_sources = test_instance.safe_send(:ws_dropdown_sources)
    lookup_sources = test_instance.safe_send(:ws_lookup_sources)
    # Dropdown sources for business workspace with esm_cloud_type true (ESM - no shared fields)
    expected_drop_down_names = Itil::BusinessObject::BoConstants::DROP_DOWN_SOURCE_FOR_BUSINESS_WS.map { |s| s[:name] }
    expected_drop_down_names -= [:service_catalog_shared_fields] # ESM should not have shared fields
    actual_drop_down_names = dropdown_sources.map { |s| s[:name] }
    expect(actual_drop_down_names).to match_array(expected_drop_down_names)
    # Lookup sources for business workspace with esm_cloud_type true
    expected_look_up_names = Itil::BusinessObject::BoConstants::LOOKUP_SOURCE_FOR_BUSINESS_WS.map { |s| s[:name] }
    expected_look_up_names -= [:asset]
    actual_look_up_names = lookup_sources.map { |s| s[:name] }
    expect(actual_look_up_names).to match_array(expected_look_up_names)
  end

  it ':ws_sources should respect esm_cloud_type true for non-global business template with asset feature' do
    # Set a non-global workspace with a business template

    ::Subscription::CloudTypes.set_current_as(:esm)
    Account.current.features.cmdb.create
    test_workspace1 = create_workspace(primary: false, name: Faker::Name.name)
    test_workspace1.make_current
    test_instance = Object.new.extend(Itil::BusinessObject::Fields)
    allow(test_instance).to receive(:current_account).and_return(Account.current)
    lookup_sources = test_instance.safe_send(:ws_lookup_sources)
    # Lookup sources for business workspace with esm_cloud_type true
    expected_look_up_names = Itil::BusinessObject::BoConstants::LOOKUP_SOURCE_FOR_BUSINESS_WS.map { |s| s[:name] }
    actual_look_up_names = lookup_sources.map { |s| s[:name] }
    expect(actual_look_up_names).to match_array(expected_look_up_names)
  end

  it ':ws_sources should respect esm_cloud_type false for non-global business template -> itsm' do
    # Set a non-global workspace with a it template
    test_instance = Object.new.extend(Itil::BusinessObject::Fields)
    ::Subscription::CloudTypes.set_current_as(:itsm)
    Account.current.features.cmdb.create
    allow(test_instance).to receive(:current_account).and_return(Account.current)
    allow(Account.current).to receive(:itsm_custom_object_shared_fields?).and_return(true)
    test_workspace1 = create_workspace(primary: false, name: Faker::Name.name)
    test_workspace1.make_current
    dropdown_sources = test_instance.safe_send(:ws_dropdown_sources)
    lookup_sources = test_instance.safe_send(:ws_lookup_sources)
    expected_drop_down_names = Itil::BusinessObject::BoConstants::DROP_DOWN_SOURCE_FOR_BUSINESS_WS.map { |s| s[:name] }
    actual_drop_down_names = dropdown_sources.map { |s| s[:name] }
    expect(actual_drop_down_names).to match_array(expected_drop_down_names)
    # Lookup sources for business workspace with esm_cloud_type false (itsm)
    expected_look_up_names = Itil::BusinessObject::BoConstants::LOOKUP_SOURCE_FOR_BUSINESS_WS.map { |s| s[:name] }
    actual_look_up_names = lookup_sources.map { |s| s[:name] }
    expect(actual_look_up_names).to match_array(expected_look_up_names)
  end

  it 'skips service_item when global workspace but old_sandbox true' do
    Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
    test_instance = Object.new.extend(Itil::BusinessObject::Fields)
    allow(test_instance).to receive(:current_account).and_return(Account.current)
    Account.current.features.itil_modules.destroy
    allow(Account).to receive(:current).and_return(
      double(itil_enabled?: false, old_sandbox?: true, features_included?: true, itsm_custom_object_shared_fields?: false)
    )
    dropdown_sources = test_instance.safe_send(:ws_dropdown_sources)
    expect(dropdown_sources.map { |s| s[:name] }).to include(:service_item) # service_item should NOT be removed
    lookup_sources = test_instance.safe_send(:ws_lookup_sources)
    expect(lookup_sources.map { |s| s[:name] }).to include(:asset, :service_item, :group)
  end

  it 'skips asset when global workspace but old_sandbox true and asset feature is false' do
    Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
    test_instance = Object.new.extend(Itil::BusinessObject::Fields)
    allow(test_instance).to receive(:current_account).and_return(Account.current)
    Account.current.features.itil_modules.destroy
    allow(Account).to receive(:current).and_return(
      double(itil_enabled?: false, old_sandbox?: true, features_included?: false)
    )
    lookup_sources = test_instance.safe_send(:ws_lookup_sources)
    expect(lookup_sources.map { |s| s[:name] }).not_to include(:asset)
    expect(lookup_sources.map { |s| s[:name] }).to include(:service_item, :group)
  end

  it 'skips service_item, asset, group  when global workspace' do
    Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:global]).make_current
    test_instance = Object.new.extend(Itil::BusinessObject::Fields)
    allow(test_instance).to receive(:current_account).and_return(Account.current)
    Account.current.features.itil_modules.destroy
    allow(Account).to receive(:current).and_return(
      double(itil_enabled?: true, old_sandbox?: false, features_included?: false, itsm_custom_object_shared_fields?: false)
    )
    dropdown_sources = test_instance.safe_send(:ws_dropdown_sources)
    expect(dropdown_sources.map { |s| s[:name] }).not_to include(:service_item)
    lookup_sources = test_instance.safe_send(:ws_lookup_sources)
    expect(lookup_sources.map { |s| s[:name] }).not_to include(:asset, :service_item, :group)
  end

  it 'removes asset when features_included? :cmdb is false for non-global IT workspace' do
    Workspace.find_by(template_type: Workspace::TEMPLATE_TYPE[:it]).make_current
    test_instance = Object.new.extend(Itil::BusinessObject::Fields)

    allow(test_instance).to receive(:current_account).and_return(Account.current)
    allow(Account.current).to receive(:features_included?).with(:cmdb).and_return(false)
    allow(Account.current).to receive(:itil_enabled?).and_return(true)

    lookup_sources = test_instance.safe_send(:ws_lookup_sources)
    expect(lookup_sources.map { |s| s[:name] }).not_to include(:asset)
  end

  it ':append_label_for_auto_complete should append records with custom object meta data' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::Helpers)
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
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
    local_ent_fld_data4 = dummy_entity_field_data( name: 'users', label: 'users', type: 'AUTO_COMPLETE', position: 4,
      field_options: { 'field_type' => '1', 'source_id' => '1' } )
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
        data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text', 'users' => Account.current.users.first.id }
      )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_paginated_lego_records).and_return(local_entity_records)

    # act
    output = test_instance.safe_send(
      :append_label_for_auto_complete,
      local_entity,
      local_entity_records
    )

    # assert
    expect(output.class).to eq(Hash)
    expect(output[:records].present?).to eq(true)

    # cleanup
    dummy_bo.delete
  end

  it ':handle_auto_field should return meta data for auto complete fields' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::Helpers)
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2,
      field_options: { 'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' }
    )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 3 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
      dummy_entity_records_data( data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text' } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_paginated_lego_records).and_return(local_entity_records)

    # act
    output = test_instance.safe_send(
      :handle_auto_field,
      { -1 => ['lookup'] },
      local_records_data.first['data'].symbolize_keys,
      local_entity
    )

    # assert
    expect(output.class).to eq(Hash)

    # cleanup
    dummy_bo.delete
  end

  it ':service_items_dropdown_field_hash should handle section fields' do
    # arrange
    cat_item_category = create_service_category
    cat_item_with_sec_field = create_service_item_with_dynamic_section(cat_item_category.id, section_field_type: :custom_dropdown)
    cat_item_with_sec_field.reload
    dynamic_section = cat_item_with_sec_field.fields.first
    section_field = dynamic_section.fields.first
    local_ent_data = dummy_lego_entity_data
    local_ent_fld_data = dummy_entity_field_data(
      field_options: {
        'catalog_item_id' => cat_item_with_sec_field.id,
        'field_id' => section_field.id
      }
    )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(local_ent_fld_data)
    local_entity = Lego::LegoEntity.new(local_ent_data)

    # act
    output = Object.new.extend(Itil::BusinessObject::Helpers).safe_send(
      :service_items_dropdown_field_hash,
      local_entity.fields.first,
      cat_item_with_sec_field.id
    )

    # assert
    expect(output.class).to eq(Array)

    # cleanup
    cat_item_category.destroy
    cat_item_with_sec_field.destroy
  end

  it ':fetch_paginated_lego_records should fetch records with next page link/filter' do
    # arrange
    local_records_data = [dummy_entity_records_data]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_records_data.first['entity_id'].to_i
    )
    allow(Lego::LegoRecord).to receive(:fetch_records).and_return(local_entity_records)
    allow(Lego::LegoRecord).to receive(:where).and_return(local_entity_records)
    test_instance = Object.new.extend(Itil::BusinessObject::LegoUtil)
    allow(test_instance).to receive(:convertable_record?).and_return(true)

    # act
    output1 = test_instance.safe_send(
      :fetch_paginated_lego_records,
      local_records_data.first['entity_id'],
      Faker::Internet.url
    )

    output2 = test_instance.safe_send(
      :fetch_paginated_lego_records,
      local_records_data.first['entity_id'],
      nil,
      {}
    )

    # assert
    expect(output1.class).to eq(LegoRecords)
    expect(output2.class).to eq(LegoRecords)
  end

  it ':fetch_lego_records_count should fetch total records count' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::LegoUtil)
    dummy_response = { count: Faker::Number.number(digits: 2) }
    allow(Lego::LegoRecord).to receive(:count).and_return(dummy_response)

    # act
    output = test_instance.safe_send(
      :fetch_lego_records_count,
      Faker::Number.number(digits: 6)
    )

    # assert
    expect(output).to eq(dummy_response[:count])
  end

  it ':create_lego_entity should successfully create lego entity' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::LegoUtil)
    local_ent_data = dummy_lego_entity_data
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    local_entity = Lego::LegoEntity.new(local_ent_data)
    allow(Lego::LegoEntity).to receive(:new).and_return(local_entity)

    # act
    output = test_instance.safe_send(
      :create_lego_entity,
      local_ent_data.with_indifferent_access,
      true
    )

    # assert
    expect(output.class).to eq(Lego::LegoEntity)

    # cleanup
    dummy_bo.delete
  end

  it 'Va::ReaderNode#reader_filter_query should match number fields to lookup values' do
    test_instance = Object.new.extend(Va::ReaderNode)
    condition = { name: 'bo_display_id', operator: 'is',
      parent_value: 'service_request_fields', value: { id: '1', value: 'dummy'},
      item_id: '33', field_id: 'bacdab3f-59aa-4c33-a328-70bf7f873375' }
    evaluate_on = Account.current.tickets.first
    field_hash = { 'bo_display_id' => 'NUMBER' }
    allow(test_instance).to receive(:decode_node).and_return(condition)
    query = {}

    test_instance.safe_send(:reader_filter_query, condition, evaluate_on, field_hash, query)

    expect(query['bo_display_id']).to eq('1')
  end

  it 'Va::ReaderNode#fetch_reader should match the condition with flag' do
    test_instance = Object.new.extend(Va::ReaderNode)
    node = Object.new
    node.define_singleton_method(:data) { { all: [], label_id: 'Reader Node', wf_node: 50001} }
    node.define_singleton_method(:wf_node) { 50001 }
    evaluate_on = Account.current.tickets.first

    # Mock workflow object and methods
    workflow = Object.new
    workflow.define_singleton_method(:id) { 12345 }
    test_instance.define_singleton_method(:workflow) { workflow }
    test_instance.define_singleton_method(:workflow_id) { workflow.id }
    test_instance.define_singleton_method(:id) { 112244 }

    allow(test_instance).to receive(:custom_object).and_return(nil)
    allow(test_instance).to receive(:load_context_data).and_return({})

    # without reader node matching values
    context_store = test_instance.eval_reader(node, evaluate_on)
    # expect(context_store['50001']['bo_records']).to be_falsey

    allow(test_instance).to receive(:custom_object).and_return({ name: 'reader_node'})
    # with reader node matching values
    context_store = test_instance.eval_reader(node, evaluate_on)
    expect(context_store['50001']['bo_records']).to be_truthy
  end

  it 'Itil::BusinessObject::DropdownValueResolver should validate custom object lookups' do
    local_ent_data = dummy_lego_entity_data
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(dummy_entity_field_data)
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [ dummy_entity_records_data(data: { 'bo_display_id' => 1, 'identity' => 'dummy_id_text' }) ]
    local_entity_records = LegoRecords.new( { records: local_records_data }, Lego::LegoRecord, local_entity.id.to_i )
    test_instance = Itil::BusinessObject::DropdownValueResolver.new(local_entity)
    allow(test_instance).to receive(:load_bo).and_return(local_entity)
    allow(test_instance).to receive(:fetch_lego_records_by_cond).and_return(local_entity_records)

    test_instance.instance_variable_set( '@lookup_field', local_entity.fields.first )
    output = test_instance.safe_send( :valid_custom_object?, Faker::Number.number(digits: 4) )

    expect(output).to eq(true)

    dummy_bo.delete
  end

  it 'LookupFields::HandlerMethods should identify and extract BO datasource' do
    test_instance = Object.new.extend(LookupFields::HandlerMethods)
    expect(test_instance.safe_send(:bo_lookup_datasource?, 'bo_123')).to eq(true)
    expect(test_instance.safe_send(:bo_lookup_datasource?, 'invalid_source')).to eq(false)
    expect(test_instance.safe_send(:bo_id_from_datasource, 'bo_123')).to eq('123')
  end

  it ':handle_dd_field should return nil when category not present' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::Helpers)
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2,
      field_options: { 'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' }
    )
    local_ent_fld_data4 = dummy_entity_field_data( name: 'category', label: 'Category', type: 'SECTION', position: 3,
      field_options:  [{ name: 'category', label: 'Category', type: 'AUTO_COMPLETE', position: 1 },
                      { name: 'sub_category', label: 'Sub-Category', type: 'AUTO_COMPLETE', position: 2 },
                      { name: 'item_category', label: 'Item', type: 'AUTO_COMPLETE', position: 3 }]
      )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 4 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3,
      local_ent_fld_data4
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
       dummy_entity_records_data( data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text', 'category' => nil, 'category' => 1, 'sub_category' => 2, 'item_category' => 3 } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_multiple_lego_records).and_return(local_entity_records)
    allow(test_instance).to receive(:custom_field_name).and_return('test')
    allow_any_instance_of(Helpdesk::TicketField).to receive(:category_field?).and_return(false)
    allow(test_instance).to receive(:collect_field_value).and_return([[1, 2, 3], {category_value: 1, sub_category_value: 2, item_category_value: 3}])
    category_field = @account.ticket_fields.category_field
    output = test_instance.safe_send( :handle_dd_field, {0 => {category_field.id => ['category', %w[category sub_category item_category]]}}, local_records_data.first['data'].symbolize_keys)
    # assert
    expect(output['category'][:nested_fields].values[0]).to eq(nil)
  end

  it 'should handle dependent dropdown field' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::Helpers)
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2,
      field_options: { 'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' }
    )
    local_ent_fld_data4 = dummy_entity_field_data( name: 'category', label: 'Category', type: 'SECTION', position: 3,
      field_options:  [{ name: 'category', label: 'Category', type: 'AUTO_COMPLETE', position: 1 },
                      { name: 'sub_category', label: 'Sub-Category', type: 'AUTO_COMPLETE', position: 2 },
                      { name: 'item_category', label: 'Item', type: 'AUTO_COMPLETE', position: 3 }]
      )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 4 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3,
      local_ent_fld_data4
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
       dummy_entity_records_data( data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text', 'category' => nil, 'category' => 1, 'sub_category' => 2, 'item_category' => 3 } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_multiple_lego_records).and_return(local_entity_records)
    allow(test_instance).to receive(:custom_field_name).and_return('test')
    allow_any_instance_of(Helpdesk::TicketField).to receive(:category_field?).and_return(false)
    allow(test_instance).to receive(:collect_field_value).and_return([[1, 2, 3], {category_value: 1, sub_category_value: 2, item_category_value: 3}])
    allow(test_instance).to receive(:dd_value).and_return(nil)
    category_field = @account.ticket_fields.category_field
    output = test_instance.safe_send( :handle_dd_field, {0 => {category_field.id => ['category', %w[category sub_category item_category]]}}, local_records_data.first['data'].symbolize_keys)
    expect(output['category'][:nested_fields].values.is_a?(Array)).to eq(true)
  end

  it 'should handle dependent dropdown field for service item' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::Helpers)
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2,
      field_options: { 'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' }
    )
    local_ent_fld_data4 = dummy_entity_field_data( name: 'category', label: 'Category', type: 'SECTION', position: 3,
      field_options:  [{ name: 'category', label: 'Category', type: 'AUTO_COMPLETE', position: 1 },
                      { name: 'sub_category', label: 'Sub-Category', type: 'AUTO_COMPLETE', position: 2 },
                      { name: 'item_category', label: 'Item', type: 'AUTO_COMPLETE', position: 3 }]
      )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 4 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3,
      local_ent_fld_data4
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
       dummy_entity_records_data( data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text', 'category' => nil, 'category' => 1, 'sub_category' => 2, 'item_category' => 3 } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_multiple_lego_records).and_return(local_entity_records)
    allow(test_instance).to receive(:custom_field_name).and_return('test')
    allow_any_instance_of(Helpdesk::TicketField).to receive(:category_field?).and_return(false)
    allow(test_instance).to receive(:collect_field_value).and_return([[1, 2, 3], {category_value: 1, sub_category_value: 2, item_category_value: 3}])
    allow(test_instance).to receive(:dd_value).and_return(nil)
    category_field = @account.ticket_fields.category_field
    output = test_instance.safe_send( :handle_dd_field, {5 => {category_field.id => {'category' => %w[category sub_category item_category]}}}, local_records_data.first['data'].symbolize_keys)
    expect(output['category'][:nested_fields].values.is_a?(Array)).to eq(true)
  end

  it 'should handle dropdown field for service item' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::Helpers)
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2,
      field_options: { 'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' }
    )
    local_ent_fld_data4 = dummy_entity_field_data( name: 'category', label: 'Category', type: 'SECTION', position: 3,
      field_options:  [{ name: 'category', label: 'Category', type: 'AUTO_COMPLETE', position: 1 },
                      { name: 'sub_category', label: 'Sub-Category', type: 'AUTO_COMPLETE', position: 2 },
                      { name: 'item_category', label: 'Item', type: 'AUTO_COMPLETE', position: 3 }]
      )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 4 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3,
      local_ent_fld_data4
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
       dummy_entity_records_data( data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text', 'category' => nil, 'category' => 1, 'sub_category' => 2, 'item_category' => 3 } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_multiple_lego_records).and_return(local_entity_records)
    allow(test_instance).to receive(:custom_field_name).and_return('test')
    allow_any_instance_of(Helpdesk::TicketField).to receive(:category_field?).and_return(false)
    allow(test_instance).to receive(:collect_field_value).and_return([[1, 2, 3], {category_value: 1, sub_category_value: 2, item_category_value: 3}])
    allow(test_instance).to receive(:dd_value).and_return(nil)
    allow(test_instance).to receive(:dropdown_value).and_return({agent_1_dropdown_value: "Second Choice"})
    category_field = @account.ticket_fields.category_field
    output = test_instance.safe_send( :handle_dropdown_field, {5 => {category_field.id => {'category' => %w[category sub_category item_category]}}}, local_records_data.first['data'].symbolize_keys, local_entity)
    expect(output[:category]).to eq(1)
  end

  it 'should handle dropdown field for non service item' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::Helpers)
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2,
      field_options: { 'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' }
    )
    local_ent_fld_data4 = dummy_entity_field_data( name: 'category', label: 'Category', type: 'SECTION', position: 3,
      field_options:  [{ name: 'category', label: 'Category', type: 'AUTO_COMPLETE', position: 1 },
                      { name: 'sub_category', label: 'Sub-Category', type: 'AUTO_COMPLETE', position: 2 },
                      { name: 'item_category', label: 'Item', type: 'AUTO_COMPLETE', position: 3 }]
      )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 4 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3,
      local_ent_fld_data4
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
       dummy_entity_records_data( data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text', 'category' => nil, 'category' => 1, 'sub_category' => 2, 'item_category' => 3 } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_multiple_lego_records).and_return(local_entity_records)
    allow(test_instance).to receive(:custom_field_name).and_return('test')
    allow_any_instance_of(Helpdesk::TicketField).to receive(:category_field?).and_return(false)
    allow(test_instance).to receive(:collect_field_value).and_return([[1, 2, 3], {category_value: 1, sub_category_value: 2, item_category_value: 3}])
    allow(test_instance).to receive(:dd_value).and_return(nil)
    allow(test_instance).to receive(:dropdown_value).and_return(nil)
    category_field = @account.ticket_fields.category_field
    output = test_instance.safe_send( :handle_dropdown_field, {0 => {category_field.id => {'category' => %w[category sub_category item_category]}}}, local_records_data.first['data'].symbolize_keys, local_entity)
    expect(output[:category]).to eq(1)
  end

  it 'should handle dropdown field for ticket priority field' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::Helpers)
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    priority_field = @account.ticket_fields_from_cache.detect { |f| f.name == 'priority' }
    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2,
      field_options: { 'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' }
    )
    local_ent_fld_data4 = dummy_entity_field_data( name: 'dropdown', label: 'dropdown', type: 'DROPDOWN', position: 3,
      field_options:  { 'field_id' => priority_field.id, 'source_id' => '0', 'field_type' => '2' }
    )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 4 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3,
      local_ent_fld_data4
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
       dummy_entity_records_data( data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text', 'dropdown' => 'Low' } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_multiple_lego_records).and_return(local_entity_records)
    allow(test_instance).to receive(:collect_field_value).and_return([[1], { dropdown_value: 1 }])
    allow(test_instance).to receive(:dropdown_value).and_return({ dropdown_value: 'Low' })
    output = test_instance.safe_send(:handle_dropdown_field, { 0 => { priority_field.id => ["dropdown"] }}, local_records_data.first['data'].symbolize_keys, local_entity)
    expect(output[:dropdown]).to eq(1)
    expect(output[:dropdown_value]).to eq('Low')
  end

  it 'should handle dropdown field for problem priority field' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::Helpers)
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    priority_field = @account.problem_fields_from_cache.detect { |f| f.name == 'priority' }
    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2,
      field_options: { 'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' }
    )
    local_ent_fld_data4 = dummy_entity_field_data( name: 'dropdown', label: 'dropdown', type: 'DROPDOWN', position: 3,
      field_options:  { 'field_id' => priority_field.id, 'source_id' => '1', 'field_type' => '2' }
    )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 4 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3,
      local_ent_fld_data4
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
       dummy_entity_records_data( data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text', 'dropdown' => 'Low' } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_multiple_lego_records).and_return(local_entity_records)
    allow(test_instance).to receive(:collect_field_value).and_return([[1], { dropdown_value: 1 }])
    allow(test_instance).to receive(:dropdown_value).and_return({dropdown_value: 'Low'})
    output = test_instance.safe_send(:handle_dropdown_field, { 1 => { priority_field.id => ["dropdown"] }}, local_records_data.first['data'].symbolize_keys, local_entity)
    expect(output[:dropdown]).to eq(1)
    expect(output[:dropdown_value]).to eq('Low')
  end

  it 'should handle dropdown field for change priority field' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::Helpers)
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    priority_field = @account.change_fields_from_cache.detect { |f| f.name == 'priority' }
    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2,
      field_options: { 'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' }
    )
    local_ent_fld_data4 = dummy_entity_field_data( name: 'dropdown', label: 'dropdown', type: 'DROPDOWN', position: 3,
      field_options:  { 'field_id' => priority_field.id, 'source_id' => '2', 'field_type' => '2' }
    )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 4 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3,
      local_ent_fld_data4
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
       dummy_entity_records_data( data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text', 'dropdown' => 'Low' } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_multiple_lego_records).and_return(local_entity_records)
    allow(test_instance).to receive(:collect_field_value).and_return([[1], { dropdown_value: 1 }])
    allow(test_instance).to receive(:dropdown_value).and_return({ dropdown_value: 'Low' })
    output = test_instance.safe_send(:handle_dropdown_field, { 2 => { priority_field.id => ["dropdown"] }}, local_records_data.first['data'].symbolize_keys, local_entity)
    expect(output[:dropdown]).to eq(1)
    expect(output[:dropdown_value]).to eq('Low')
  end

  it 'should handle dropdown field for release priority field' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::Helpers)
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    priority_field = @account.release_fields_from_cache.detect { |f| f.name == 'priority' }
    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2,
      field_options: { 'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' }
    )
    local_ent_fld_data4 = dummy_entity_field_data( name: 'dropdown', label: 'dropdown', type: 'DROPDOWN', position: 3,
      field_options:  { 'field_id' => priority_field.id, 'source_id' => '3', 'field_type' => '2' }
    )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 4 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3,
      local_ent_fld_data4
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
       dummy_entity_records_data( data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text', 'dropdown' => 'Low' } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_multiple_lego_records).and_return(local_entity_records)
    allow(test_instance).to receive(:collect_field_value).and_return([[1], { dropdown_value: 1 }])
    allow(test_instance).to receive(:dropdown_value).and_return({ dropdown_value: 'Low' })
    output = test_instance.safe_send(:handle_dropdown_field, { 3 => { priority_field.id => ["dropdown"] }}, local_records_data.first['data'].symbolize_keys, local_entity)
    expect(output[:dropdown]).to eq(1)
    expect(output[:dropdown_value]).to eq('Low')
  end

  it 'should handle dropdown field for requester language field' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::Helpers)
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    language_field = @account.contact_form.fields.detect { |f| f.name == 'language' }
    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2,
      field_options: { 'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' }
    )
    local_ent_fld_data4 = dummy_entity_field_data( name: 'language', label: 'language', type: 'DROPDOWN', position: 5,
      field_options:  { 'field_id' => language_field.id, 'source_id' => '4', 'field_type' => '2' }
    )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 4 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3,
      local_ent_fld_data4
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
       dummy_entity_records_data( data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text', 'language' => 'English' } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_multiple_lego_records).and_return(local_entity_records)
    allow(test_instance).to receive(:collect_field_value).and_return([['en-US'], { language_value: 'English' }])
    allow(test_instance).to receive(:dropdown_value).and_return({ language_value: 'English' })
    output = test_instance.safe_send(:handle_dropdown_field, { 4 => { language_field.id => ['language'] }}, local_records_data.first['data'].symbolize_keys, local_entity)
    expect(output[:language_value]).to eq('English')
  end

  it 'should handle not dropdown field for other modules' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::Helpers)
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end
    language_field = @account.contact_form.fields.detect { |f| f.name == 'language' }
    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2,
      field_options: { 'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' }
    )
    local_ent_fld_data4 = dummy_entity_field_data( name: 'language', label: 'language', type: 'DROPDOWN', position: 5,
      field_options:  { 'field_id' => language_field.id, 'source_id' => '5', 'field_type' => '2' }
    )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 4 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3,
      local_ent_fld_data4
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
       dummy_entity_records_data( data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text', 'language' => 'English' } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(true)
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_multiple_lego_records).and_return(local_entity_records)
    allow(test_instance).to receive(:collect_field_value).and_return([['en-US'], { language_value: nil }])
    allow(test_instance).to receive(:dropdown_value).and_return({ language_value: nil })
    output = test_instance.safe_send(:handle_dropdown_field, { 5 => { language_field.id => ['language'] }}, local_records_data.first['data'].symbolize_keys, local_entity)
    expect(output[:language_value]).to eq(nil)
  end

  it 'should test modify_field_hash with multiple service item' do
    field_hash = {1 => {"8a46fb73-057d-4dcc-b158-4b49d9423199" => ["agent_1_dropdown"]}}
    source_id = 5
    test_instance = Object.new.extend(Itil::BusinessObject::Helpers)
    catalog_item_id, _val = test_instance.safe_send(:modify_field_hash, source_id, field_hash)
    expect(catalog_item_id.is_a?(Array)).to eq(true)
  end

  it 'should test validate field label, Id as field name' do
    test_instance =  Itil::BusinessObjectsController.new()
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => Faker::Lorem.characters(number: 5),
        'unique_attributes' => 'name'
      }
    )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(dummy_entity_field_data)
    local_entity = Lego::LegoEntity.new(local_ent_data)
    dummy_bo = create_business_object({ 'id' => local_entity.id, 'title' => local_entity.title })
    params = { id: dummy_bo.id, title: local_ent_data['title'], 'fields' => local_ent_data['fields']}
    allow_any_instance_of(Itil::BusinessObjectsController).to receive(:params).and_return(params)
    test_instance.instance_variable_set('@item', dummy_bo)
    begin
      test_instance.safe_send(:validate_field_label)
    rescue
      expect(test_instance.instance_variable_get('@errors').first.message == "Invalid field name").to eq(false)
    end
  end

  context 'Business object fields' do

    it 'should fetch catalog items' do
      mock_instance = Object.new.extend(Itil::BusinessObject::Fields)
      allow(mock_instance).to receive(:current_account).and_return(Account.current)

      primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
      category = create_service_category(nil, workspace_id: primary_workspace.display_id)
      item = create_service_item(category.id, {workspace_id: primary_workspace.display_id})
      fetched_item = mock_instance.fetch_item_from_cache(item.id)
      expect(fetched_item).to eql(item)
    ensure

    end

    it 'should fetch catalog items with custom fields' do
      mock_instance = Object.new.extend(Itil::BusinessObject::Fields)
      allow(mock_instance).to receive(:current_account).and_return(Account.current)

      primary_workspace = Account.current.workspaces.find_by(primary: true).make_current
      category = create_service_category(nil, workspace_id: primary_workspace.display_id)
      item = create_service_item_with_custom_fields(category.id, {workspace_id: primary_workspace.display_id, label_value: [:requester, :agent, :asset]})
      fetched_item = mock_instance.list_service_catalog_fields(item.id)
      expect(fetched_item).to be_empty
    ensure

    end
  end

  it 'should handle dropdown field for service catalog shared fields' do
    # arrange
    test_instance = Object.new.extend(Itil::BusinessObject::Helpers)
    local_ent_data = dummy_lego_entity_data(
      form_options: {
        'fs_identity_fields' => 'identity',
        'unique_attributes' => 'name'
      }
    )
    dummy_bo = Account.current.business_objects.new.tap do |business_object|
      business_object.lego_entity_id = local_ent_data['id']
      business_object.title = local_ent_data['title']
      business_object.id_field = true
      business_object.last_updated_user_id = Account.current.users.first.id
      business_object.save
    end

    local_ent_fld_data1 = dummy_entity_field_data( name: 'bo_display_id', label: 'Record ID', type: 'NUMBER', position: 1 )
    local_ent_fld_data2 = dummy_entity_field_data( name: 'lookup', label: 'lookup', type: 'AUTO_COMPLETE', position: 2,
      field_options: { 'custom_object_id' => dummy_bo.id.to_s, 'field_type' => '1', 'source_id' => '-1' }
    )
    local_ent_fld_data4 = dummy_entity_field_data( name: 'dropdown', label: 'dropdown', type: 'DROPDOWN', position: 3,
      field_options:  { 'field_id' => 'shared-field-uuid-1', 'source_id' => '6', 'field_type' => '2' }
    )
    local_ent_fld_data3 = dummy_entity_field_data( name: 'identity', label: 'identity', type: 'TEXT', position: 4 )
    local_ent_data['fields'] ||= []
    local_ent_data['fields'].push(
      local_ent_fld_data1,
      local_ent_fld_data2,
      local_ent_fld_data3,
      local_ent_fld_data4
    )
    local_entity = Lego::LegoEntity.new(local_ent_data)
    local_records_data = [
       dummy_entity_records_data( data: { 'bo_display_id' => 1, 'lookup' => 1, 'identity' => 'dummy_id_text', 'dropdown' => 'choice-1' } )
    ]
    local_entity_records = LegoRecords.new(
      { records: local_records_data },
      Lego::LegoRecord,
      local_entity.id.to_i
    )
    allow_any_instance_of(Account).to receive(:co_lookup_field_type?).and_return(false)
    allow(test_instance).to receive(:load_entity).and_return(local_entity)
    allow(test_instance).to receive(:fetch_multiple_lego_records).and_return(local_entity_records)
    allow(test_instance).to receive(:collect_field_value).and_return([['choice-1'], { dropdown_value: 'choice-1' }])
    allow(test_instance).to receive(:dropdown_value).and_return({ dropdown_value: 'Option 1' })

    # act
    output = test_instance.safe_send(:handle_dropdown_field, { 6 => { 'shared-field-uuid-1' => ["dropdown"] }}, local_records_data.first['data'].symbolize_keys, local_entity)

    # assert - The input value is preserved and the converted value is added
    expect(output[:dropdown]).to eq('choice-1')
    expect(output[:dropdown_value]).to eq('Option 1')

    # cleanup
    dummy_bo.delete
  end
end
