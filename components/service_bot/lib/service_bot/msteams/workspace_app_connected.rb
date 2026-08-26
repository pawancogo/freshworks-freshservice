# frozen_string_literal: true
class ServiceBot::Msteams::WorkspaceAppConnected
  def initialize(input = {})
    @params = input[:params]
    @account = Account.current
    (user_from_email || system_user).make_current
  end

  def call
    migrate_hodor_group_channels
    update_configs
  end

  private

  def channel_id?
    installed_app.configs[:inputs][:channel_id].present? if installed_app
  end

  def installed_app
    @_installed_app ||= @account.installed_app_data(:msteams)
  end

  def application
    @_application ||= Integrations::Application.find_by(name: "msteams")
  end

  def teams_app
    installed_app.presence || new_teams_app
  end

  def update_configs
    tenant = WorkspaceStrategies::Helpers::ServiceBot.fetch(:multi_msteams_tenant?) ? integrated_resource : teams_app
    tenant.configs[:inputs][:channel_id] ||= @params["client"]["channel_id"].to_i
    tenant.configs[:inputs]["tenant_id"] ||= @params["client"]["channel_unique_id"]
    tenant.configs[:inputs]['version'] = "V#{@params.dig(:client, :app_version)}"
    tenant.save
  end

  def integrated_resource
    @_integrated_resource ||= begin
      create_workspace unless integrated_resource_exists?
      ServiceBot::Msteams::TenantResource.new(tenant_id: @params["client"]["channel_unique_id"])
    end
  end

  def integrated_resource_exists?
    Account.current.installed_applications.includes(:application).index_by { |v| v.application.name.to_sym }[:msteams]&.integrated_resources&.find_by(remote_integratable_id: @params["client"]["channel_unique_id"]).present?
  end

  def create_workspace
    ServiceBot::Msteams::Tenant::Add.new(params: @params).call
  end

  def new_teams_app
    @_new_teams_app ||= @account.installed_applications.build(application: application, configs: channel_configs)
  end

  def email
    @params[:app_users].first[:email]
  end

  def user_from_email
    Account.current.users.find_by(email: email)
  rescue StandardError => error
    Rails.logger.error("#{Thread.current[:message_uuid]} Error in WorkspaceAppConnected: #{error.to_s}")
    nil
  end

  def system_user
    Account.current.system_user_from_cache
  end

  def channel_configs
    {
          inputs: {
            :channel_id => @params["client"]["channel_id"].to_i,
            "tenant_id" => @params["client"]["channel_unique_id"],
          },
        }
  end

  # Migrate Group-Channel mapping data from hodorbot for to freshservice
  def migrate_hodor_group_channels
    return if account_migrated? || ServiceBot::Msteams::CurrentTenant.new(tenant_id: @params["client"]["channel_unique_id"]).msteams_v2_account?
    SidekiqWorker.enqueue(ServiceBot::Msteams::HodorGroupChannelMigrationWorker, { account_ids: [@account.id] })
  end

  def account_migrated?
    BaseRedis.sismember?(Redis::RedisKeys::HODOR_GROUP_CHANNEL_MIGRATED_ACCOUNT_SET, @account.id)
  end
end
