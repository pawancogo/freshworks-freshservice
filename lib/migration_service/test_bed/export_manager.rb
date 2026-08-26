# frozen_string_literal: true

module MigrationService
  module TestBed
    class ExportManager < InstanceManagement::Core::AccountDataCloner
      def export
        begin
          target_account_id = -1
          source_account_id = Account.current.id
          self.source_account = Account.current
          ActsAsTenant.current_tenant = Account.current
          raise StandardError, "Source account and target account cannot be the same." if source_account_id == target_account_id
          config_set = compose_account_config_set(source_account_id, target_account_id, -1)
          export_bo_referred_entity(config_set)
          MigrationService::TestBed::Exporter.new(target_account_id: target_account_id, config_set: config_set).perform
          config_set
        rescue => ex
          Rails.logger.error "Failed to perform Account Data clone - #{source_account.id} with #{[ex.message, *ex.backtrace].join($/)}"
        ensure
          update_export_config_set_status(config_set, source_account) unless Account.current&.er_sandbox_sdk?
          ActsAsTenant.current_tenant = nil
        end
      end

      def compose_account_config_set(source_account_id, target_account_id, cloned_instance_id)
        workspace = Account.current.global_workspace_from_cache.make_current
        params = {
          name: "Test Bed Account Clone Config Set - #{source_account_id} - #{target_account_id}",
          operation_type: :export_set,
          operation_context: :clone_account,
          target_account_id: target_account_id,
          target_instance_id: cloned_instance_id,
          workspace_id: workspace.display_id ## TODO: workspace api_name or id
        }
        config_set = InstanceManagement::ConfigSet.find_by(params)
        config_set.config_set_items.in_batches.delete_all if config_set.present?
        config_set = InstanceManagement::ConfigSet.new(params) if config_set.blank?

        def config_set.validate_cloned_instance
        end

        return config_set if config_set.initiated?

        config_set.bulk_save_items(global_config_set_items(workspace, config_set))

        Account.current.workspaces_from_cache.find_each do |workspace|
          next if workspace.global_workspace?
          workspace.make_current
          config_set.bulk_save_items(local_config_set_items(workspace, config_set))
        end

        config_set.initiated!
        Rails.logger.info "Composed config set for account clone - #{Account.current.id}"
        config_set
      end
    end
  end
end
