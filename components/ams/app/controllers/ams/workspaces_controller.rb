# frozen_string_literal: true

require_relative './application_controller'

module Ams
  class WorkspacesController < ApplicationController
    skip_before_action :check_ams_config
    before_action :check_ams_enabled, only: %i[create]

    def create
      CreateWorkspaceService.new.perform
      current_account.add_feature(:alert_management) unless current_account.features_included?(:alert_management)
      head :ok
    end

    private

    def check_ams_enabled
      render_base_error(I18n.t('alert_info.ams_already_enabled'), 403) if Config.alert_management(Workspace.current)
    end

    def feature_name
      :display_alert_management
    end
  end
end
