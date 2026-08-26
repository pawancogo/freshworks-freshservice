# frozen_string_literal: true

module Ams
  class ApplicationController < ApiApplicationController
    include Constants
    include Ams::RenderConcern

    rescue_from RestClient::Exception, with: :request_error

    skip_before_action :load_objects, :build_object, :load_object, raise: false

    before_action :check_ams_config

    private

    def engine_url_for
      ams_engine.url_for(only_path: false)
    end

    def request_error(exception)
      case exception.http_code
        when 404
          render_request_error(:ams_not_found, exception.http_code, name: params[:action].singularize, id: params[:id])
        when 401
          render_request_error(:ams_not_authorized, exception.http_code, name: params[:action])
        when 422
          if(exception.http_body.include?('has already been taken'))
            render_request_error(:ams_name_already_taken, exception.http_code, name: params[:action], errors: handle_errors(exception))
          else
            render_request_error(:ams_unprocessable_entity, exception.http_code, name: params[:action])
          end
        else
          render_request_error(:ams_connection_error, exception.http_code, name: params[:action])
      end
    end

    def handle_errors(exception)
      begin
        errmsg = JSON.parse(exception.http_body)
        errmsg[:errors].presence || errmsg
      rescue
        exception.http_body
      end
    end

    def feature_name
      :alert_management
    end

    def check_ams_config
      head :forbidden && return unless fetch_ams_config
    end

    def fetch_ams_config
      account_context? ? Ams.account_config : Config.alert_management(Workspace.current)
    end

    # this method is used for search filter and autocomplete endpoints, So that
    # search can be confined to the workspace that the user has access to.
    def user_privileged_workspaces(privilege: :view_alerts, skip_check_privilege: false)
      # skip_check_privilege is used incase the alert need to be displayed in tickets details page
      return current_account.workspaces_from_cache_by_display_ids.keys.map(&:to_i) if skip_check_privilege

      current_user.user_workspace_display_ids_for_privileges(Array(privilege))
    end

    def account_context?
      ACCOUNT_CONTEXT_ROUTES[cname.to_sym]&.include?(action)
    end

    # setting the value as true, will set current workspace for ams controllers,
    # so, that all the operations are scoped to workspace-level.
    # this can be overridden in inherited workspace controllers if required
    def admin_module
      !account_context?
    end
  end
end
