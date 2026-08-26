# frozen_string_literal: true

require_relative './application_controller'

module Ams
  class AutomationSettingsController < ApplicationController
    def toggle
      @response = ProxyService.new(params, toggle_url, :PUT).perform
      render_response(@response.body)
    end

    def index
      @response = ProxyService.new(params, ENDPOINTS[cname.to_sym], :GET).perform
      render_response(@response.body)
    end

    private

    def toggle_url
      "#{ENDPOINTS[cname.to_sym]}/toggle"
    end

    def validate_filter_params
      super(%w(workspace_id))
    end
  end
end
