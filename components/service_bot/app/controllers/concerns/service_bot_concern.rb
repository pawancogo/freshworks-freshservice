# frozen_string_literal: true
# ServiceBotConcern's few before_action checks are slack specific
# to be handled with care for other channels added later
# :service_bot_channel?, :restrict_non_enterprise_requesters, :check_msp

module ServiceBotConcern
  extend ActiveSupport::Concern

  included do
    around_replica_for(actions: %i[index show])
    prepend_before_action :log_request
    before_action :service_bot_channel?, :check_msp, :check_user, :check_feature
    skip_before_action :check_privilege, :verify_authenticity_token, raise: false
    skip_before_action :load_object, except: :update
    before_action :track_metrics
    rescue_from ActiveRecord::RecordNotFound, with: :record_not_found
  end

  SERVICE_BOT_CHANNELS = %w(freshchannel freshconnect judo ex_copilot).freeze

  VA_METRICS_ACTION_MAP = {
    "conversations-reply":  'ticket_reply',
    "conversations-create": 'add_private_note',
    "tickets-update": 'update_ticket',
    "approvals-update": 'approval_approve'
  }.with_indifferent_access

  private

  def check_user
    render_request_error(:unauthorized, :unauthorized) unless current_user
  end

  def check_feature
    return if current_user.agent? || current_account.features_any?(allowed_features)
    forbidden(:non_enterprise_requesters)
  end

  def log_request
    Rails.logger.info("Request-Trace-ID: #{request.headers['RequestID']}")
  end

  def track_metrics
    VirtualAgent::Metrics.new(type: VA_METRICS_ACTION_MAP[metrics_action_id], params: params).call
  end

  def metrics_action_id
    "#{controller_name}-#{action}"
  end

  def allowed_features
    [:virtual_agent]
  end

  def record_not_found
    render_request_error(:item_not_found, :not_found)
  end

  def check_msp
    return if current_account.esm_or_not_msp?
    forbidden(:msp_account) if current_user.customer? && !current_user.system_user?
  end

  def forbidden(error_message = :access_denied)
    render_request_error(error_message, :forbidden)
  end

  def service_bot_channel?
    forbidden(:invalid_servicebot_channel) unless issuer.in?(SERVICE_BOT_CHANNELS)
  end

  def issuer
    JSON.parse(Base64.decode64(auth_token.split('.')[1]))['iss']
  end

  def auth_token
    AuthHelper.check_jwt_format(request.headers['Authorization'])
  end

  def channel_response(payload:)
    { domain: current_account.host }.merge!(payload)
  end
end
