# frozen_string_literal: true

module Ams
  class IntegrationsDelinkService < ApplicationService
    def initialize(asset_id:)
      @asset_id = asset_id
    end

    def call
      delink_integrations
    end

    private

    def delink_integrations
      ProxyService.new(@asset_id, delink_integrations_endpoint, :PUT).perform
    end

    def delink_integrations_endpoint
      format(Constants::CHANNEL_ENDPOINTS[:delink_integrations], { asset_id: @asset_id })
    end
  end
end
