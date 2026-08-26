# frozen_string_literal: true
require 'spec_helper'

describe NullifyCustomFields::CiType do
  include Cmdb::CmdbTestHelper
  include Cmdb::ProductHelper

  before_all do
    @account.config_items.destroy_all
    @ci_type = Cmdb::CiType.hardware
  end

  it 'should push all asset containing deleted text field' do
    ci_type_field = create_ci_type_field(ci_type_id: @ci_type.id)
    assets = 3.times.with_object([]) { |_i, arr| arr << create_config_item(ci_type_id: @ci_type.id) }
    assets.sample(2).each { |asset| asset.update({level_field_attributes: {ci_type_field.name => Faker::Lorem.word}}) }

    nullify_deleted_field_count = 0
    allow_any_instance_of(Cmdb::ConfigItem).to receive(:nullify_deleted_fields_in_analytics) { nullify_deleted_field_count += 1 }

    ci_type_field.update(deleted: true)
    NullifyCustomFields::CiType.new.perform({ ci_type_field_id: ci_type_field.id, col_array: [ci_type_field.column_name], dom_type: ci_type_field.dom_type })

    assert_equal 2, nullify_deleted_field_count
    assert_equal 0, Cmdb.const_get("CiLevel_#{@ci_type.depth}Field").where("#{ci_type_field.column_name} IS NOT NULL").count
  end

  it 'should push all asset containing deleted number field' do
    ci_type_field = create_ci_type_field({ ci_type_id: @ci_type.id, field_type: 'custom_number', col_type: 'number', column_name: 'decimal_ci_01' })
    assets = 3.times.with_object([]) { |_i, arr| arr << create_config_item(ci_type_id: @ci_type.id) }
    assets.sample(2).each { |asset| asset.update({level_field_attributes: {ci_type_field.name => Faker::Number.decimal(l_digits: 3)}}) }

    nullify_deleted_field_count = 0
    allow_any_instance_of(Cmdb::ConfigItem).to receive(:nullify_deleted_fields_in_analytics) { nullify_deleted_field_count += 1 }

    ci_type_field.update(deleted: true)
    NullifyCustomFields::CiType.new.perform({ ci_type_field_id: ci_type_field.id, col_array: [ci_type_field.column_name], dom_type: ci_type_field.dom_type })

    assert_equal 2, nullify_deleted_field_count
    assert_equal 0, Cmdb.const_get("CiLevel_#{@ci_type.depth}Field").where("#{ci_type_field.column_name} IS NOT NULL").count
  end

  it 'should push all asset containing deleted checkbox field' do
    ci_type_field = create_ci_type_field({ ci_type_id: @ci_type.id, field_type: 'custom_checkbox', col_type: 'checkbox', column_name: 'boolean_ci_01' })
    assets = 3.times.with_object([]) { |_i, arr| arr << create_config_item(ci_type_id: @ci_type.id) }
    assets.sample(2).each { |asset| asset.update({level_field_attributes: {ci_type_field.name => 1}}) }

    nullify_deleted_field_count = 0
    allow_any_instance_of(Cmdb::ConfigItem).to receive(:nullify_deleted_fields_in_analytics) { nullify_deleted_field_count += 1 }

    ci_type_field.update(deleted: true)
    NullifyCustomFields::CiType.new.perform({ ci_type_field_id: ci_type_field.id, col_array: [ci_type_field.column_name], dom_type: ci_type_field.dom_type })

    assert_equal 2, nullify_deleted_field_count
    assert_equal 0, Cmdb.const_get("CiLevel_#{@ci_type.depth}Field").where("#{ci_type_field.column_name} != 0").count
  end

  it 'should push all asset containing deleted date field' do
    ci_type_field = create_ci_type_field({ ci_type_id: @ci_type.id, field_type: 'custom_date', col_type: 'date', column_name: 'datetime_ci_04' })
    assets = 3.times.with_object([]) { |_i, arr| arr << create_config_item(ci_type_id: @ci_type.id) }
    assets.sample(2).each { |asset| asset.update({level_field_attributes: {ci_type_field.name => Time.zone.now}}) }

    nullify_deleted_field_count = 0
    allow_any_instance_of(Cmdb::ConfigItem).to receive(:nullify_deleted_fields_in_analytics) { nullify_deleted_field_count += 1 }

    ci_type_field.update(deleted: true)
    NullifyCustomFields::CiType.new.perform({ ci_type_field_id: ci_type_field.id, col_array: [ci_type_field.column_name], dom_type: ci_type_field.dom_type })

    assert_equal 2, nullify_deleted_field_count
    assert_equal 0, Cmdb.const_get("CiLevel_#{@ci_type.depth}Field").where("#{ci_type_field.column_name} IS NOT NULL").count
  end

  it 'should push all asset containing deleted dropdown field' do
    ci_type_field = create_ci_type_field({ci_type_id: @ci_type.id, field_type: 'custom_dropdown', col_type: 'dropdown'})
    assets = 3.times.with_object([]) { |_i, arr| arr << create_config_item(ci_type_id: @ci_type.id) }
    assets.sample(2).each { |asset| asset.update({level_field_attributes: {ci_type_field.name => ci_type_field.picklist_values.first.value}}) }

    nullify_deleted_field_count = 0
    allow_any_instance_of(Cmdb::ConfigItem).to receive(:nullify_deleted_fields_in_analytics) { nullify_deleted_field_count += 1 }

    ci_type_field.update(deleted: true)
    NullifyCustomFields::CiType.new.perform({ ci_type_field_id: ci_type_field.id, col_array: [ci_type_field.column_name], dom_type: ci_type_field.dom_type })

    assert_equal 2, nullify_deleted_field_count
    assert_equal 0, Cmdb.const_get("CiLevel_#{@ci_type.depth}Field").where("#{ci_type_field.column_name} IS NOT NULL").count
  end

  it 'should push all asset containing deleted nested field' do
    ci_type_field = create_nested_custom_field({ci_type_id: @ci_type.id})
    assets = 3.times.with_object([]) { |_i, arr| arr << create_config_item(ci_type_id: @ci_type.id) }
    assets.sample(2).each { |asset| asset.update({level_field_attributes: {ci_type_field.name => nested_field_hash(ci_type_field)[:field_values]}}) }

    nullify_deleted_field_count = 0
    allow_any_instance_of(Cmdb::ConfigItem).to receive(:nullify_deleted_fields_in_analytics) { nullify_deleted_field_count += 1 }

    ci_type_field.update(deleted: true)
    NullifyCustomFields::CiType.new.perform({ ci_type_field_id: ci_type_field.id, col_array: [ci_type_field.column_name], dom_type: ci_type_field.dom_type })

    assert_equal 2, nullify_deleted_field_count
    assert_equal 0, Cmdb.const_get("CiLevel_#{@ci_type.depth}Field").where("#{ci_type_field.column_name} IS NOT NULL").count
  end
end
