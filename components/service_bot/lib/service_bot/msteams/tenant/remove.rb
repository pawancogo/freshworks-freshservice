
# frozen_string_literal: true

module ServiceBot
  module Msteams
    module Tenant
      # Removes MS Teams tenant (multi-tenancy) or entire app installation (single-tenancy)
      class Remove
        def initialize(params:)
          @tenant_id = params[:tenant_id]
        end

        # Removes specific tenant if tenant_id provided, otherwise removes entire MS Teams app
        def call
          @tenant_id ? delete_specific_tenant : delete_msteams_app
        end

        private

        # Deletes specific tenant and updates collaboration config if needed
        def delete_specific_tenant
          ActiveRecord::Base.transaction do
            update_collaboration_config
            cleanup_ai_agent_mappings(@tenant_id)
            single_tenant? ? delete_msteams_app : integrated_resource.destroy
          end
        end

        # Destroys the entire MS Teams InstalledApplication record (removing app also removed its association)
        def delete_msteams_app
          cleanup_all_ai_agent_mappings unless @tenant_id
          msteams_app.destroy
        end

        # Checks if this is the last remaining tenant
        def single_tenant?
          msteams_app.integrated_resources.one?
        end

        # Returns the IntegratedResource for this tenant
        def integrated_resource
          @_integrated_resource ||= msteams_app.integrated_resources.find_by(remote_integratable_id: @tenant_id)
        end

        # Returns the MS Teams InstalledApplication record
        def msteams_app
          @_msteams_app ||= Account.current.installed_applications.includes(:application)
                                   .find_by(applications: { name: 'msteams' })
        end

        def cleanup_ai_agent_mappings(tenant_id)
          ServiceBot::AiAgent::Services::ChannelMappingCleanupService.new(
            channel_type: :MS_TEAMS, channel_instance_id: tenant_id
          ).call
        end

        def cleanup_all_ai_agent_mappings
          ServiceBot::AiAgent::Services::ChannelMappingCleanupService.new(
            channel_type: :MS_TEAMS
          ).call
        end

        # Disables MS Teams collaboration config for the tenant being removed
        # Currently: Config is account-level, stored in Config.collaboration
        # Future (Multi-tenancy): Config should be workspace-specific
        #   - Each workspace/client will have its own collaboration config
        #   - Need to fetch config using the tenant's workspace_id
        #   - Only disable collaboration for that specific workspace
        def update_collaboration_config
          return if @tenant_id != collaboration_config.config.dig(:ms_teams, :tenant_id)
          collaboration_config.config = collaboration_config.config.deep_merge(
            { ms_teams: { enabled: false, tenant_id: nil } }
          )
          collaboration_config.save!
        end

        # Returns the collaboration configuration record for the account
        # TODO: Make this workspace-specific for true multi-tenancy
        def collaboration_config
          @collab_configs ||= ::Config.collaboration
        end
      end
    end
  end
end
