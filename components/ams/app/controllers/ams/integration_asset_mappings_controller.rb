# frozen_string_literal: true

require_relative './application_controller'

module Ams
  class IntegrationAssetMappingsController < ApplicationController
    def index
      response = ProxyService.new(params, "#{ENDPOINTS[:integration]}/#{params[:integration_id]}/asset-mappings", :GET).perform
      render_response(response.body)
    end

    private

    def validate_filter_params
      super(%w(integration_id))
    end
  end
end
