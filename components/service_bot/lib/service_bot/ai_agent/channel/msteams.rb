# frozen_string_literal: true

module ServiceBot
  module AiAgent
    module Channel
      class Msteams < BaseChannel
        protected

        def channel_type
          'MS_TEAMS'
        end

        def multi_instance?
          false
        end

        def installed?
          msteams_app.present?
        end

        def va_enabled?
          ServiceBot::Msteams::CurrentTenant.new.virtual_agent_enabled?
        end

        def instances
          @instances ||= begin
            tenants = ServiceBot::Msteams::TenantResource.all
            tenants.presence || Array(msteams_app)
          end
        end

        def instance_id(tenant)
          tenant_config = tenant.configs
          return tenant.id.to_s unless tenant_config.is_a?(Hash)

          tenant_config.with_indifferent_access.dig(:inputs, :tenant_id) || tenant.id.to_s
        end

        def instance_name(tenant)
          tenant.configs&.with_indifferent_access&.dig(:inputs, :tenant_name).presence || instance_id(tenant)
        end

        def instance_display_name(tenant)
          instance_name(tenant)
        end

        def extra_instance_fields(tenant)
          current_tenant = ServiceBot::Msteams::CurrentTenant.new(tenant_id: instance_id(tenant))
          { upgrade_available: current_tenant.msteams_upgrade_needed? }
        rescue StandardError => e
          log_warn("Error checking upgrade_available for msteams tenant", e)
          { upgrade_available: false }
        end

        private

        def msteams_app
          @account.msteams_app
        end
      end
    end
  end
end
