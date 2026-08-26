# frozen_string_literal: true
module ServiceBot
  module Msteams
    class AppConfigs
      def initialize(params: {})
        @account = Account.current
      end

      def call
        config_json.merge(installation_info)
      end

      def config_json
        return {} if @account.msteams_app.blank?
        WorkspaceStrategies::Helpers::ServiceBot.fetch(:configs_json, self)
      end

      def workspace_configs_json
        # TODO: In multi-tenancy should rector this to return the list of tenants configured in specific client instead of listing from account.
        ServiceBot::Msteams::TenantBlueprint.render_as_json(ServiceBot::Msteams::TenantResource.all, { view: :app_configs }).first
      end

      def feature_configs_hash
        {
          auth_required: ServiceBot::Msteams::CurrentTenant.new.msteams_upgrade_needed?,
          msteams_rsc_supported: ServiceBot::Msteams::CurrentTenant.new.msteams_rsc_supported?,
          feature_configs: ServiceBot::Msteams::FeatureConfigs.new.call
        }
      end

      def installation_info
        {
          uninstall_in_progress: @account.channel_installation_disabled?(:msteams),
          installed: @account.msteams_app.present?,
          virtual_agent_with_esm: @account.virtual_agent_with_esm?,
          ai_agent_deployed: ai_agent_deployed_on_msteams?
        }
      end

      def ai_agent_deployed_on_msteams?
        @account.chat_ai_agent_deployed_channels[:msteams]
      end

      def msteams_notification_configs(tenant_id)
        ServiceBot::Msteams::FeatureConfigs.new(params: { tenant_id: tenant_id }).send(:msteams_config_data)
      end
    end
  end
end
