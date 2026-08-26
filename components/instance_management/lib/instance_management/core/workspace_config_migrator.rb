# frozen_string_literal: true

module InstanceManagement
  module Core
    class WorkspaceConfigMigrator
      include InstanceManagement::Constants
      include InstanceManagement::ExportHelperMethods
      attr_accessor :config_set

      def migrate(params)
        begin
          ActsAsTenant.current_tenant = Account.current
          Account.current.users.find_by(api_name: params[:user_api_name]).make_current
          self.config_set = Account.current.config_sets.find_by(id: params[:config_set_id])
          return if config_set.completed?
          InstanceManagement::Core::DataExporter.new(config_set: config_set).perform
          InstanceManagement::Core::WsDataImporter.new(
            export_config_set: config_set,
            export_config_set_id: config_set.id,
            source_account_id: config_set.source_account_id,
            config_set_path: config_set.export_path,
            operation_context: InstanceManagement::ConfigSet.operation_contexts[config_set.operation_context],
            workspace_api_name: config_set.source_workspace.api_name,
            target_workspace_id: config_set.target_workspace_id,
            linked_config_set_id: config_set.id,
            config_set_name: config_set.name,
            config_set_description: config_set.description
          ).perform_with_retry
        rescue => ex
          config_set.update(status: InstanceManagement::ConfigSet.statuses[:failed])
          Rails.logger.error "Failed to perform Account Data Import : source_account_id - #{config_set.source_account_id}, target_account_id - #{config_set.target_account_id} with #{[ex.message, *ex.backtrace].join($/)}"
        ensure
          update_export_config_set_status(config_set)
          send_sync_notification
          ActsAsTenant.current_tenant = nil
        end
      end

      private

      def send_sync_notification
        subject = I18n.t("instance_management.cloned_instance.email.clone.#{config_set.status.to_s}", config_set_name: config_set.name, target_instance_name: config_set.target_workspace.name)
        InstanceManagement::ConfigSetNotifier.send_with_sidekiq(:send_mail, { template_name: 'ws_import_notifier', subject: subject, to_email: User.current.email,  status: config_set.status, config_set_name: config_set.name, target_workspace: config_set.target_workspace.name, user_name: User.current.name})
      end
    end
  end
end
