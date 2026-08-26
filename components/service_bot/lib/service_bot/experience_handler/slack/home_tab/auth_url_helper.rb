# frozen_string_literal: true
module ServiceBot::ExperienceHandler::Slack::HomeTab::AuthUrlHelper
  def common_template_params
    {
      user_oauth_done: user_oauth_done?,
      auth_url: auth_url,
      app_upgrade_url: app_upgrade_url,
      article_url: article_url,
      admin: admin?,
      show_upgrade_banner: show_upgrade_banner?,
      user_auth_needed: user_auth_needed?
    }
  end

  def article_url
    "https://support.freshservice.com/en/support/solutions/articles/50000003757-authorising-servicebot-in-slack/"
  end

  def admin?
    User.current.privilege?(:admin_tasks)
  end

  def show_upgrade_banner?
    admin? && ServiceBot::Slack::CurrentWorkspace.new(workspace_id: workspace_id).upgrade_available?
  end

  private

  def auth_url
    "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/webhook/slack/redirect/#{SERVICE_BOT_CONFIG[:slack][:app_id]}?teamId=#{team_id}&app_version=#{client_app_version}"
  end

  def user_app_version
    @params.dig(:app_users).first.dig(:profile, :app_version)
  end

  def profile_unique_id
    @params.dig(:app_users).first.dig(:profile, :profile_unique_id)
  end

  def client_app_version
    @params.dig(:client, :app_version)
  end

  def workspace_id
    @params.dig(:client, :channel_unique_id)
  end

  def team_id
    @params.dig(:action_block, :payload, :teamId)
  end

  def app_upgrade_url
    "#{host}/integrations/service_bot/slack/oauth?redirect_url=#{host}#{SERVICE_BOT_CONFIG['slack']['upgrade_url']}"
  end

  def host
    "https://#{current_portal.host}"
  end

  def current_portal
    Portal.current || Account.current.main_portal
  end

  def user_auth_needed?
    !user_oauth_done? || (user_oauth_done? && user_app_version.to_i < client_app_version.to_i)
  end
end
