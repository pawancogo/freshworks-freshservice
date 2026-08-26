module Sandbox
  module DataMigration
    
    include Sandbox::HelperMethods
    include Sandbox::Formserv::ImportHandler
    include Sandbox::TableInfo
    include Helpdesk::ToggleEmailNotification

    def file_to_data args
      account_id = args[:account_id]
      master_account_id = args[:prod_account_id]
      current_user_email = args[:current_user_email]
      Sharding.select_shard_of(master_account_id) do
        prod_account = Account.fetch_by_id(master_account_id).make_current
        prod_account.users.find_by(email: current_user_email).make_current
        args[:prod_flag_config_lists] = Sandbox::Constants::FLAG_CONFIGS.select {|flag_config| prod_account.safe_send("#{flag_config}?")}
        Thread.current[:synergy_signup] = prod_account.features_included?(:fr_project)
      end
      sb_account = nil
      Sharding.select_shard_of(account_id) do
        sb_account = Account.fetch_by_id(account_id).make_current
        ActsAsTenant.current_tenant  = sb_account
        sb_account.workspaces.find_by(display_id: args[:workspace_id])
        path = get_sb_path(master_account_id, args[:workspace_id])
        # none of the notifications should go for an sandbox account.
        disable_notification(sb_account)
        @field_transform_mapper ||= {}
        @field_ff_transform_mapper ||= {}
        TABLE_ORDER.each do |table_association, dependencies|
          if FORMSERV_MODELS.include?(table_association)
            import_formserv_table(table_association.to_s, path)
          elsif LEGO_MODELS.include?(table_association)
            import_lego_object(table_association, path, args[:sb_acc_available])
          else
            bulk_import_data(table_association.to_s, path, args[:sb_acc_available])
          end
          if dependencies.present?
            dependencies.keys.each do |mod|
              FORMSERV_MODELS.include?(mod.to_s) ? import_formserv_table(mod.to_s, path) : bulk_import_data(mod.to_s, path, args[:sb_acc_available])
            end
          end
        end
        @sandbox_job.update_progress(CREATE_STATE[:file_to_data])
        args[:sb_acc_available] ? post_data_migration_local_workspace(args) : post_data_migration_activities(args)
        @migrate_job.mark_as_completed!
        @sandbox_job.mark_as_completed!
        @sandbox_job.update_progress(CREATE_STATE[:post_migration])
        send_notification(SB_CREATE_EMAIL, I18n.t('sandbox.live'), Account.current, args[:current_user_email], workspace_id: args[:workspace_id])
      end
    ensure
      enable_notification(sb_account) if sb_account.present?
    end
  end
end