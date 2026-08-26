# frozen_string_literal: true

# This concern is used to fetch asset id and display id from config_items table which takes the input
# as alert resource name, and with the matching cases if there is any record found, it selects the id and display_id.
module Ams
  class ResourceAssetService < ::ApplicationService
      def initialize(resource:)
        @resource = resource
      end

      def call
        return if resource.blank?

        asset_by_hostname
      end

      private

      attr_reader :resource

      def asset_by_hostname
        host = resource
        count = { 'host_name' => 0, 'name' => 0, 'aws_instance' => 0 }
        select_query = build_select_query(host)
        join_query = build_join_query
        where_clause = ActiveRecord::Base.send(:sanitize_sql_array, ["f1.string_ci_50 = ? OR f2.string_ci_01 = ?
                      OR cmdb_config_items.name = ? OR f2.string_ci_02 = ?", host, host, host, host])
        order_clause = ['result DESC']
        Sharding.run_on_replica do
          config_items = current_account.config_items.active.select(select_query).joins(join_query).where(where_clause).order(order_clause)
          asset = nil
          config_items.each do |item|
            if count['host_name'] < 1 && count['name'] < 1 && count['aws_instance'] < 1
              asset = item
              count[item.result] += 1
            elsif count[item.result] != 0
              asset = nil
              break
            end
          end
          asset
        end
      end

      def build_select_query(host)
        ActiveRecord::Base.send(:sanitize_sql_array, ["cmdb_config_items.id, cmdb_config_items.display_id,
          case
            when f1.string_ci_50 = ?
              then 'host_name'
            when cmdb_config_items.name = ?
              then 'name'
            when f2.string_ci_01 = ?
              then 'aws_instance'
            when f2.string_ci_02 = ?
              then 'aws_instance'
          end as result", host, host, host, host])
      end

      def build_join_query
        ["LEFT JOIN cmdb_ci_level_1_fields f1 ON f1.config_item_id = cmdb_config_items.id AND f1.account_id = cmdb_config_items.account_id
                      LEFT JOIN cmdb_ci_level_2_fields f2 ON f2.config_item_id = cmdb_config_items.id AND f2.account_id = cmdb_config_items.account_id"]
      end
  end
end
