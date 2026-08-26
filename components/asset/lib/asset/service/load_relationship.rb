# frozen_string_literal: true
module Asset
  module Service
    class LoadRelationship < Asset::LoadRelationship
      def initialize(args)
        super(args)
        @unique_service_ids = Set.new
      end

      private

      attr_reader :unique_service_ids

      def node_attributes(node)
        node_attrs = super(node)
        if node.is_a?(Cmdb::ConfigItem) && node.services?
          unique_asset_ids.delete(node.id)
          unique_service_ids.add(node.id)
        end
        node_attrs
      end

      def add_open_incident_info_for_assets
        asset_vs_inc_map = open_incidents_count_for_assets(unique_asset_ids)
        service_vs_inc_map = open_incidents_count_for_services(unique_service_ids)
        unique_nodes.each do |node|
          if node[:type].eql?('asset')
            node[:open_incidents_count] = asset_vs_inc_map[node[:id]] if asset_vs_inc_map[node[:id]].present? && !node[:gray_out]
            node[:open_incidents_count] = service_vs_inc_map[node[:id]] if service_vs_inc_map[node[:id]].present? && !node[:gray_out]
            node[:id] = node.delete(:display_id)
          end
        end
      end
    end
  end
end
