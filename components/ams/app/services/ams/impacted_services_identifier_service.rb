# frozen_string_literal: true
module Ams
  class ImpactedServicesIdentifierService < ::ApplicationService
      def initialize(args)
        @root_asset_name = args[:root_asset_display_name]
        @root_asset_display_id = args[:root_asset_display_id]
        @level = args[:level]
      end

      def call
        perform_preprocessing_actions
        result = find_impacted_services
        perform_postprocessing_actions(result)
      end

      private

      def perform_preprocessing_actions
        load_item
        build_input_params
      end

      def perform_postprocessing_actions(result)
        sanitize_result(result)
      end

      def find_impacted_services
        ::Asset::Services::ImpactedServiceRelationsProcessor.new(@impacted_services_attributes).find_impacted_services
      end

      def load_item
        item = current_account.config_items.active.where(construct_item_loading_criteria)
        raise Ams::Services::Errors::SameNamedItemsError.new(@root_asset_name) if item.length > 1
        raise Ams::Services::Errors::NoItemFoundError.new(@root_asset_name) if item.length < 1
        @root_item = item.first
      end

      def construct_item_loading_criteria
        if @root_asset_display_id.present?
          condition = { display_id: @root_asset_display_id }
        elsif @root_asset_name.present?
          condition = { name: @root_asset_name }
        else
          raise StandardError.new('inadequate information to perform the mapping of alerts to assets')
        end
        condition
      end

      def build_input_params
        @impacted_services_attributes = { root: @root_item, node_type: @root_item.class.to_s, level: @level }
      end

      def sanitize_result(result)
        return if result.blank?
        result.each_with_object([]) do |result_node, impacted_services|
          impacted_services << result_node.slice(:asset_id, :display_id, :display_name)
        end
      end
  end
end
