# frozen_string_literal: true

require_relative './application_controller'

module Ams
  class AlertRulesController < ApplicationController
    include TicketHelper
    before_action :validate_action_params, only: %i[create update]

    def create
      @response = ProxyService.new(params, ENDPOINTS[cname.to_sym], :POST).perform
      render_response(@response.body)
    end

    def update
      @response = ProxyService.new(params, "#{ENDPOINTS[cname.to_sym]}/#{params[:id]}", :PUT).perform
      render_response(@response.body)
    end

    def show
      @response = ProxyService.new(params, "#{ENDPOINTS[cname.to_sym]}/#{params[:id]}", :GET).perform
      response = JSON.parse(@response.body)
      serialize_associated_actions(response['alert_rule']['actions'])
      render_response(response.to_json)
    end

    def index
      @response = ProxyService.new(params, ENDPOINTS[cname.to_sym], :GET).perform
      render_response(@response.body)
    end

    def destroy
      ProxyService.new(params, "#{ENDPOINTS[cname.to_sym]}/#{params[:id]}", :DELETE).perform
      head :no_content
    end

    def reorder
      ProxyService.new(params, "#{ENDPOINTS[cname.to_sym]}/reorder", :PUT).perform
      head :no_content
    end

    private

    def validate_action_params
      param_actions = params['alert_rule']['actions']
      return if param_actions.blank?
      ticket_actions.each do |tkt_field|
        if param_actions[tkt_field].present?
          value = send("fetch_#{tkt_field}_data", param_actions[tkt_field])
          render_errors({tkt_field => :invalid_value}) and return if value.nil?
        end
      end
    end

    def validate_filter_params
      super(%w(workspace_id))
    end
  end
end
