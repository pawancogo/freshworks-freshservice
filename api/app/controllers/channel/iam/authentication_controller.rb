# frozen_string_literal: true
module Channel
  module Iam
    class AuthenticationController < ::ApiApplicationController
  # rubocop:disable Layout/IndentationWidth -- class body uses 2 spaces from module (legacy layout)
  include UserFromToken
  skip_before_action :load_object, :check_privilege, :ensure_proper_protocol
  before_action :check_service_secret, prepend: true
  before_action :check_features
  skip_before_action :check_features, only: [:workspace_strategy]
  before_action :validate_workspace_strategy_version, only: [:workspace_strategy]
  skip_before_action :check_account_state, if: :support_portal_journey_requests
  before_action :set_current_portal, only: [:authenticate]
  before_action :verify_forward_auth_csrf_token, only: [:authenticate], if: :forward_auth_csrf_required?

  CSRF_SUPPORTED_SERVICES = %i[task_service].freeze

  MODULE_MAP = {
    ams: ::Ams::Authenticator,
    fsoncall: ::Ocs::Authenticator,
      fr_project: ::Channel::Iam::FrAuthenticator,
    status_page: ::StatusPage::Authenticator,
    workflow_service: ::WorkflowService::Authenticator,
    devops_platform: ::DevopsPlatform::Authenticator,
    approvals_service: ApprovalsPlatformAuthenticator,
    task_service: TaskServiceAuthenticator,
    journey_service: JourneyServiceAuthenticator,
    itam_service: ::Itam::AuthGateway::Device42Core::IamAuth::Authenticator,
    time_tracking_service: TimeTrackingServiceAuthenticator,
    copilot_service: CopilotServiceAuthenticator
  }

  def authenticate
    response.headers.merge!(client_object.build_headers)
    @response_data = { message:  'Authentication successful' }
    render '/response'
  end

  # Returns workspace strategy configurations in YAML format
  # Security: Only returns internal configuration data, no user input processing
  # Authentication: Protected by same IAM auth as other actions in this controller
  def workspace_strategy
    # Security: Data comes from trusted internal configuration files only
    common_strategy = FreshserviceSdk::WorkspaceStrategies::Scoper::Util.send(:strategy_configs, 'common_strategy')
    itsm_strategy = FreshserviceSdk::WorkspaceStrategies::Scoper::Util.send(:strategy_configs, 'itsm_strategy')
    msp_strategy = FreshserviceSdk::WorkspaceStrategies::Scoper::Util.send(:strategy_configs, 'msp_strategy')
    response_data = {
      itsm_strategy: common_strategy.deep_merge(itsm_strategy),
      msp_strategy: common_strategy.deep_merge(msp_strategy)
    } rescue { itsm_strategy: nil, msp_strategy: nil }

    # Security: Explicitly handle YAML output without global MIME type registration
    # This endpoint always returns YAML format
    render plain: response_data.to_yaml, content_type: 'application/x-yaml'
  end

  protected

  def current_account
    @current_account ||= Account.fetch_by_id(@current_account_id)
    raise ActiveRecord::RecordNotFound unless @current_account
    @current_account
  end

  def api_current_user
    if public_api?
      if fid_oauth_token_validation?
        set_user_from_fid_oauth_token(request.authorization, client_object.path, request.headers['x-api-method'])
      else
        set_user_from_pwd_and_token
        render_request_error :invalid_credentials, 401 and return unless current_user
      end
      current_user
    elsif client_object.guest_api?
      set_user_from_token(params[:token] || request.headers['Authorization'])
      render_request_error(:access_token_invalid, 401, {message: 'invalid access token'}) and return unless current_user
      current_user
    else
      super
    end
  end

  private

  def force_jwt_auth_except_actions
    %w[authenticate workspace_strategy]
  end

  def check_features
    features = client_object.required_features
    render_request_error(:require_feature, 403, feature: features) unless current_account.has_features?(features)
  end

  def public_api?
    api_relative_path = request.headers['X-api-path']
    (api_relative_path.present? && (api_relative_path.starts_with? '/api/v2/pm/')) || client_object.public_api?
  end

  def admin_module
    client_object.admin_module?
  end

  def client_id
    @client_id ||= request.headers['X-client-id'].to_sym
  end

  def client_object
    path = request.headers['x-client-path'].to_s
    path = path.split('?').first.presence || path if client_id == :itam_service && request.headers['x-api-method'].to_s.casecmp('GET').zero? && path.start_with?('/api/v2/')
    @client_object ||= MODULE_MAP[client_id].new(path, request.headers['x-api-method'])
  end

  def check_service_secret
    secret_key = request.headers['X-client-secret']
    # Testing purpose, needs to be removed post testing
    service_config_secret = AuthHelper.get_iam_service_secret(client_id)
    render_request_error(:invalid_credentials, 401) unless service_config_secret.eql?(secret_key) && MODULE_MAP.key?(client_id)
  end

  # Fetch shard based on domain name passed in params
  def fetch_shard
    env['SHARD'] = ShardMapping.lookup_with_domain(params[:domain])
    @current_account_id = env['SHARD'].account_id unless env['SHARD'].nil?
    env['SHARD']
  end

  def support_portal_journey_requests
    return false if request.headers['x-client-path'].nil?

    journey_index_action?(request.headers['x-client-path'])
  end

  def journey_index_action?(path)
    # This regex matches:
    # - /support/v1/journeys/requests
    # - followed by an optional '?' and any characters after it (for query parameters)
    path.match?(%r{^/support/v1/journeys/requests(?:\?.*)?$})
  end

  def validate_workspace_strategy_version
    strategy_version = params[:strategy_version]

    return if strategy_version == AccountConstants::ACCOUNT_STRATEGIES_VERSION
    render_request_error(:bad_request, 400)
  end

  def forward_auth_csrf_required?
    return false unless CSRF_SUPPORTED_SERVICES.include?(client_id)

    web_request? && original_api_method != 'GET'
  end

  def original_api_method
    @original_api_method ||= request.headers['x-api-method'].to_s.upcase
  end

  def verify_forward_auth_csrf_token
    csrf_token = request.headers['X-CSRF-Token'].presence
    return if csrf_token && send(:valid_authenticity_token?, session, csrf_token)

    render_request_error(:access_denied, 403)
  end
  # Sets Portal.current via Portal.make_current_from_request_host! when the authenticator defines
  # #needs_portal_from_request_host? (JourneyServiceAuthenticator: support_portal_request? + multi-portal ITSM),
  # so portal-scoped JWT fields use WorkspaceStrategies::Helpers::Portal.fetch(:default_portal) correctly.
  def set_current_portal
    return unless client_object.respond_to?(:needs_portal_from_request_host?) && client_object.needs_portal_from_request_host?
    Portal.make_current_from_request_host!(current_account, request.host)
  end
  # rubocop:enable Layout/IndentationWidth
    end
  end
end
