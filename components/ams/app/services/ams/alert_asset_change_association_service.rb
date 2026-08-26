# frozen_string_literal: true

# class which invokes the link-assets api from alert-management
# with alert to imapcted services map as input.
module Ams
  class AlertAssetChangeAssociationService < ::ApplicationService
      # the args should be array of hashes with the following information in each hash
      #   * alert_id - alert to which the impacted services has to be attached.
      #   * impacted_assets - array of hashes containing the information about impacted services with following fields.
      #       * asset_id - id of the service that is impacted
      #       * display_id  - display id of the service that is impacted
      #       * display_name -  name of the service that is impacted.
      def initialize(params)
        @alert_id = params[:alert_id]
        @impacted_assets = params[:impacted_assets]
        @resource_asset_id = params[:resource_asset_id]
        @occurrence_time = params[:occurrence_time]
      end

      def call
        ProxyService.new(payload, url, :POST).perform
      end

      private

      attr_reader :alert_id, :impacted_assets, :resource_asset_id, :occurrence_time

      def url
        format(Constants::CHANNEL_ENDPOINTS[:link_assets], { alert_id: @alert_id })
      end

      def payload
        {
          impacted_assets: impacted_assets,
          associated_changes: associated_changes,
          asset_id: resource_asset_id
        }
      end

      def associated_changes
        Change::ChangeBlueprint.render_as_hash(alert_suppressed_itil_changes, view: :changes_with_alert_suppressed_mws)
      end

      def alert_suppressed_itil_changes
        ::Ams::AlertSuppressedItilChangesService.new({
          asset_ids: [resource_asset_id],
          alert_occurrence_time: occurrence_time
        }).call
      end
  end
end
