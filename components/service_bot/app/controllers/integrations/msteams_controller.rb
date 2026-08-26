# frozen_string_literal: true
module Integrations
  class MsteamsController < Integrations::OauthController

    include Integrations::Constants
    include Integrations::Marketplace::LayoutHelper

    APP_NAME = APP_NAMES[:msteams]
    DEFAULT_INPUTS = {
      inputs: {
        'agent_updated' => true,
        'reply_added' => true,
        'note_added' => true,
        'status_or_priority_changed' => true,
        'group_updated' => true,
        'service_request' => true,
        'agent_change_approval' => true,
        'requester_ticket_reply_added' => true,
        'requester_ticket_resolved' => true,
        'requester_service_request_approval' => true,
        'requester_change_approval' => true,
        'ml_suggestions' => true
       }
    }

    VERSION = 'V2'

    ERROR = {
      'unauthorized_client' => 'integrations.service_bot.msteams.unauthorized_client',
      'access_denied' => 'integrations.service_bot.msteams.access_denied',
      'fw_integration_already_exists' => 'integrations.msteams.message.account_already_linked',
      'unknown' => 'integrations.service_bot.msteams.unknown'
    }
    ERROR.default = 'integrations.service_bot.msteams.unknown'

    def oauth
      create_product_account.call
      redirect_to msteams_oauth2_url
    end

    def callback
      handle_msteams_setup
    end

    def edit
      if installed_app.present?
        @action = "update".freeze
        render_msteams_settings
      else
        render_app_not_found
      end
    end

    def update
      render_app_not_found and return if installed_app.blank?
      params_hash(installed_application_params).map { |config, value| installed_app["configs"][:inputs][config] = value.to_bool }
      installed_app.save!
      delete_whitelist_groups
      create_whitelist_groups
      flash[:notice] = t(:'flash.application.update.success')
      redirect_to("#{msteams_url}#{settings_path}")
    end

    def new
      if current_installed_app.present?
        @action = "install"
        render_msteams_settings
      else
        render_install_error
      end
    end

    private

    def handle_msteams_setup
      if params[:error_code]
        flash[:error] = t(ERROR[params[:error_code]])
        redirect_to msteams_url
      else
        setup_msteams
        flash[:notice] = t('integrations.service_bot.msteams.authorization_completed')
        redirect_to "#{msteams_url}#{settings_path}"
      end
    end

    def setup_msteams
      msteams_save_configs.call
    end

    def msteams_save_configs
      @_msteams_save_configs ||= ::ServiceBot::Msteams::SaveConfigs.new(params: params)
    end

    def installed_application_params
      params['configs'].permit(:agent_updated, :reply_added, :note_added, :status_or_priority_changed, :group_updated, :service_request, :agent_change_approval, :requester_ticket_reply_added, :requester_ticket_resolved, :requester_service_request_approval, :requester_change_approval, :ml_suggestions, :msteams_setup_completed, :mandate_business_rules)
    end

    def render_app_not_found
      flash[:error] = t("integrations.#{APP_NAME}.message.no_app_found")
      redirect_to redirection_url
    end

    def current_installed_app
      @_current_installed_app ||= (installed_app.presence || new_installed_app)
    end

    def redirection_url
      "#{msteams_url}#{settings_path}"
    end

    def render_install_error
      flash[:error] = t(:'flash.application.install.error')
      redirect_to integrations_applications_path
    end

    def new_installed_app
      @installed_app ||= current_account.installed_applications.build(application: application, configs: DEFAULT_INPUTS)
    end

    def application
      @application ||= Integrations::Application.find_by(name: APP_NAME)
    end

    def render_msteams_settings
      redirect_to msteams_settings_url
    end

    def installed_app
      @installed_app ||= current_account.installed_app_data(APP_NAME)
    end

    def virtual_agent_with_esm?
      current_account.virtual_agent_with_esm?
    end

    def enable_ml_prediction
      @installed_app.configs[:inputs][MSTEAMS_ML_SUGGESTIONS] = true
    end

    def msteams_v2_flag_disabled_or_freshid_v1?
      !current_account.freshid_org_v2_enabled? || !current_account.ms_teams_v2?
    end

    def create_product_account
      @_create_product_account = IntegrationServices::Services::Freshconnect::CreateProductAccount.new
    end

    def msteams_oauth2_url
      IntegrationServices::Services::ServiceBot::MsteamsOauthUrlGenerator.new(request: request,
                                                                            params: params).call
    end

    def delete_whitelist_groups
      return if params[:existing_whitelist_groups].blank?
      groups_to_remove = params[:existing_whitelist_groups].reject { |group_id| params[:new_whitelist_groups]&.include?(group_id) }
      ::ServiceBot::Actions::DeleteWhitelistGroups.new({
        group_ids: groups_to_remove,
        realm: 'ms_teams' }
      ).call if groups_to_remove.present?
    end

    def create_whitelist_groups
      return if params[:new_whitelist_groups].blank?
      groups_to_add = params[:new_whitelist_groups].reject { |group_id| params[:existing_whitelist_groups]&.include?(group_id) }
      ::ServiceBot::Actions::CreateWhitelistGroups.new({
          group_ids: groups_to_add,
          realm: 'ms_teams'
        }
      ).call if groups_to_add.present?
    end

    def app_upgrade?
      ::ServiceBot::Msteams::InstallationConfigs.states[:app_upgrade]
    end

    def msteams_url
      ms_teams_entry_path = WorkspaceStrategies::Helpers::ServiceBot.fetch(:msteams_oauth_url)
      URI::HTTPS.build(host: current_account.host, path: ms_teams_entry_path).to_s
    end

    def msteams_settings_url
      redirect_path = WorkspaceStrategies::Helpers::ServiceBot.fetch(:msteams_settings_url)
      URI::HTTPS.build(host: current_account.host, path: redirect_path).to_s
    end

    def settings_path
      app_upgrade? ? '/settings' : '/settings?setup=true'
    end
  end
end
