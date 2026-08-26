# frozen_string_literal: true

class VirtualAgent::App::ServiceBotSlack
  APP_VERSION = 2
  def initialize(installed_app:)
    @current_workspace = installed_app
  end

  def setup_completed?
    configs.dig(:setup_completed)
  end

  def mandate_business_rules?
    configs.dig(:mandate_business_rules)
  end

  def user_oauth_url
    "#{SERVICE_BOT_CONFIG[:freshchannel][:install_host]}/api/v2/webhook/slack/redirect/#{SERVICE_BOT_CONFIG[:slack][:app_id]}?channel_id=#{channel_id}&app_version=#{APP_VERSION}"
  end

  def channel_id
    configs.dig(:channel_id)
  end

  def groups
    begin
      ServicebotBlueprint.render_as_hash(ServiceBot::Actions::SlackGroups.new(workspace_id: workspace_id).call, view: :slack_groups)
    rescue
      []
    end
  end

  def configs
    (@current_workspace&.configs || {}).with_indifferent_access
  end

  def workspace_id
    @current_workspace.respond_to?(:remote_integratable_id) ? @current_workspace.remote_integratable_id : nil
  end
end
