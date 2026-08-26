# frozen_string_literal: true
class Integrations::FreshbooksController < Integrations::OauthController
  include Integrations::Freshbooks::Api
  include Redis::RedisKeys
  include Redis::IntegrationsRedis
  include FreshbooksHelper
  include Integrations::Marketplace::LayoutHelper

  APP_NAME = Integrations::Constants::APP_NAMES[:freshbooks]
  WHITELISTED_PARAMS = %w(title freshbooks_note api_url api_key)

  before_action :load_installed_app, :old_app_check, only: [:edit, :update]
  before_action :build_installed_app, only: [:new, :install]
  before_action :build_app_configs, only: [:install, :update]

  def new
    @action = 'install'
    render_freshbooks_settings
  rescue => e
    NewRelic::Agent.notice_error(e, {custom_params: {description: "Problem in installing freshbook application : #{e.message}"}})
    flash[:error] = t(:'flash.application.install.error')
    redirect_to integrations_applications_path
  end

  def edit
    @action = 'update'
    render_freshbooks_settings
  end

  def install
    begin
      retrive_tokens_from_redis
      sanitize_params unless @config_hash.nil? && params['configs'].nil?
      installed_application = Integrations::Application.install_or_update(@app_name, current_account.id, @config_hash)
      flash[:notice] = t(:'flash.application.install.success') if installed_application
    rescue => e
      NewRelic::Agent.notice_error(e)
      flash[:error] = installed_application.try(:errors).present? ? installed_application.errors[:base] : t(:'flash.application.install.error')
    end
    redirect_to integrations_applications_path
  end

  def update
    begin
      if @config_hash
        sanitize_params unless @config_hash.nil? && params['configs'].nil?
        Integrations::Application.install_or_update(@app_name, current_account.id, @config_hash)
      else
        @installed_app.save!
      end
    rescue => e
      handle_error(e)
    end
    flash[:notice] = t(:'flash.application.update.success')
    redirect_to integrations_applications_path
  end

  private

  def build_app_configs
    params_hash(params['configs']).map { |k, v| @installed_app['configs'][:inputs][k] = v if WHITELISTED_PARAMS.include? k }
  end

  def render_freshbooks_settings
    render template: 'integrations/applications/oauth_migration_settings_page'
  end

  def old_app_check
    return unless @installed_app[:configs][:inputs]['api_url'].present?
    @old_app = true
    @old_app = nil if retrive_tokens_from_redis.present? && !request.referer.include?('integrations/applications')
  end

  def fetch_account_id(params = {} )
    options = { token: params }
    http_parameter = construct_params_for_http(:identity_call, options)
    res_data = make_rest_call(http_parameter)
    business_memberships = res_data.dig(:json_data, 'response', 'business_memberships', 0)
    @business_id = business_memberships.dig('business', 'id')
    business_memberships.dig('business', 'account_id')
  end

  def sanitize_params
    @config_hash['title'] = params['configs']['title']
    @config_hash['freshbooks_note'] = params['configs']['freshbooks_note']
    @config_hash['account_id'] = fetch_account_id(@config_hash['oauth_token'])
    @config_hash['company_id'] = @business_id if @business_id
    @app_name = @config_hash.delete('app_name')
    return if action == :install
    @config_hash['api_url'] = nil
    @config_hash['api_key'] = nil
    @config_hash.delete('old_account')
  end
end
