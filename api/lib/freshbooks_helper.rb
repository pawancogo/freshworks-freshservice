# frozen_string_literal: true
module FreshbooksHelper
  include Integrations::Freshbooks::Api
  APP_NAME = Integrations::Constants::APP_NAMES[:freshbooks]
  # 11 hours expiry time , since the api token in freshbooks will be expired in 11 hours
  CONFIGS_EXPIRY_TIME = 39600
  PERMITTED_TASK_PARAMS = %i(name billable)

  def check_and_refresh_oauth_token(installed_app = @installed_app)
    @installed_app ||= installed_app
    @current_account ||= installed_app.account
    retrive_tokens_from_redis
    reset_oauth_token if @config_hash.nil?
  end

  def get_response_from_freshbooks(method, options = nil)
    options ||= @options
    http_parameter = construct_params_for_http(method, options)
    return http_parameter unless http_parameter[:res_code] != '400'
    make_rest_call(http_parameter)
  end

  def add_time_entry_to_integrated_resources(response, time_sheet_id)
    application = Integrations::Application.find_by(name: APP_NAME)
    config_data = config_data_params(response)
    resource = { 'application_id' => application.id, integrated_resource: { local_integratable_id: time_sheet_id,
                 remote_integratable_id: response[:json_data]['time_entry']['id'],
                 local_integratable_type: 'Helpdesk::TimeSheet', account: current_account, config_data: config_data}}
    Integrations::IntegratedResource.createResource(resource)
  end

  def load_object
    @installed_app = current_account.installed_app_data(self.class::APP_NAME)
    log_and_render_404 unless @installed_app
  end

  def verify_params_as_integer(params)
    params.to_i.is_a? Integer
  end

  def config_data_params(response)
    { time_entry: response[:json_data]['time_entry'].slice('id', 'client_id', 'project_id', 'task_id', 'billable', 'service_id').symbolize_keys }
  end

  private

  def save_new_key_to_redis(new_keys)
    config_params = {
      app_name: APP_NAME,
      oauth_token: new_keys[:json_data]['access_token'],
      refresh_token: new_keys[:json_data]['refresh_token']
    }
    key_options = { account_id: @current_account.id, provider: APP_NAME}
    key_spec = Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, key_options)
    Redis::KeyValueStore.new(key_spec, config_params.to_json, {group: :integration, expire: CONFIGS_EXPIRY_TIME}).set_key
  end

  def retrive_tokens_from_redis
    key_options = { account_id: @current_account.id, provider: 'freshbooks'}
    @kv_store = Redis::KeyValueStore.new(Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, key_options))
    @kv_store.group = :integration
    app_config = @kv_store.get_key
    @config_hash = JSON.parse(app_config) if app_config
  end

  def reset_oauth_token
    new_keys = get_freshbooks_access_token
    save_new_key_to_redis(new_keys)
    # save the new keys obtained to db
    @installed_app[:configs][:inputs]['oauth_token'] = new_keys[:json_data]['access_token']
    @installed_app[:configs][:inputs]['refresh_token'] = new_keys[:json_data]['refresh_token']
    @installed_app.save!
  end

  def get_freshbooks_access_token
    integrations_url = AppConfig['integrations_url'][Rails.env] + '/auth/freshbooks/callback'
    keys = Integrations::OauthHelper::get_oauth_keys['freshbooks']
    options = {
      body: {
        grant_type: 'refresh_token',
        refresh_token: @installed_app.configs[:inputs]['refresh_token'],
        client_id: keys['consumer_token'],
        client_secret: keys['consumer_secret'],
        redirect_uri: integrations_url
      }
    }
    get_response_from_freshbooks(:get_bearer_token, options)
  end
end
