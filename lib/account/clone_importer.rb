module Account::CloneImporter

  include Sandbox::Helper::EmailHelper
  include Sandbox::ModelConstants
  include Sandbox::Helper::AccountHelper
  include Sandbox::Helper::SyncHelper
  include Sandbox::PostMigrationHelper

  def import_clone_diff(signup_params, diff_hash, notify_to, agent_email, options = {},  parent_account_support_v2_enabled = "false", parent_freshid_v2_enabled = "false", source_region = PodConfig['CURRENT_REGION'])
    Sharding.select_latest_shard do
      Account.reset_current
      Rails.logger.info "import_clone_diff ::: signup_params ::: #{signup_params.inspect}"
      Thread.current[:account_clone] = true
      Thread.current[:synergy_signup] = signup_params.delete('synergy_signup') || signup_params.delete(:synergy_signup)
      time_zone = signup_params.delete('time_zone')
      esm = signup_params.key?(:esm) ? signup_params.delete(:esm) : signup_params.delete('esm')
      esm = esm.to_s == 'true'.freeze
      # Added additional loggers will be removed later
      Rails.logger.info "import_clone_diff ::: signup_params ::: esm variable ::: #{signup_params.inspect}"
      Rails.logger.info "import_clone_diff ::: esm ::: #{esm.inspect}"
      signup = Signup.new(signup_params)
      signup.instance_variable_set(:@time_zone, time_zone)
      signup.instance_variable_set(:@esm, esm)
      signup.save!
      dest_account = signup.account
      update_subscription(dest_account)
      cleanup_sandbox(dest_account)
      populate_vendor_form

      dest_acc_id = dest_account.id
      Thread.current[:clone_account] = dest_acc_id
      Thread.current[:cloned_account_id] = dest_acc_id
      ActsAsTenant.current_tenant = dest_account.make_current
      transaction_hash = construct_transaction_hash(diff_hash.deep_symbolize_keys!)
      # to handle parent-child dependency in ci_types
      transaction_hash[CMDB_CI_TYPE_MODEL] = transaction_hash[CMDB_CI_TYPE_MODEL].sort_by { |k, _v| k.to_i }.to_h
      initiate_sync(transaction_hash)

      dest_account.instance_variable_set(:@association_cache, {})
      options[:prod_flag_config_lists].each { |flag_config| dest_account.safe_send("enable_#{flag_config}!") }
      post_migration_params = { prod_account_id: dest_acc_id, source_account_id: options[:source_account_id], parent_account_support_v2_enabled: parent_account_support_v2_enabled, parent_freshid_v2_enabled: parent_freshid_v2_enabled, source_region: source_region, diff_hash: diff_hash }
      Rails.logger.info "import_clone_diff ::: #{options.inspect}"
      populate_user_field_groups
      post_migration_params.merge!({ current_user_email: agent_email, is_esm: true })
      post_data_migration_activities(post_migration_params)
      Account.current.clear_workspaces_from_cache
      Account.current.clear_ws_logo_from_cache
      Helpdesk::TicketField.new.clear_cache
      Account.current.workspaces_from_cache.each do |workspace|
        workspace.clear_ticket_fields_from_cache
        Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: Helpdesk::TicketField.name, workspace_id: workspace.display_id)
      end
      stringify_field_option(dest_account)
      SandboxNotifier.send_with_sidekiq(:send_mail, { subject: "Account clone success", link: dest_account.full_domain, to_email: notify_to, from_email: Freshservice::Support.email, type: ACCOUNT_CLONE})
      Rails.logger.info("Clone is successful for account #{dest_account.full_domain}")
    end
  end

  private

  CLONE_FIXTURES = %w(809_vendor_form.rb)

  def stringify_field_option(dest_account)
    dest_account.ticket_fields.reload.each do |field|
      field_options = field.field_options
      if field_options.present?
        field.field_options = field_options.deep_stringify_keys
        field.save
      end
    end
  end

  def populate_vendor_form
    SeedFu::PopulateSeed.populate(Itil::FeatureConstants::ALL_FIXTURES_PATHS, CLONE_FIXTURES)
  end

  def populate_user_field_groups
    ::SeedFixtures::HrDataManagementConfig.new(Account.current).seed_data(false)
  end
end
