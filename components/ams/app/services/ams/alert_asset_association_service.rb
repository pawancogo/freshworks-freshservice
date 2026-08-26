# frozen_string_literal: true

# class which invokes the link-assets api from alert-management
# with alert to imapcted services map as input.
module Ams
  class AlertAssetAssociationService < ::ApplicationService
      # the args should be array of hashes with the following information in each hash
      #   * alert_id - alert to which the impacted services has to be attached.
      #   * impacted_assets - array of hashes containing the information about impacted services with following fields.
      #       * asset_id - id of the service that is impacted
      #       * asset_display_id  - display id of the service that is impacted
      #       * asset_name -  name of the service that is impacted.
      def initialize(params)
        @alert_id = params[:alert_id]
        @impacted_assets = params[:impacted_assets]
      end

      def call
        associate_assets
      end

      private

      # invoke link-assets api with intiialized arguments.
      def associate_assets
        ProxyService.new(payload, url, :POST).perform
      end

      def url
        format(Constants::CHANNEL_ENDPOINTS[:link_assets], { alert_id: @alert_id })
      end

      def payload
        { impacted_assets: @impacted_assets }
      end
  end
end
