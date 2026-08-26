# frozen_string_literal: true
require_relative '../../../../../spec/spec_helper'
Dir[Rails.root.join('/components/asset/spec/helpers/**/*.rb')].each { |file| require file }

describe Asset::ConfigItemBlueprint do
  include Cmdb::CmdbTestHelper

  describe 'JSON field verification' do
    it 'should render central_associations for ci_type with root_id' do
      expected_keys = %w(id created_at updated_at name label root_id)
      item = create_config_item(name: Faker::Lorem.word, ci_type_id: @account.ci_types.services.id)
      ci_json = Asset::ConfigItemBlueprint.render_as_json(item, view: :central_associations)
      (ci_json['ci_type'].keys & expected_keys).should be_eql(expected_keys)
    end

    it 'should render all fields of private_api_services_show view' do
      expected_keys = %w(id display_id name description asset_type_id impact usage_type asset_tag user_id department_id location_id agent_id group_id assigned_on created_at updated_at discovery_enabled end_of_life)
      item = create_config_item(ci_type_id: Cmdb::CiType.services.id)
      ci_json = described_class.render_as_json(item, view: :private_api_services_show)
      expect((ci_json.keys & expected_keys).count).to be_eql(expected_keys.count)
    end

    it 'should render all fields of private_api_services_index view' do
      expected_keys = %w(id display_id name description asset_type_id impact usage_type asset_tag user_id department_id location_id agent_id group_id assigned_on created_at updated_at discovery_enabled end_of_life)
      item = create_config_item(ci_type_id: Cmdb::CiType.services.id)
      ci_json = described_class.render_as_json(item, view: :private_api_services_index)
      expect((ci_json.keys & expected_keys).count).to be_eql(expected_keys.count)
    end
  end
end
