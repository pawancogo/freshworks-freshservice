# frozen_string_literal: true

class VirtualAgent::App
  FACTORY = {
    'msteams' => VirtualAgent::App::Msteams,
    'service_bot_slack' => VirtualAgent::App::ServiceBotSlack
  }.with_indifferent_access
  NAMES = FACTORY.keys

  delegate :setup_completed?, :authenticated?, :mandate_business_rules?, :channel_id, :user_oauth_url, :version, :groups, :configs,  to: :@virtual_agent_app

  def initialize(app: nil, name: nil, workspace_id: nil, tenant_id: nil)
    @account = Account.current
    @installed_app = app || @account.installed_app_data(name)
    @name = name || @installed_app.name
    @workspace_id = workspace_id
    @tenant_id = tenant_id
    @virtual_agent_app = virtual_agent_application
  end

  class << self
    def all
      NAMES.each_with_object({}) do |app_name, output|
        app = Account.current.installed_app_data(app_name)
        output[app_name] = VirtualAgent::App.new(app: app) if app
      end
    end

    def announcement_sent?(account = Account.current)
      BaseRedis.sismember?(announcement_sent_accounts_key, account.id)
    end

    def announcement_sent!(account = Account.current)
      BaseRedis.sadd(announcement_sent_accounts_key, account.id)
    end

    def clear_annoucement_sent!(account = Account.current)
      BaseRedis.srem(announcement_sent_accounts_key, account.id)
    end

    private

    def announcement_sent_accounts_key
      Itil::RedisKeys::VA_ANNOUNCED_ACCOUNTS
    end
  end

  def installed?
    @installed_app.present?
  end

  def virtual_agent_application
    if multi_slack_workspace?
      FACTORY[@name].new(installed_app: slack_workspace)
    elsif multi_msteams_tenant?
      FACTORY[@name].new(installed_app: msteams_tenant)
    else
      FACTORY[@name].new(installed_app: @installed_app)
    end
  end

  def slack_workspace
    ServiceBot::Slack::CurrentWorkspace.new(workspace_id: @workspace_id)
  end

  def msteams_tenant
    ServiceBot::Msteams::CurrentTenant.new(tenant_id: @tenant_id)
  end

  def method_missing(method, *args)
    return @installed_app.send(method, *args) if @installed_app.respond_to?(method)
    super
  end

  def multi_slack_workspace?
    @name.eql?(:service_bot_slack)
  end

  def multi_msteams_tenant?
    WorkspaceStrategies::Helpers::ServiceBot.fetch(:multi_msteams_tenant?) && @name.eql?(:msteams)
  end
end
