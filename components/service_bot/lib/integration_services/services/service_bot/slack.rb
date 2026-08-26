# frozen_string_literal: true

class IntegrationServices::Services::ServiceBot::Slack
  def initialize(params:)
    @params = (params || {}).with_indifferent_access
    @current_account = Account.current
  end

  def install
    workspace.call
  end

  delegate :errors, to: :workspace

  private

  def workspace
    @_create_workspace ||= ::ServiceBot::Slack::Workspace::Add.new(params: @params)
  end

  def default_configs
    input_data = { 'channel_id' => @params[:channel_id] }
    input_data['version'] = ::ServiceBot.slack_install_version
    {
      'inputs' => input_data,
      'notifications' => notification_configs,
      'virtual_agent' => true,
      'workspace_name' => workspace_name
    }
  end

  def notification_configs
    { 'ticket_status_change' => true, 'ticket_reply' => true,
      'sr_approval' => true, 'change_approval' => true }
  end

  def workspace_name
    @params[:name]
  end
end
