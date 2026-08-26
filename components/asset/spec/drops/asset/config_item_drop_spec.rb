# frozen_string_literal: true
require_relative '../../spec_helper'

describe Asset::ConfigItemDrop do
  include Cmdb::ProductHelper
  include Cmdb::CmdbTestHelper

  before_all do
    hardware_ci_type_id = @account.ci_types.find_by(label: 'Hardware').id
    @custom_field = create_ci_type_field({ci_type_id: hardware_ci_type_id, label: 'End of Life', col_type: 'date', field_type: 'custom_date', table_name: 'cmdb_ci_level_0_fields', column_name: 'datetime_ci_01'})
    @test_config_item = create_config_item({ci_type_id: hardware_ci_type_id, level_field_attributes: {"#{@custom_field.name}": Time.zone.now + 10.days}})
  end

  context 'config_item properties' do

    it 'should return default end_of_life value' do
      config_item_drop_obj = Asset::ConfigItemDrop.new(@test_config_item)
      config_item_drop_obj.end_of_life.should eql(@test_config_item.end_of_life.strftime(@account.date_type(:short_day_with_week)))
      config_item_drop_obj.end_of_life_iso.should eql(@test_config_item.end_of_life.iso8601)
    end

    it 'should return value for level field name containing foreign text' do
      hardware_ci_type_id = @account.ci_types.find_by(label: 'Hardware').id
      field = create_ci_type_field({ci_type_id: hardware_ci_type_id, label: 'امتحان', col_type: 'number', field_type: 'custom_number', table_name: 'cmdb_ci_level_0_fields', column_name: 'cf_int01'})
      create_nested_custom_field(ci_type_id: hardware_ci_type_id)
      @test_config_item = create_config_item({ci_type_id: hardware_ci_type_id, level_field_attributes: {"#{field.name}": 12345}})
      config_item_drop_obj = Asset::ConfigItemDrop.new(@test_config_item)
      placeholder_value = config_item_drop_obj.before_method('امتحان')
      expect(placeholder_value).to eq(12345)
    end

    it 'should return value for lookup level fields' do
      hardware_ci_type = @account.ci_types.find_by(label: 'Hardware')
      hardware_ci_type_id = hardware_ci_type.id
      location = @account.cmdb_locations.find_by!(name: 'Japan')
      field = create_ci_type_field({
                                     label: 'location_lookup',
                                     ci_type_id: hardware_ci_type_id.to_s,
                                     col_type: 'dropdown',
                                     field_type: 'custom_lookup',
                                     table_name: 'cmdb_ci_level_0_fields',
                                     column_name: 'lf_bigint_ci_01',
                                     field_options: { data_source: '1', conditions: [] },
                                     required: true
                                   })
      hardware_ci_type.remove_instance_variable(:@path_field_objs) if hardware_ci_type.instance_variable_defined?(:@path_field_objs)
      @account.clear_ci_type_fields_from_cache
      create_nested_custom_field(ci_type_id: hardware_ci_type_id)
      @test_config_item = create_config_item({
                                               ci_type_id: hardware_ci_type_id,
                                               level_field_attributes: { field.name => location.id }
                                             }).reload
      config_item_drop_obj = Asset::ConfigItemDrop.new(@test_config_item)
      placeholder_key = Cmdb::CmdbHelper.custom_parameterize(field.label)
      placeholder_value = config_item_drop_obj.before_method(placeholder_key)
      expect(placeholder_value).to eq(location.name)
    end
  end
end
