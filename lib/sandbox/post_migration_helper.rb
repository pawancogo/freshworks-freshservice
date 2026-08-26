module Sandbox::PostMigrationHelper 
    include Sandbox::Constants
    include Sandbox::Helper::FreshidMigrationHelper
    include Metering::Helper
    include Sandbox::Helper::BoMigrationHelper
    include Sandbox::Utils
    include Sandbox::Helper::AccountHelper
    include Sandbox::Helper::CatalogItemPostMigrationHelper

    def post_data_migration_activities(args, sync_data = nil)
      account = Account.current
      if sync_data.nil?
        seed_workspace_fixture(args[:current_user_email]) if args[:is_esm]
        migration_options = {}
        unless Thread.current[:account_clone]
          freshid_v1_migration(args, account)
          migration_options.merge!(sandbox_create: true)
        end
        # Freshid V2 Migration
        freshid_v2_migration(args, migration_options)
        unless Thread.current[:account_clone]
          prod_account_id = args[:prod_account_id]
          prod_org_details = get_prod_account_self_serv_details(prod_account_id)
          GlobalSidekiqWorker.enqueue(Freshid::V2::SsoMigration, { enable_sso_migration: true, account_ids: [account.id], account_org_map: {account.id => prod_org_details[:organisation_domain]} }) if prod_org_details[:freshid_v2_sso_migration_enabled]
        end
        # this is a temporary fix. Need to analyze why sandbox feature is missed in cache
        account.clear_account_features_cache
        account.clear_account_additional_settings_from_cache
        # enable the redis key in clone or sandbox account, if enabled in main account.
        prod_account_id = args[:source_account_id] || args[:prod_account_id]
        account.set_disable_esm_bf_mandate_key(true) if BaseRedis.key_exists?(Redis::RedisKeys.key(:disable_business_function_mandate, prod_account_id))
        args[:prod_flag_config_lists].each { |flag_config| account.safe_send("enable_#{flag_config}!") }
        enable_ubx(account) if Thread.current[:account_clone]
        post_data_to_search_V2
        sync_ws_data_to_central
        populate_workflow_trans_limit if Account.current.workflow_orchestration?
        populate_esign_trans_limit
        prod_account_flags = production_account_flags(args[:prod_account_id])
        prod_account_support_v2 = Thread.current[:account_clone] ? (args[:parent_account_support_v2_enabled].to_bool rescue false) : prod_account_flags[:support_v2]
        handle_support_v2(prod_account_support_v2)
        create_workflow_schedules(account)
        handle_portal_designer(prod_account_flags)
        handle_api_v1_restricted_keys(account)
        handle_api_lookup_config(@import_mapper_info, args[:diff_hash]) if Thread.current[:account_clone]
        handle_circular_dependency(@import_mapper_info, args[:diff_hash]) if Thread.current[:account_clone]
        migrate_bo_identity_data(@import_mapper_info, args[:diff_hash]) if Thread.current[:account_clone]
        copy_catalog_icon_to_s3(Account.current) if Account.current.catalog_item_icon_sb?
        migrate_catalog_additional_item(@import_mapper_info, args[:diff_hash])
        copy_document_attachment_to_s3(Account.current)
      else
        freshid_v1_migration({prod_account_id: account.id, sandbox_sync: true, user_ids: args[:User]&.values})
        freshid_v2_migration(args,sandbox_sync: true)
        reindex_account(args,sync_data)
        handle_circular_dependency(args, sync_data)
        handle_api_lookup_config(@import_mapper_info, sync_data)
        migrate_bo_identity_data(args, sync_data)
        handle_api_v1_restricted_keys(account)
        migrate_catalog_additional_item(args, sync_data)
        Workspace.current&.clear_ticket_fields_from_cache
        # Needs to be removed when workload management is onboarded in sandbox - FS-98583
        GlobalSidekiqWorker.enqueue(Workload::SandboxSyncWorker, { sync_acc_id: Account.current.id })
      end
      enable_ocm_flags_for_cloned_accounts
    end

    def get_prod_account_self_serv_details(account_id)
      prod_details = {}
      current_account = Account.current
      Sharding.select_shard_of(account_id) do
        prod_account = Account.fetch_by_id(account_id).make_current
        prod_details[:freshid_v2_sso_migration_enabled] = prod_account.freshid_v2_sso_migration?
        prod_details[:organisation_domain] = prod_account.organisation.domain if prod_details[:freshid_v2_sso_migration_enabled]
        Account.reset_current
      end
      current_account.make_current
      prod_details
    end

    private

    def handle_api_lookup_config(import_mapper_info, sync_data)
      return unless sync_data[:"config/config"].present?
      model_data = sync_data[:"config/config"]
      model_data.each do |operation, data|
        next if operation.eql?(OPERATION_DELETED)
        data.each do |_key, value|
          next unless value.key?(:config)
          cred_data = value[:config]
          if operation.eql?(OPERATION_ADDED)
            transform_api_lookup_config(import_mapper_info, cred_data)
          elsif operation.eql?(OPERATION_MODIFIED) && cred_data.is_a?(Array)
            transform_api_lookup_config(import_mapper_info, cred_data.last)
          end
        end
      end
    end

    def transform_api_lookup_config(import_mapper_info, cred_data)
      if Account.current.api_requested_for_lookup? && cred_data.dig('requested_for', 'api_config').present?
        update_credential_id(import_mapper_info, cred_data)
      elsif cred_data.dig('requested_for', 'conditions').present?
        transform_requested_for_conditions(import_mapper_info, cred_data)
      end
    end

    def update_credential_id(import_mapper_info, cred_hash)
      old_id = cred_hash.dig('requested_for', 'api_config', 'credential_id')
      cred_name = Account.current.itil_credentials.find_by(id: old_id)&.name if old_id.present? && !old_id.eql?(Itil::CredentialsConstants::INLINE_CREDENTIAL)
      new_id = import_mapper_info.dig(ITIL_CREDENTIAL_MODEL.to_sym, old_id.to_i)
      return if old_id.nil? || old_id.eql?(Itil::CredentialsConstants::INLINE_CREDENTIAL)
      config = ::Config.requested_for&.config
      req_for_api_config = config.dig('requested_for', 'api_config', 'credential_id').present?
      return unless req_for_api_config
      config['requested_for']['api_config']['credential_id'] = new_id.to_s if new_id.present?
      config['requested_for']['api_config']['credential_display_name'] = cred_name if cred_name.present?
      ::Config.requested_for = config
    end

    def transform_requested_for_conditions(import_mapper_info, cred_hash)
      conditions = JSON.parse(cred_hash.dig('requested_for', 'conditions'))
      return unless conditions.present?
      conditions.each do |cond|
        old_id = cond['value']
        model_name = WORKFLOW_COLUMN_MOD_MAP[cond['name'].to_sym] # cond['name'] can be location_id or department_id
        next unless old_id.present? || import_mapper_info.dig(model_name, old_id.to_i).present?
        cond['value'] = import_mapper_info.dig(model_name, old_id.to_i)
      end
      config = ::Config.requested_for&.config
      config['requested_for']['conditions'] = conditions.to_json
      ::Config.requested_for = config
    end

    def populate_workflow_trans_limit
      metering_method(:orchestration, :update_trans_count, :total_transaction, 0 , -1)
      metering_method(:orchestration, :update_trans_count, :used_transaction_count, 0 , 0)
    end

    def populate_esign_trans_limit
      plan_name = Account.current.plan_name.to_s.camelcase.to_sym
      plan_name = :sandbox unless Thread.current[:account_clone]
      free_transaction = E_SIGNATURE_FREE_UNIT[plan_name]
      metering_method(:e_signature, :update_trans_count, :total_transaction, free_transaction , 0)
      metering_method(:e_signature, :update_trans_count, :e_signature_used_transaction_count, 0 , 0)
    end

    def post_data_migration_local_workspace(args)
      Workspace.current.populate_workspace_primary_email if Workspace.current.email_configs.blank?
      seed_local_workspace_fixture
      populate_new_field_mappings(args[:workspace_id]) if !args[:ws_available_in_sb]
      copy_catalog_icon_to_s3 if Account.current.catalog_item_icon_sb?
      copy_document_attachment_to_s3
      Account.current.clear_workspaces_from_cache
      Account.current.clear_ws_logo_from_cache
      clear_field_caches
      workspace = Account.current.workspaces.find_by(display_id: args[:workspace_id])
      clear_users_cache(workspace)
      sync_ws_data_to_central(workspace)
      post_data_to_search_V2
    end

    def post_data_to_search_V2
      Rails.logger.info "Following data are posted to search v2 post sandbox creation:"
      ASSOCIATIONS_UPDATE_INDEX_LIST.each do |association|
        association_module = ActiveRecord::Base.const_get(association)
        association_module.find_in_batches(:batch_size => 300) do |items|
          Rails.logger.info "table association : #{association}"
          items.each do |item|
            Rails.logger.info item.inspect
            unless association.eql?(WORKFLOW_MODEL)
              item.send_to_esv2_and_central
            else
              wf_main_event = item.main_event
              wf_main_event.workflow_activate_dependencies unless wf_main_event.nil?
              push_data_to_central(item, 'workflow_create')
            end
          end
        end
      end
    end

    def push_data_to_central(item, payload)
      options = { payload_type: payload }
      payload = item.collect_properties_v2(options)
      payload[:event_uuid] = item.event_uuid || item.generate_event_id
      payload = { params: payload, version: 2 }
      FreshPipeReSync.new.perform(payload)
    end

    def sync_ws_data_to_central(workspace = nil)
      if workspace.present?
        push_data_to_central(workspace, 'workspace_create')
      else
        Account.current.workspaces.where.not(state: Workspace::WORKSPACE_STATE[:archived]).each do |ws|
          push_data_to_central(ws, 'workspace_create')
        end
      end
    end

    def enable_ubx(account)
      account.subscription.send("push_to_ubx")
    end

    def reindex_account(import_mapper_info,sync_data)
      Rails.logger.info "Following data are posted to search v2 post sync:"
      Rails.logger.info "Going to Reindex Prod Account for following sync data - #{sync_data.inspect}"
      Rails.logger.info "The Import Mapper Info is - #{import_mapper_info.inspect}"
      sync_data.each do |table_association,diff|
        model_name = table_association.to_s.classify
        next unless ASSOCIATIONS_UPDATE_INDEX_LIST.include?(model_name)
        Rails.logger.info "table association : #{model_name}"
         diff.each do |operation,data|
          next if operation.eql?(OPERATION_DELETED) || operation.eql?(OPERATION_SYNC_ERROR)
          data.keys.each do |file_name|
            id = get_id_from_file(file_name.to_s)
            if operation.eql?(OPERATION_ADDED) 
              new_id = import_mapper_info[model_name.to_sym][id] if import_mapper_info[model_name.to_sym].present?
              Rails.logger.info "New ID using mapper is #{new_id} for the old id #{id}"
              id = new_id if new_id.present?
            end
            model_data = model_name.constantize.find_by(id: id)
            Rails.logger.info "The data fetched from DB - #{model_data.inspect}"
            unless model_name.eql?(WORKFLOW_MODEL)
              model_data.send_to_esv2_and_central if model_data.present?
            else
              wf_main_event = model_data&.main_event
              Rails.logger.info "The ES update for workflow event - #{wf_main_event.inspect}"
              wf_main_event.workflow_activate_dependencies unless wf_main_event.nil?
            end
          end
         end
      end
    end

    # rubocop:disable Metrics/AbcSize
    # rubocop:disable Metrics/CyclomaticComplexity
    # rubocop:disable Metrics/PerceivedComplexity
    # rubocop:disable Rails/FindBy
    def handle_circular_dependency(import_mapper_info, sync_data)
      Rails.logger.info 'Circular dependency starts here:'
      CIRCULAR_DEPENDENCY.each do |model, dependency|
        model_data = sync_data[model.underscore.to_sym]
        next unless model_data.present?
        model_data.each do |operation, data|
          next if operation.eql?(OPERATION_DELETED) || operation.eql?(OPERATION_SYNC_ERROR)
          data.each do |key, values|
            id = get_id_from_file(key.to_s)
            id = import_mapper_info[model.to_sym][id] if import_mapper_info[model.to_sym].present? && import_mapper_info[model.to_sym][id].present?
            modified = false
            new_id_map = {}
            dependency.keys.each do |dep_col|
              dep_model = dependency[dep_col].to_sym
              next unless values[dep_col].present?
              import_mapper_info[dep_model].each { |key, value| import_mapper_info[dep_model].delete(key) if value.blank? }
              old_id = operation.eql?(OPERATION_ADDED) ? values[dep_col].to_i : values[dep_col][1]
              new_id = import_mapper_info[dep_model][old_id] if import_mapper_info[dep_model].present?
              next unless new_id.present?
              modified = true
              new_id_map[dep_col] = new_id
            end
            record = model.constantize.where(account_id: Account.current.id, id: id).first if modified
            record.update(new_id_map) if record.present?
          end
        end
      end
    end
    # rubocop:enable Metrics/AbcSize
    # rubocop:disable Metrics/CyclomaticComplexity
    # rubocop:disable Metrics/PerceivedComplexity
    # rubocop:disable Rails/FindBy

    def production_account_flags(prod_account_id)
      Sharding.select_shard_of(prod_account_id) do
        prod_account = Account.fetch_by_id(prod_account_id)
        return {
          support_v2: prod_account.support_v2?,
          portal_designer: prod_account.portal_designer?
        }
      end
    rescue
      {}
    end

    def handle_support_v2(prod_account_support_v2)
      prod_account_support_v2 ? Account.current.enable_support_v2 : Account.current.disable_support_v2
    end

    def create_workflow_schedules(account)
      account.workflows.all_scheduled_workflows.each do |workflow|
        main_event = workflow.main_event
        next unless main_event.present? && workflow.active?
        result = main_event.add_kairos_schedule
        Rails.logger.info("create_workflow_schedule_result_#{account.id}_#{workflow.id}: #{result}")
      end
    end
    def handle_portal_designer(prod_account_flags)
      return unless prod_account_flags[:support_v2]
      prod_account_flags[:portal_designer] ? Account.current.enable_portal_designer! && Account.current.enable_portal_designer_for_main_portal : Account.current.clear_portal_designer!
    end

    def handle_api_v1_restricted_keys(account)
      wf_redis_key = Redis::RedisKeys::API_V1_WF_IDS % { account_id: account.id }
      new_wf_ids = account.all_workflows.where("additional_config LIKE ? ", "%has_v1_api%").limit(20).ids
      new_wf_ids.empty? ? BaseRedis.remove_key(wf_redis_key) : BaseRedis.sadd(wf_redis_key, new_wf_ids)
    end

  def seed_workspace_fixture(current_user_email)
    Account.current.clear_workspaces_from_cache
    Account.current.users.find_by(email: current_user_email).make_current
    SeedFu::PopulateSeed.populate(Itil::FeatureConstants::ALL_FIXTURES_PATHS, Workspace::SANDBOX_MAIN_FIXTURES)
    Account.current.workspaces_from_cache.each do |workspace|
      next if workspace.global_workspace?
      workspace.make_current
      workspace.populate_workspace_primary_email
      Current.workspace_creation_seeding = { workspace_id: workspace.display_id, workspace_name: workspace.name, template_type: Workspace::TEMPLATE_TYPE_BY_ID[workspace.template_type], primary: workspace.primary?, state: workspace.state}
      SeedFu::PopulateSeed.populate(Workspace::WORKSPACE_SANDBOX_FIXTURE_PATH, Workspace::WORKSPACE_SANDBOX_FIXTURES)
    end
  end

  def seed_local_workspace_fixture
    begin
      workspace = Workspace.current
      Current.workspace_creation_seeding = { workspace_id: workspace.display_id, workspace_name: workspace.name, template_type: Workspace::TEMPLATE_TYPE_BY_ID[workspace.template_type], primary: workspace.primary?, state: workspace.state}
      SeedFu::PopulateSeed.populate(Workspace::WORKSPACE_SANDBOX_FIXTURE_PATH, Workspace::WORKSPACE_SANDBOX_FIXTURES)
    rescue => e
      Rails.logger.info "local workspace fixture seeding failed:: #{e.message}"
    end
  end

  def copy_catalog_icon_to_s3(workspace = Workspace.current)
    workspace.catalog_items.each do |catalog_item|
      catalog_item.icon&.copy_attachment_to_s3_sandbox
    end
  end

  def parent_attachment_path
    current_account = Account.current
    Sharding.select_shard_of(Thread.current[:clone_source_acc_id]) do
      @attachment_path = {}
      Account.fetch_by_id(Thread.current[:clone_source_acc_id]).make_current
      document_ids = @import_mapper_info[:DocumentTemplate].keys
      parent_attachment = Account.current.itil_attachments.where(attachable_id: document_ids)
      parent_attachment.each do |attachment|
        @attachment_path[attachment.attachable_id] = { attachment.content_types[0] => attachment.content.path }
      end
    end
    current_account.make_current
  end

  def copy_document_attachment_to_s3(workspace = Workspace.current)
    parent_attachment_path if Thread.current[:account_clone]
    workspace.document_templates.each do |document_template|
      document_id = @import_mapper_info[:DocumentTemplate].key(document_template.id) if Thread.current[:account_clone]
      source_path = Thread.current[:account_clone] ? @attachment_path[document_id] : nil
      document_template.attachment&.copy_attachment_to_s3_sandbox(source_path)
    end
  end

    def enable_ocm_flags_for_cloned_accounts
      Rails.logger.info("Post Migration Activity - Enabling OCM flags for new accounts #{Account.current.id}")
      %w[inc_notification_data_migration denormalized_flow_execution].each do |flag_name|
        redis_key = Itil::RedisKeys::ONCALL_DATA_MIGRATION_FLAG % { flag_name: flag_name }
        next unless BaseRedis.key_exists?(redis_key)

        FeatureManagement::Api::AccountFeatures.override_feature(
          account_id: Account.current.id,
          feature_name: flag_name,
          enabled: true
        )
      end
    rescue Exception => e
      Rails.logger.error("Failed to enable oncall scheduling feature flags: #{e.message}")
    end
end
