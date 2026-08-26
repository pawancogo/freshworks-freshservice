# frozen_string_literal: true
require_relative '../../../spec_helper'
module Cmdb
  RSpec.describe Admin::DiscoveryHubController, type: :controller, v2_controller: true do
    routes { Cmdb::Engine.routes }
    include(JsonPattern)
    include(Cmdb::CmdbTestHelper)
    include Cmdb::ProductHelper

    before do
      setup
      common_setup
    end
    @@before_all_run = false

    def common_setup
      return if @@before_all_run
      Account.current.config_items.destroy_all
      @@before_all_run = true
    end

    it 'should return used_basic_discovery as true if discovery sources are present' do
      create_config_item({ author_type: 'Itil::Probe', ci_type_id: Cmdb::CiType.hardware.id})
      get(:meta, controller_params)
      expect(response).to be_successful
      expect(JSON.parse(response.body)['used_basic_discovery']).to eq(true)
    end

    it 'should return used_basic_discovery as false if discovery sources are present' do
      create_config_item({ author_type: 'User', ci_type_id: Cmdb::CiType.hardware.id})
      get(:meta, controller_params)
      expect(response).to be_successful
      expect(JSON.parse(response.body)['used_basic_discovery']).to eq(false)
    end

    it 'should return deprecated_cloud_assets_present as true if a deprecated cloud asset is present' do
      create_config_item({ author_type: 'Itil::Probe', ci_type_id: Cmdb::CiType.find_by(ref_id: Cmdb::ConfigItem::DEPRECATED_CLOUD_ASSET_TYPES.first).id })
      get(:meta, controller_params)
      expect(response).to be_successful
      expect(JSON.parse(response.body)['deprecated_cloud_assets_present']).to eq(true)
    end

    it 'should return deprecated_cloud_assets_present as false if no deprecated cloud asset is present' do
      create_config_item({ author_type: 'User', ci_type_id: Cmdb::CiType.hardware.id })
      get(:meta, controller_params)
      expect(response).to be_successful
      expect(JSON.parse(response.body)['deprecated_cloud_assets_present']).to eq(false)
    end
  end
end
