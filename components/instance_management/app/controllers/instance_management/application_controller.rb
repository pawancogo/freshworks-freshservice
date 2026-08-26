# frozen_string_literal: true

module InstanceManagement
  class ApplicationController < ApiApplicationController
    include InstanceManagement::Engine.routes.url_helpers

    before_action :validate_features

    private

    def engine_url_for
      instance_management_engine.url_for(only_path: false)
    end

    def current_user
      User.current
    end

    def validate_features
      if ws_config_mig_req?
        render_request_error(:require_feature, 403, feature: 'ws_configs_migration'.titleize) unless Account.current.ws_configs_migration?
      else
        render_request_error(:require_feature, 403, feature: 'instance_management_enable'.titleize) unless Account.current.features_included?(:instance_management_enable)
      end
    end

    def check_privilege
      render_request_error :access_denied, 403 unless allowed_to_access?
      true
    end

    def allowed_to_access?
      return true if api_current_user.privilege?(:admin_tasks) || api_current_user.privilege?(:manage_account) ||
                      api_current_user.privilege?(:manage_agents) || api_current_user.privilege?(:manage_workspace)
      false
    end

    def ws_config_mig_req?
      (@item.present? && @item.is_a?(InstanceManagement::ConfigSet) && @item.workspace_migration?) ||
      params['operation_context'].eql?('workspace_migration') ||
      params['ws_migrate_page'].eql?('true')
    end
  end
end
