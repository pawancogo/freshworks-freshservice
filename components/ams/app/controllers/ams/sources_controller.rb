# frozen_string_literal: true

require_relative './application_controller'

module Ams
  class SourcesController < ApplicationController

    def show
      @response = ProxyService.new(params, "#{ENDPOINTS[cname.to_sym]}/#{params[:id]}", :GET).perform
      render_response(@response.body)
    end

    def index
      @response = ProxyService.new(params, ENDPOINTS[cname.to_sym], :GET).perform
      render_response(@response.body)
    end

    def validate_filter_params
      super(%w(workspace_id))
    end
  end
end
