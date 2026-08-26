# frozen_string_literal: true
class Software::SaasManagementController < Software::ApplicationController
  skip_before_action :load_object, only: :add_trial_addon

  TRIAL_LICENSE_QUANTITY = 1

  def add_trial_addon
    subscription = Account.current.subscription
    unless subscription.trialed_saas_management
      begin
        subscription.trialed_saas_management = true
        subscription.save && Account.current.features.saas_app_management_trial.create
        @response_data = {trial_enabled: trial_added?}
      rescue => e
        Rails.logger.info "Error while communicating with Chargebee through API - #{e.backtrace}"
        @response_data = {trial_enabled: false}
      end
    else
      @response_data = {trial_enabled: false}
    end
    render '/response'
  end

  private

  def trial_added?
    Account.current.features_included?(:saas_app_management_trial)
  end
end
