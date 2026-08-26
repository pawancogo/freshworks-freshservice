# frozen_string_literal: true

require_relative './application_controller'

module Ams
  class AlertIntelligenceController < ApplicationController
    def index
      @response = ProxyService.new(params, ENDPOINTS[cname.to_sym], :GET).perform
      render_response(@response.body)
    end

    def toggle
      @response = ProxyService.new(toggle_params, toggle_url, :PUT).perform
      render_response(@response.body)
    end

    def insights
      @response = ProxyService.new(params, insights_url, :GET).perform
      render_response(@response.body)
    end

    private

    def toggle_params
      { enable: params[cname][:enable] }
    end

    def toggle_url
      "#{ENDPOINTS[cname.to_sym]}/toggle"
    end

    def insights_url
      "#{ENDPOINTS[cname.to_sym]}/insights"
    end

    def feature_name
      %i(alert_management display_alert_intelligence)
    end

    def validate_filter_params
      super(%w(workspace_id))
    end
  end
end
