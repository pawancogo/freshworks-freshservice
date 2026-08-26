# frozen_string_literal: true
module Cmdb
  module Admin
    class DiscoveryHubController < Cmdb::ApplicationController
      skip_before_action :load_object, only: [:meta]
      def meta
        @response_data = { used_basic_discovery: discovery_sources_present? , deprecated_cloud_assets_present: deprecated_cloud_assets_present? }
        render '/response'
      end

      private

      def discovery_sources_present?
        Cmdb::SourceMapping.exists?(['source_id in (?)', Cmdb::CmdbHelper::BASIC_DISCOVERY_AUTHORS_SOURCE_IDS])
      end

      def deprecated_cloud_assets_present?
        Cmdb::ConfigItem.active.joins(:ci_type).where(cmdb_ci_types: { ref_id: Cmdb::ConfigItem::DEPRECATED_CLOUD_ASSET_TYPES }).exists?
      end
    end
  end
end
