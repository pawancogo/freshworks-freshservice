# frozen_string_literal: true
class Integrations::WorkflowMaxController < Integrations::OauthController
  include Integrations::Marketplace::LayoutHelper

  APP_NAME = Integrations::Constants::APP_NAMES[:workflow_max]
  WHITELISTED_PARAMS = %w(title workflow_max_note)

  before_action :retrive_tokens_from_redis, only: [:install, :edit, :update]
  before_action :load_installed_app, :old_app?, only: [:edit, :update]
  before_action :build_installed_app, only: [:new, :install]
  before_action :build_app_configs, only: [:install, :update]
  def new
    @action = 'install'
    render_workflowmax_settings
  end

  def edit
    @action = 'update'
    render_workflowmax_settings
  end

  def install
    begin
      installed_application = build_app_for_install_or_update
    rescue => e
      NewRelic::Agent.notice_error(e)
      flash[:error] = installed_application.try(:errors).present? ? installed_application.errors[:base] : t(:'flash.application.install.error')
    end
    flash[:notice] = t(:'flash.application.install.success')
    redirect_to integrations_applications_path
  end

  def update
    begin
      if @config_hash
        build_app_for_install_or_update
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

  def build_app_for_install_or_update
    return if @config_hash.nil? && params['configs'].nil?
    build_app_params
    SidekiqWorker.enqueue(Integrations::WorkflowmaxWorker, { acc_id: current_account.id }) unless @installed_app.blank? if action == :update
    return Integrations::Application.install_or_update(@app_name, current_account.id, @config_hash)
  end

  def build_app_configs
    params_hash(params["configs"]).map { |k, v| @installed_app['configs'][:inputs][k] = v if WHITELISTED_PARAMS.include? k }
  end

  def render_workflowmax_settings
    render template: 'integrations/applications/oauth_migration_settings_page'
  end

  def retrive_tokens_from_redis
    key_options = { account_id: @current_account.id, provider: APP_NAME}
    @kv_store = Redis::KeyValueStore.new(Redis::KeySpec.new(Redis::RedisKeys::APPS_AUTH_REDIRECT_OAUTH, key_options))
    @kv_store.group = :integration
    app_config = @kv_store.get_key
    @config_hash = JSON.parse(app_config) if app_config && JSON.parse(app_config)
  end

  def old_app?
    return unless @installed_app && @installed_app[:configs][:inputs]['oauth_token'].nil?
    @old_app = false if @installed_app.configs[:inputs]['oauth_app'] == 'true'
    @old_app = @config_hash.present? ? false : true
  end

  def build_app_params
    @config_hash['title'] = APP_NAME
    @config_hash['workflow_max_note'] = params['configs']['workflow_max_note']
    @app_name = APP_NAME
    @config_hash['oauth_app'] = 'true'
  end
end
