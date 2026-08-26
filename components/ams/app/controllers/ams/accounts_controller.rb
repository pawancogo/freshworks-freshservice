# frozen_string_literal: true

require_relative './application_controller'

module Ams
  class AccountsController < ApplicationController
    skip_before_action :check_ams_config
    before_action :check_if_enabled

    def create
      CreateAccountService.new.perform
      current_account.add_feature(:alert_management)
      head 200
    end

    private

    def check_if_enabled
      render_base_error(I18n.t('alert_info.ams_already_enabled'), 403) if current_account.features_included?(:alert_management)
    end

    def feature_name
      :display_alert_management
    end
  end
end
