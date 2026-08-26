# frozen_string_literal: true

class Integrations::ServiceBot::SlackController < ApplicationController
  include Integrations::Marketplace::LayoutHelper
  ERROR = {
    'already_linked' => 'integrations.service_bot.slack.already_linked',
    'access_denied' => 'integrations.service_bot.slack.oauth_incomplete',
    'unknown' => 'integrations.service_bot.slack.unknown'
  }
  ERROR.default = 'integrations.service_bot.slack.unknown'

  def oauth
    redirect_to slack_oauth2_url
  end

  def callback
    if !params[:error_code] && installed_application
      update_version
      success_render
    else
      failure_render
    end
  end

  def edit
    (!params[:error_code] && installed_application) ? success_render : failure_render
  end

  def update
    current_workspace.configs = current_workspace.configs.deep_merge!(installed_application_params)
    if current_workspace.save
      delete_whitelist_groups
      create_whitelist_groups
      flash[:notice] = t('flash.application.update.success')
      head :ok
    else
      flash[:error] = t('flash.application.update.error')
      head :unprocessable_entity
    end
  end

  private

  def installed_application
    @installed_application ||= current_account.installed_app_data(:service_bot_slack)
  end

  def slack_oauth2_url
    IntegrationServices::Services::ServiceBot::SlackOauthUrlGenerator.new(request: request,
                                                                          params: params).call
  end

  def installed_application_params
    params['slack'].permit([ { notifications: [:ticket_status_change, :ticket_reply, :sr_approval, :change_approval] }, :virtual_agent, :setup_completed, :mandate_business_rules, :auto_incident_creation, :testing_mode, { testing_group: [:channel_name, :users] }
  ])
  end

  def success_render

      setup_slack
      flash[:notice] = t('integrations.service_bot.slack.authorization_completed')
      redirect_to "#{slack_entry_url}#{settings_path}"
  end

  def setup_slack
    save_slack_configs.call
  end

  def save_slack_configs
    @_save_slack_configs ||= ::ServiceBot::Slack::SaveConfigs.new(params: params)
  end

  def failure_render
    flash[:error] = params[:error_code] ? t(ERROR[params[:error_code]]) : t('integrations.slack_v2.message.no_app_found')
    redirect_to slack_entry_url
  end

  def slack_entry_url
    # TODO: Remove hardcoded Client::MSP_CLIENT_DISPLAY_ID during slack multitenancy support in MSP.
    slack_entry_path = strictly_global? ? '/a/admin/slack' : "/ws/#{Client::MSP_CLIENT_DISPLAY_ID}/a/admin/slack"
    URI::HTTPS.build(host: current_account.host, path: slack_entry_path).to_s
  end

  def update_version
    current_workspace.configs[:version] = ServiceBot.slack_install_version
    current_workspace.save!
  end

  def current_workspace
    @_current_workspace ||= ServiceBot::Slack::CurrentWorkspace.new(workspace_id: params[:channel_unique_id])
  end

  def delete_whitelist_groups
    ServiceBot::Slack::DeleteWhitelistGroupsService.new(params: params).call
  end

  def create_whitelist_groups
    ServiceBot::Slack::CreateWhitelistGroupsService.new(params: params).call
  end

  def settings_path
    query_params.present? ? "/settings?#{query_params}" : '/settings'
  end

  def query_params
    {
      workspace_id: params[:channel_unique_id]
    }.tap do |output|
      output[:setup] = 'true' unless save_slack_configs.direct_call_or_upgrade?
    end.compact.to_query
  end

  def mod
    :service_bot
  end
end
