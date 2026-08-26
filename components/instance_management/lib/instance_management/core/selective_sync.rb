# frozen_string_literal: true

module InstanceManagement
  module Core
    class SelectiveSync
      include InstanceManagement::Constants
      include InstanceManagement::ExportHelperMethods

      attr_accessor :config_set, :target_account, :export_workspace_api_name, :sync_status, :source_account, :source_user, :source_account_id, :target_config_set

      def sync(sync_params)
        self.source_account = Account.current
        self.source_account_id = Account.current.id
        self.source_user = source_account.users.find_by(api_name: sync_params[:user_api_name]).make_current
        ActsAsTenant.current_tenant = Account.current
        self.config_set = Account.current.config_sets.active.includes(:config_set_items).find_by(id: sync_params[:config_set_id])
        target_account_id = config_set.target_account_id
        self.export_workspace_api_name = config_set.workspace.api_name
        source_workspace_mode = source_account.multi_workspace_mode?
        InstanceManagement::Core::DataExporter.new(target_account_id: target_account_id, config_set: config_set).perform
        Sharding.select_shard_of(target_account_id) do
          self.target_account = Account.fetch_by_id(target_account_id).make_current
          ActsAsTenant.current_tenant = Account.current
          return unless InstanceManagement::TargetAccountValidator.new(config_set, { source_user_email_api_name: source_user.api_name, source_workspace_mode:  source_workspace_mode}).validate_account
          target_account.users.find_by(api_name: source_user.api_name).make_current

          InstanceManagement::Core::DataImporter.new(
            export_config_set_id: config_set.id,
            source_account_id: config_set.source_account_id,
            config_set_path: config_set.export_path,
            config_set_name: config_set.name,
            config_set_description: config_set.description,
            operation_context: InstanceManagement::ConfigSet.operation_contexts[:selective_sync],
            workspace_api_name: export_workspace_api_name
          ).perform_with_retry
          self.target_config_set = target_account.config_sets.find_by(linked_config_set_id: config_set.id)
          self.sync_status = target_config_set.status
        end
      rescue => ex
        Rails.logger.error "Failed to perform Selective Sync : source_account_id - #{config_set.source_account_id}, target_account_id - #{config_set.target_account_id} with #{[ex.message, *ex.backtrace].join($/)}"
        source_account.make_current
        source_user.make_current
        ActsAsTenant.current_tenant = Account.current
        self.sync_status = config_set.status
      ensure
        send_sync_notification
        update_export_config_set_status(config_set, source_account)
        ActsAsTenant.current_tenant = nil
      end

      private

      def send_sync_notification
        subject = I18n.t("instance_management.cloned_instance.email.sync.#{sync_status}", config_set_name: config_set.name, target_instance_name: target_account.name)
        src_config_set_review_url = I18n.t("instance_management.cloned_instance.email.sync.config_set_review_url", domain: source_account.full_domain, config_set_id: config_set.id, workspace_id: config_set.workspace_id)
        trg_config_set_review_url = I18n.t("instance_management.cloned_instance.email.sync.config_set_review_url", domain: target_account.full_domain, config_set_id: target_config_set.id, workspace_id: target_config_set.workspace_id)
        InstanceManagement::ConfigSetNotifier.send_with_sidekiq(:send_mail, { template_name: 'import_notifier', subject: subject, to_email: source_user.email, source_instance_name: source_account.name, source_link: source_account.full_domain, target_instance_name: target_account.name, target_link: target_account.full_domain, src_config_set_review_url: src_config_set_review_url, trg_config_set_review_url: trg_config_set_review_url, user_name: source_user.name, status: sync_status})
      end
    end
  end
end
