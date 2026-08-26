# frozen_string_literal: true
class Itil::CredentialsController < ApiApplicationController
  include Itil::CredentialsConstants
  include HttpProxyMethods
  include Marketplace::ApiActions

  skip_before_action :load_object, only: [:authenticate_token, :oauth_callback, :check_oauth_response, :list]
  skip_before_action :check_privilege, :set_current_workspace, :check_user_workspace, only: [:oauth_callback]
  around_replica_for(actions: %i[list])
  before_action :validate_filter_params, only: [:index, :list]
  before_action :validate_callback, only: [:oauth_callback]
  before_action :initialize_oauth2_client, only: [:authenticate_token, :oauth_callback]
  before_action :delegator_validation, only: [:create, :update]
  before_action :store_credential_value, only:[:update, :destroy]

  def index
    super
    render_blueprint(@items, 200, :credentials, true)
  end

  def show
    render_blueprint(@item, 200, :credential)
  end

  def update
    super
    render_blueprint(@item, 200, :credential)
  end

  def authenticate_token
    begin
      grant_type = params.dig(cname, :credential_data, :credentials, :grant_type)
      case grant_type
      when INVERTED_GRANT['auth_code']
        @response_data = @oauth_helper.grant_auth_code(params[cname])
      when INVERTED_GRANT['client_credential']
        @response_data = @oauth_helper.grant_client_credential
      else
        @response_data = {status_code: 400, success: false}
      end
      render '/response', status: @response_data[:status_code]
    rescue => e
      Rails.logger.error "Error while adding oauth credentials for account: #{Account.current.id} #{e.message} : #{e.backtrace}"

      error_context = {
        # Essential fields only
        component: 'credentials_controller',
        operation: 'authenticate_token',

        # OAuth-specific fields
        grant_type: params.dig(cname, :credential_data, :credentials, :grant_type),

        # Error details
        error_class: e.class.name,
        error_message: e.message
      }

      new_exception = Workflow::Exceptions::Credential::OAuthAuthenticationError.new(
        "OAuth token authentication failed | act_em: #{e.message} | act_ec: #{e.class}"
      )
      new_exception.set_backtrace(e.backtrace)
      NewRelic::Agent.notice_error(new_exception, custom_params: error_context)

      render_errors({ message: e.message })
    end
  end

  def oauth_callback
    response = @oauth_helper.oauth2_client.auth_code.get_token(params[:code], 'redirect_uri' => @oauth_helper.oauth2_client.options[:redirect_uri])
    if response.respond_to?(:token)
      json_response = response.to_hash
      BaseRedis.set_key(callback_key(@auth_params['preview_code']), json_response.to_json)
      BaseRedis.set_expiry(callback_key(@auth_params['preview_code']), 600)
      @response_data = {'status' => 'success', status_code: 200}
    else
      @response_data = {'status' => 'failure', status_code: 400}
    end
    render '/response', status: @response_data[:status_code]
  end

  def check_oauth_response
    preview_data = BaseRedis.get_key(callback_key(params[:preview_code]))
    if preview_data.present?
      @response_data = { data: JSON.load(preview_data), resp_code: 'found' }
      BaseRedis.remove_key(callback_key(params[:preview_code]))
    else
      @response_data = {resp_code: 'not_found'}
    end
    render '/response'
  end

  def search
    @items = scoper.where('name like (?) and active = (?) ', "%#{params[:q]}%", true).limit(ApiConstants::DEFAULT_PAGINATE_OPTIONS[:per_page])
    render_blueprint(@items, 200, :credentials, true, skip_mkp_data: true)
  end

  def list
    items = scoper.active_credentials.where("JSON_EXTRACT(credential_data, '$.credentials.app_name') = (?) and credential_type = (?) and name like (?)", params[:app_name], params[:credential_type], "#{params[:search_key]}%")
    items = paginate_items(items)
    render_options = {view: :private_api_list, root: :credentials}
    response_data = Itil::CredentialsBlueprint.render_as_hash(items, render_options)
    render_data(response_data)
  end

  private

  def sanitize_params
    params[cname][:active] = params[cname][:active] ? 1 : 0
  end

  def store_credential_value
    DevopsPlatform::Public::CredentialService.set_credential_data(@item.credential_data_decrypted)
  end

  def validate_filter_params(additional_fields = [])
    additional_fields = [:workspace_id]
    if action_name == 'list'
      additional_fields += FILTER_LIST_ATTRIBUITES
      validator = Itil::CredentialsFilterValidation.new(params)
      return render_custom_errors(validator, true) unless validator.valid?(action_name)
    end
    super(additional_fields)
  end

  def initialize_oauth2_client
    credential = params.dig(cname, :credential_data, :credentials) || @auth_params.dig('credential_data', 'credentials').deep_symbolize_keys!
    client_auth = params.dig(cname, :credential_data, :credentials, :req_type) || @auth_params.dig('credential_data', 'credentials', :req_type)
    @oauth_helper = OauthHelper.new(credential, client_auth)
  end

  def scoper
    cred_type = action != :search ? 'ws_itil_credentials' : 'itil_credentials'
    Workspace.current.safe_send(cred_type).includes(:last_updated_user)
  end

  def delegator_validation
     cred_delegator = CredentialDelegator.new(@item, params[:name])
     render_errors(cred_delegator.errors, cred_delegator.error_options) unless cred_delegator.valid?
  end

  def accessible_permit_keys
    ATTRIBUTES
  end

  def validate_params
    validator = Itil::CredentialsValidation.new(params[cname], @item, string_request_params?)
    render_custom_errors(validator, true) unless validator.valid?(action_name.to_sym)
  end

  def render_201_with_location
    render_blueprint(@item, 201, :credential)
  end

  def render_blueprint(obj, status_code, root, include_meta = false, **options)
    render_options = {view: :private_api_show, root: root}
    render_options.merge!({meta: { total_items: scoper.length, current_page: page, per_page: per_page}}) if include_meta
    @response_data = Itil::CredentialsBlueprint.render_as_hash(obj, render_options)
    @response_data[:mkp_data] = get_app_details unless options[:skip_mkp_data]
    render '/response', status: status_code
  end

  def validate_callback
    begin
      @auth_params = JWT.decode(params[:state], AuthHelper.get_service_secret('oauth2_callback'))[0]
      credential_data = BaseRedis.get_key(@auth_params['credential_meta'])
      @auth_params.merge!(JSON.parse(credential_data)) if credential_data.present?
    rescue => e
      error_context = {
        # Essential fields only
        component: 'credentials_controller',
        operation: 'oauth_callback_validation',

        # Request context
        request_params: params.inspect,
        user_agent: request.user_agent,
        remote_ip: request.remote_ip,

        # Error details
        error_class: e.class.name,
        error_message: e.message
      }

      NewRelic::Agent.notice_error(
        Workflow::Exceptions::Credential::OAuthCallbackError.new(
          "OAuth callback validation failed | act_em: #{e.message} | act_ec: #{e.class}"
        ),
        custom_params: error_context
      )
      @response_data = {status: 'failure'}
      render '/response', status: 401
    end
  end

  def private_api_user_check?
    if current_action?('oauth_callback')
      @current_user = current_account.system_user_from_cache
    else
      super
    end
  end

  def get_app_details
    app_list = {}
    orch_apps_obj = load_orchestration_apps
    app_list.merge!(devops_apps_list) if Account.current.features_included?(:devops_platform)
    return app_list unless orch_apps_obj[:non_installed_apps].present? || orch_apps_obj[:installed_apps].present?
    APP_LIST.each do |app_name|
      app_details = {}
      if orch_apps_obj[:non_installed_apps].present? && orch_apps_obj[:non_installed_apps].include?(app_name)
        app_details['display_name'] = orch_apps_obj.dig(:non_installed_apps, app_name, 'locale', 'texts', 'display_name')
        app_details['id'] = orch_apps_obj.dig(:non_installed_apps, app_name, 'id')
      elsif orch_apps_obj[:installed_apps].present? && orch_apps_obj[:installed_apps].include?(app_name)
        app_details['display_name'] = orch_apps_obj.dig(:installed_apps, app_name, 'display_name')
        app_details['id'] = orch_apps_obj.dig(:installed_apps, app_name, 'app_id')
      end
      app_details['category_id'] = Va::OrchestrationConstants::ORC_CATEGORY['id']
      app_list[app_name] = app_details
    end
    app_list
  end

  def devops_apps_list
    app_list = {}
    devops_app = Cache::Memcache::Global.fetch_mkp_devops_apps_from_cache
    return app_list if devops_app.blank?
    DEVOPS_APP_NAME.each do |app_name|
      next unless devops_app.key?(app_name)
      app_details = extract_app_details(devops_app, app_name)
      app_list[app_name] = app_details
    end
    app_list
  end

  def extract_app_details(apps_obj, app_name)
    {}.tap do |h|
      h[:display_name] = apps_obj[app_name].dig('locale', 'texts', 'display_name')
      h[:category_id] =  DevopsPlatform::Public::Constants::MKP_CATEGORY_ID
      h[:id] = apps_obj[app_name].dig('id')
    end
  end

  def permissible(workspace_id, permissible_workspace_ids)
    return super unless index?
    (workspace_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID) ? permissible_workspace_ids.present? : permissible_workspace_ids.include?(workspace_id)
  end

  def admin_module
    true
  end

  def callback_key(preview_code)
    Redis::RedisKeys.multi_key(:credentials_callback_code, Account.current.id, preview_code)
  end
end
