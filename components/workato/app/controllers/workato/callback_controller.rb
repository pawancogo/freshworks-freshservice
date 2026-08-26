# frozen_string_literal: true

=begin
  This controller is used to receive the callbacks from Workato.
=end
module Workato
  class CallbackController < Workato::ApplicationController
    skip_before_action :set_current_account
    skip_before_action :check_privilege, :verify_authenticity_token,
                       :check_day_pass_usage_with_user_time_zone, :build_object, :load_object, only: :send_alerts

    def send_alerts
      safe_send(@action_type)
      return callback_response if valid_request? && valid_request? != Workato::Constants::CALLBACK_SUCCESS_MSG
    end

    def requires_feature(feature)
      render_request_error(:require_feature, 403, feature: feature_name) unless Account.current.features_included?(:connector_apps)
    end

    private

    def feature_name
      :connector_apps
    end

    def usage_alert
      params[:task_usage_data] = client.task_usage
      SidekiqWorker.enqueue(Workato::AutoRecharge, {id: addon_scoper.id}) if params['task_utilized_percentage'].to_i == Workato::Constants::RECHARGE_THRESHOLD && addon_scoper&.auto_recharge_enabled
      send_alert_emails
    end

    def error_alert
      send_alert_emails
    end

    def send_alert_emails
      client.send_notification(params, current_user)
    end

=begin
  Overriding this method to set the current account and portal from the request headers.
=end
    def select_shard
      render_request_error(:invalid_request, 401) && return unless valid_request?
      return if valid_request? == Workato::Constants::CALLBACK_SUCCESS_MSG
      Sharding.select_shard_of(@account_id) do
        @current_account = Account.fetch_by_id(@account_id).make_current
        @current_user = @current_account.system_user_from_cache.make_current
        yield
      end
    end

    def parse_request
      @action_type = params['type']
      @alert_token = request.headers['HTTP_TOKEN']
      @account_id = params['account_id'].sub(/^E/, '').to_i
    end

=begin
Validates the request by comparing the alert_token with the hash generated from the token param.
=end
    def valid_request?
      parse_request
      return false unless validate_request_token
      return callback_response unless [Workato::Constants::ALERT_TYPES[1], Workato::Constants::ALERT_TYPES[2]].include?(@action_type)
      true
    end

    def validate_request_token
      valid_token = OpenSSL::HMAC.hexdigest(OpenSSL::Digest::Digest.new('sha256'), Workato::WORKATO_CONFIG[:callback_token], Workato::Constants::TOKEN_PARAM)
      @alert_token == valid_token
    end

    def callback_response
      @json_response = { message: Workato::Constants::CALLBACK_SUCCESS_MSG }.to_json
      render '/json_response', status: :ok
    end

    def client
      @client ||= Workato::Client.new
    end

    def addon_scoper
      @current_account.addon_configurations.connector_app_config.first
    end
  end
end
