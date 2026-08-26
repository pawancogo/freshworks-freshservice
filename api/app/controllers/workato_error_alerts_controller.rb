# frozen_string_literal: true

class WorkatoErrorAlertsController < ApiApplicationController
  skip_around_action :select_shard
  skip_before_action :build_object, :load_object, :set_current_account, :check_privilege, :verify_authenticity_token,
  :set_shard_for_payload, :set_client_ip, :check_account_state, :ensure_proper_protocol, :set_time_zone,
  :check_day_pass_usage_with_user_time_zone, :ensure_proper_fd_domain, :set_cache_buster
  before_action :validate_auth

  def notify_error
    result = ErrorAlerts::WorkatoErrorParser.new(params['html']).parse
    Rails.logger.info("Workato Error Parser result contains nil values: #{result}") if result.values.any?(&:nil?)
    send_alert_email(result) if valid_account_id?(result.dig(:account_id))
    head :no_content
  ensure
    Account.reset_current
  end

  private

  def validate_auth
    return if validate_auth_token
    render_request_error(:access_denied, 403)
  end

  def validate_auth_token
    (request.authorization).eql?(Workato::WORKATO_CONFIG[:email_token])
  end

  def send_alert_email(email_args)
    Sharding.select_shard_of(email_args[:account_id]) do
      Account.fetch_by_id(email_args[:account_id]).make_current
      fetch_alert_config(email_args)
      WorkatoErrorAlertMailer.send_error_alert(email_args).deliver_custom if email_args.dig(:email_info, :send_error_alert) && email_args.dig(:email_info, :users).present?
    end
  end

  def fetch_alert_config(options)
    options[:email_info] = DevopsPlatform::Constants::ACTION_CLASS_BY_NAME[:fetch_alert_config].call(app_name: options[:folder_name]) if options[:folder_name].present?
  end

  # this method is used to overide to support multipart content
  def valid_content_type?
    super || request.content_mime_type.ref.eql?(:multipart_form)
  end

  def valid_account_id?(account_id)
    begin
      Sharding.select_shard_of(account_id) do
        Account.fetch_by_id(account_id).make_current
        true
      end
    rescue ActiveRecord::RecordNotFound
      Rails.logger.info("Workato Errror Parser Account not found for account_id: #{account_id}")
      false
    end
  end
end
