# frozen_string_literal: true
module ServiceBot
  module Msteams
    # Wrapper for MS Teams IntegratedResource (multi-tenancy tenant)
    class TenantResource
      def initialize(tenant_id: nil, resource: nil)
        @tenant_id = tenant_id
        @resource = resource || Account.current.installed_applications.includes(:application).index_by { |v| v.application.name.to_sym }[:msteams].integrated_resources.find_by(remote_integratable_id: tenant_id)
      end

      # Returns all MS Teams tenants for the account
      def self.all
        return [] unless msteams_app
        resources(msteams_app.integrated_resources)
      end

      # Returns MS Teams tenants filtered by tenant IDs
      def self.where(tenant_ids: [])
        return [] unless msteams_app
        resources(msteams_app.integrated_resources.where(remote_integratable_id: tenant_ids))
      end

      # Sets the configuration for this tenant
      def configs=(config_data)
        self.config_data = config_data
      end

      # Returns the configuration for this tenant
      def configs
        config_data
      end

      # Returns notification settings from the inputs config
      def notification_configs
        (config_data[:inputs] || {}).with_indifferent_access
      end

      # Returns feature configurations for this tenant
      def feature_configs
        ServiceBot::Msteams::FeatureConfigs.new(params: { tenant_id: remote_integratable_id }).call
      end

      # Checks if tenant needs OAuth authentication (upgrade required)
      def auth_required
        ServiceBot::Msteams::CurrentTenant.new(tenant_id: remote_integratable_id).msteams_upgrade_needed?
      end

      # Checks if tenant supports RSC (Resource Specific Consent) permissions
      def msteams_rsc_supported
        ServiceBot::Msteams::CurrentTenant.new(tenant_id: remote_integratable_id).msteams_rsc_supported?
      end

      # Checks if a specific notification type is enabled for this tenant
      def notification_supported?(options:, config_name:)
        notification_configs.dig(
          VIRTUAL_AGENT_CONFIG_MATRIX.dig(:msteams, :notifications, options[:type], config_name)
        )
      end

      private

      def self.msteams_app
        Account.current.msteams_app
      end

      def method_missing(method, *args)
        return @resource.send(method, *args) if @resource.respond_to?(method)
        super
      end

      def respond_to_missing?(method, include_private = false)
        @resource.respond_to?(method, include_private) || super
      end

      def self.resources(integrated_resources)
        (integrated_resources || []).map { |resource| new(resource: resource) }
      end
    end
  end
end
