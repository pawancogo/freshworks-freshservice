# frozen_string_literal: true

module ServiceBot
  module Msteams
    # Wrapper class to access MS Teams tenant configuration (single or multi-tenancy)
    class CurrentTenant
      delegate :save!, :save, :configs=, to: :current_tenant

      def initialize(tenant_id: nil)
        @tenant_id = tenant_id
      end

      # Returns the tenant ID
      def remote_integratable_id
        current_tenant&.remote_integratable_id
      end

      # Checks if Virtual Agent/ML suggestions are enabled for this tenant
      def virtual_agent_enabled?
        inputs_config.dig(:ml_suggestions)
      end

      # Returns the Freshchannel channel ID for this tenant
      def channel_id
        inputs_config.dig(:channel_id)
      end

      # Returns the MS Teams app version
      def version
        tenant_version
      end

      # Checks if tenant supports RSC (Resource Specific Consent) permissions
      def msteams_rsc_supported?
        Account.current.conversational_support_in_msteams_channel? &&
          msteams_version_gte?(ServiceBot::MS_TEAMS_RSC_PERMISSION_VERSION)
      end

      def msteams_v2_account?
        msteams_version_gte?('V2')
      end

      # Compares tenant version with given version (e.g., "V7" >= "V5")
      def msteams_version_gte?(version)
        current_tenant && tenant_version && tenant_version[1..].to_i >= version[1..].to_i
      end

      # Checks if tenant needs to upgrade to the latest MS Teams app version
      def msteams_upgrade_needed?
        current_tenant.present? && !msteams_version_gte?(::ServiceBot.ms_teams_install_version)
      end

      # Returns the inputs hash from configs
      def inputs_config
        (configs.dig(:inputs) || configs).with_indifferent_access
      end

      # Extracts the version string from configs
      def tenant_version
        inputs_config.dig(:version) || inputs_config.dig('version')
      end

      # Returns all configuration for this tenant
      def configs
        return {} if current_tenant.blank?
        (current_tenant.configs || {}).with_indifferent_access
      end

      private

      # Returns InstalledApplication (single-tenancy) or IntegratedResource (multi-tenancy)
      def current_tenant
        @_current_tenant ||= (WorkspaceStrategies::Helpers::ServiceBot.fetch(:multi_msteams_tenant?) && @tenant_id) ? tenant : msteams_app
      end

      def tenant
        ServiceBot::Msteams::TenantResource.new(tenant_id: @tenant_id)
      end

      def msteams_app
        Account.current.msteams_app
      end
    end
  end
end
