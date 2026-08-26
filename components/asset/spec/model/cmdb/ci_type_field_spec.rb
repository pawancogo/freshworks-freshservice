# frozen_string_literal: true
require_relative '../../spec_helper'

module Cmdb
  RSpec.describe Cmdb::CiTypeField, type: :model do
    include Cmdb::CmdbTestHelper

    context 'choices query' do
      it 'should return choices under instance type when itam_dynamic_dropdown flag is disabled' do
        allow(Account).to receive(:current).and_return(@account)
        allow(Account.current).to receive(:itam_dynamic_dropdown?).and_return(false)
        cd_instance_type_field = @account.ci_type_fields.where('col_type = ? AND field_type=? AND column_name=?', 'dropdown', 'default_cd_instance_type', 'string_ci_02').first
        choices = cd_instance_type_field.choices
        expected_size = Cmdb::StaticDropDownField::INSTANCE_TYPE_LIST.uniq.size
        actual_size = choices.uniq.size
        expect(expected_size).to be_eql(actual_size)
      end

      it 'should return top 50 choices under instance type when itam_dynamic_dropdown flag is enabled' do
        Erm::Migrate::ItamDynamicDropdown.migrate
        @account.enable_itam_dynamic_dropdown!
        cd_instance_type_field = @account.ci_type_fields.where('col_type = ? AND field_type=? AND column_name=?', 'dropdown', 'default_cd_instance_type', 'string_ci_02').first
        choices = cd_instance_type_field.choices
        expected_size = Cmdb::StaticDropDownField::INSTANCE_TYPE_TOP_50.size
        actual_size = choices.uniq.size
        expect(expected_size).to be_eql(actual_size)
      end
    end

    context 'lookup fields' do
      before do
        @laptop_type = @account.ci_types.laptop
        @custom_field = create_ci_type_field({ ci_type_id: "#{@laptop_type.id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_2_fields', column_name: 'lf_bigint_ci_01', field_options: { data_source: '3', conditions: [{ name: 'department_id', operator: 'is', value: '5', display_name: 'HR' }] }, required: true })
        @custom_bo_field = create_ci_type_field({ ci_type_id: "#{@laptop_type.id}", col_type: 'dropdown', field_type: 'custom_lookup', table_name: 'cmdb_ci_level_2_fields', column_name: 'lf_bigint_ci_02', field_options: { data_source: 'bo_1', conditions: [] }, required: false })
      end

      it 'should match the data source name with agents and bo_id shall be nil for standard object' do
        expect(@custom_field.data_source_name).to eq(:agents)
        expect(@custom_field.bo_id).to be_nil
      end

      it 'should match the bo id for custom object' do
        expect(@custom_bo_field.data_source_name).to eq('bo_1')
        expect(@custom_bo_field.bo_id).to eq(1)
      end

      it 'should match lookup config base url if lookup field' do
        expect(@custom_field.all_lookup_field?).to be_truthy
        expect(@custom_field.lookup_config_base_url).to eq('/lookup_choices?module=asset')
      end
    end
  end
end
