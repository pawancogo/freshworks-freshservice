# frozen_string_literal: true

module Ams
  module Assets
    class ServiceIntegrationsController < Ams::IntegrationsController
      def create
        @response = ProxyService.new(params[cname], integrations_uri, :POST, { accessible_workspace_ids: user_privileged_workspaces(privilege: :configure_alert_management) }).perform
        render_response(@response.body)
      end

      def update
        @response = ProxyService.new(params[cname], "#{integrations_uri}/#{params[:id]}", :PUT, { accessible_workspace_ids: user_privileged_workspaces(privilege: :configure_alert_management) }).perform
        render_response(@response.body)
      end

      def show
        @response = ProxyService.new(params, "#{integrations_uri}/#{params[:id]}", :GET).perform
        render_response(@response.body)
      end

      def index
        set_current_workspace # This is required to handle listing integrations during attach existing/new mtool
        @response = ProxyService.new(params, integrations_uri, :GET).perform
        render_response(@response.body)
      end

      def destroy
        ProxyService.new(params[cname], "#{integrations_uri}/#{params[:id]}", :DELETE, { accessible_workspace_ids: user_privileged_workspaces(privilege: :configure_alert_management) }).perform
        head :accepted
      end

      private

      def access_on_action?
        case action
        when :index
          current_user.privilege?(:manage_alerts) || current_user.privilege?(:view_ci)
        else
          current_user.privilege?(:manage_alerts)
        end
      end

      def integrations_uri
        @integrations_uri ||= '/api/_/ams/services/integrations'
      end
    end
  end
end
