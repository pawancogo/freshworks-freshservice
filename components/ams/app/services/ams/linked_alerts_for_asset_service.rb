# frozen_string_literal: true

# class which invokes the linked_alerts_for_asset api from alert-management
# with asset_id as input.
module Ams
  class LinkedAlertsForAssetService < ::ApplicationService
      # the args should be asset_id and the api returns the list of alerts for that respective asset_id.
      def initialize(params)
        @asset_id = params[:asset_id]
      end

      def call
        fetch_linked_alerts_for_asset
      end

      private

      # invoke link-linked_alerts_for_asset api with asset_id as param.
      def fetch_linked_alerts_for_asset
        begin
          response = ProxyService.new(nil, url, :GET).perform
          return JSON.parse(response.body) if response.code == 200

          Rails.logger.error("Alerts API returned #{response.code} for asset_id #{@asset_id}, account_id #{current_account.id}")
        rescue => e
          # Log error but don't let it break the asset page
          Rails.logger.error("Failed to fetch alerts for asset_id #{@asset_id}, account_id #{current_account.id}: #{e.class} - #{e.message}")
          NewRelic::Agent.notice_error(e, custom_params: { asset_id: @asset_id, account_id: current_account.id, message: 'Alerts API error' })
        end
        {}
      end

      def url
        format(Constants::CHANNEL_ENDPOINTS[:linked_alerts_for_asset], { asset_id: @asset_id })
      end
  end
end
