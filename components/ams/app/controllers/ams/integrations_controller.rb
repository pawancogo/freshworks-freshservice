# frozen_string_literal: true

require_relative './application_controller'

module Ams
  class IntegrationsController < ApplicationController
    before_action :validate_filter_params, only: [:index, :search]

    def create
      @response = ProxyService.new(params[cname], ENDPOINTS[cname.to_sym], :POST, { accessible_workspace_ids: user_privileged_workspaces(privilege: :configure_alert_management) }).perform
      render_response(@response.body)
    end

    def update
      @response = ProxyService.new(params[cname], "#{ENDPOINTS[cname.to_sym]}/#{params[:id]}", :PUT, { accessible_workspace_ids: user_privileged_workspaces(privilege: :configure_alert_management) }).perform
      render_response(@response.body)
    end

    def show
      @response = ProxyService.new(params, "#{ENDPOINTS[cname.to_sym]}/#{params[:id]}", :GET).perform
      render_response(@response.body)
    end

    def index
      @response = ProxyService.new(params, ENDPOINTS[cname.to_sym], :GET).perform
      render_response(@response.body)
    end

    def destroy
      ProxyService.new(params[cname], "#{ENDPOINTS[cname.to_sym]}/#{params[:id]}", :DELETE, { accessible_workspace_ids: user_privileged_workspaces(privilege: :configure_alert_management) }).perform
      head :accepted
    end

    def autocomplete
      @response = ProxyService.new(params[cname], "#{ENDPOINTS[:integration_autocomplete]}?q=#{params[:q]}#{autocomplete_ws_params}", :GET, { accessible_workspace_ids: user_privileged_workspaces }).perform
      render_response(@response.body)
    end

    def regex_validate
      @response = ProxyService.new(params[cname], "#{ENDPOINTS[:regex_validate]}?regex=#{CGI.escape(params[:regex])}", :GET).perform
      render_response(@response.body)
    end

    # TODO - Rename this to index action, since existing index action will be deprecated
    # as part of AMS Independant Enpoints Cleanup
    # GET /alert-management/integrations
    def search
      @response = ProxyService.new(params, CHANNEL_ENDPOINTS[:integrations], :GET).perform
      render_response(@response.body)
    end

    private

    # TODO - AMS Independant Enpoints Cleanup
    # FE sends the workspace params only if the call is made from admin modules
    def autocomplete_ws_params
      "&workspace_id=#{params[:workspace_id]}" if params[:workspace_id]
    end

    def validate_filter_params
      super(%w(filter ids workspace_id))
    end
  end
end
