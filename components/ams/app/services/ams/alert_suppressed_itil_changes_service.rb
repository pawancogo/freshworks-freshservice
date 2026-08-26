# frozen_string_literal: true

# NOTE: Alerts are not directly associated with Itil::Changes.
# Instead, they are linked through the following chain:
# alert -> asset -> change -> change_window
#
# To determine if a change has alert suppression, the following conditions must be met:
# 1. The alert must have associated assets (fetched from AMS side, `alert_assets` table )
# 2. The Asset must have associated Itil changes `asset.itil_changes`
# 3. The Itil::Change must have an associated change window `itil_change.change_window`
# 4. The change window must be a maintenance window and has alert suppression enabled
#    `change_window.maintenance_window?` and `change_window.alert_suppression?`
module Ams
  class AlertSuppressedItilChangesService < ::ApplicationService
      # @param params [Hash] A hash containing the asset IDs and alert_occurrence_time
      # @option params [Array<Integer>] :asset_ids The IDs of the assets to filter.
      include Ams::ItilChangesConcern

      def initialize(params)
        @asset_ids = params[:asset_ids]
        @alert_occurrence_time = params[:alert_occurrence_time]
      end

      # @return [Array<Itil::Change>]
      def call
        return [] unless alert_occurrence_time

        assets = fetch_assets
        return [] unless assets

        fetch_changes(assets)
      end

      private

      attr_reader :asset_ids, :alert_occurrence_time

      def fetch_assets
        current_account.config_items.active.where(display_id: asset_ids)
      end

      # @return [Array<Itil::Change>]
      def fetch_changes(assets)
        assets.flat_map { |asset| changes_with_mws_and_alert_suppressed(asset) }
      end

      # @return [Array<Itil::Change>]
      def changes_with_mws_and_alert_suppressed(asset)
        changes = associated_changes(asset)
        changes.select! do |itil_change|
          change_window_valid?(itil_change)
        end
        changes
      end

      def associated_changes(asset)
        # for changes directly associated with asset
        direct_itil_changes = asset.itil_changes
        # for changes associated via impacted services
        itil_changes_via_impacted_services = asset.asset_requests.impacted_service_requests.where(requestable_type: 'Itil::Change').collect { |i| i.requestable }
        direct_itil_changes + itil_changes_via_impacted_services
      end
  end
end
