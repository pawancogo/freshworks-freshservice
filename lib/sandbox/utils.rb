module Sandbox::Utils
  include Sandbox::Constants
  include Sandbox::WfCopyableListsHelper

  FIELD_TYPES_HASH = {
    'Helpdesk::TicketField' => 'Helpdesk::TicketFieldWsMapping',
    'Itil::CustomFormField' => 'Itil::CustomFormFieldWsMapping'
  }
  PER_PAGE_COUNT = 50

  SERVICE_ASSET_MAP = {
    single: 1,
    multiple: 2
  }

  def create_sandbox_job(master_account_id, sandbox_account_id, job_type, workspace_id = nil)
    sandbox_job = SandboxJob.new({
       job_type: job_type,
       status: SandboxJob::STATUSES[:in_progress],
       sandbox_account_id: sandbox_account_id
     })
    sandbox_job.account_id = master_account_id
    sandbox_job.workspace_id = workspace_id
    sandbox_job.additional_data[:progress] = 0 if SandboxJob::JOB_TYPES_BY_TOKEN[job_type].in?(SandboxJob::JOBS_WITH_PROGRESS)
    sandbox_job.save!
    sandbox_job
  end

  def search_sandbox_job(prod_account_id, sandbox_account_id, job_type, status, workspace_id = nil)
    if workspace_id.present? && sandbox_account_id.present?
      SandboxJob.where(job_type: job_type, sandbox_account_id: sandbox_account_id, status: status, account_id: prod_account_id, workspace_id: workspace_id )
    elsif workspace_id.present?
      SandboxJob.where(job_type: job_type, status: status, account_id: prod_account_id, workspace_id: workspace_id )
    elsif sandbox_account_id.present?
      SandboxJob.where(job_type: job_type, sandbox_account_id: sandbox_account_id, status: status, account_id: prod_account_id )
    else
      SandboxJob.where(job_type: job_type, status: status, account_id: prod_account_id )
    end
  end

  def create_filter(object)
    object.class.method_defined?(:sandbox_create_filter_columns) ? object.sandbox_create_filter_columns : []
  end

  def get_branch(account_id)
    Thread.current[:account_clone].present? ? "account_clone_#{account_id}" : "sandbox_#{account_id}"
  end

  def get_backup_branch(account_id)
    "sandbox_#{account_id}_#{Time.now.to_i}"
  end

  def clear_field_caches
    Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: 'Helpdesk::TicketField', workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    [:problem, :change, :release].each do |mod|
      Cache::Memcache::Workspace.clear_field_caches(account_id: Account.current.id, entity: "Itil::#{mod.capitalize}Field", workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID)
    end
  end

  def populate_new_field_mappings(workspace_id)
    FIELD_TYPES_HASH.each do |field_model, mapping_model|
      mapper_args = {
        module_name: field_model,
        mapper_key: 'added',
        workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
      }
      field_ids = execute_on_sandbox_mapper(:find_arr_list, mapper_args).collect(&:sb_record_id)
      field_model.constantize.where(id: field_ids, account_id: Account.current.id).each do |field|
        next if field.field_type.eql?('default_workspace')
        mapping_model.constantize.create(position: field.position, field_id: field.id, workspace_id: workspace_id)
      end
    end
  end

  # This method will be limiting number of records during copy.
  # This method name has to be copyable_<model_name>_list
  def copyable_user_list
    wf_copyable_meta
    Sharding.run_on_replica do
      all_agents_users
      agentgroups_users
      agent_group_approval_users
      departments_users
      contact_fields_users
      sla_and_ola_policies_users_and_assets
      business_cal_users
    end
    @copyable_lists[:users_list].uniq!
    @copyable_lists[:users_list].flatten!
    @copyable_lists[:users_list].compact!
    @copyable_lists[:users_list]
  end

  def exclude_mismatching_users(prod_user_ids)
    prod_acc_id = Account.current.is_sandbox? ? Account.current.prod_account_id : Account.current.id
    sb_acc_id = Account.current.is_sandbox? ? Account.current.id : Account.current.sandbox_account_id
    prod_users = fetch_user_email_hash(prod_acc_id)
    sb_users = fetch_user_email_hash(sb_acc_id)
    mismatching_ids = []
    populate_import_mapper
    prod_users.each do |prod_email, prod_id|
      sb_id = sb_users[prod_email]
      next if sb_id.blank?
      sb_id = @import_mapper_info[:User][sb_id] if @import_mapper_info[:User][sb_id].present?
      mismatching_ids << prod_id if prod_id != sb_id
    end
    clear_import_mapper
    prod_user_ids - mismatching_ids
  end

  def fetch_user_email_hash(account_id)
    user_hash = {}
    current_account = Account.current
    begin
      Sharding.select_shard_of(account_id) do
        account = Account.fetch_by_id(account_id).make_current
        ActsAsTenant.current_tenant = account
        users = account.users.pluck(:email, :id)
        user_hash = users.to_h
      end
    ensure
      current_account.make_current
      ActsAsTenant.current_tenant = current_account
    end
    user_hash
  end

  def copyable_workspaceprivilege_list
    @copyable_lists ||= {}
    WorkspacePrivilege.where(account_id: Account.current.id, user_id: @copyable_lists[:users_list]).ids
  end

  def copyable_requestergroup_list
    wf_copyable_meta
    lookup_field_cond_meta
    catalog_item_meta
    @copyable_lists[:req_group_list]
  end

  def copyable_feature_list
    Features::Feature.where("account_id = ? AND type not in (?)", Account.current.id, Sandbox::Constants::FEATURES_TO_SKIP).pluck(:id)
  end

  def copyable_configitem_list
    return [] unless Account.current.sandbox_assets?

    wf_copyable_meta
    sla_and_ola_policies_users_and_assets
    business_cal_users
    context = (!Thread.current[:account_clone]) ? Workspace.current : Account.current
    context.config_items.where(id: @copyable_lists[:asset_list]).ids
  end

  def copyable_im_asset_list # TODO: update this to above method, after verifying this flag sandbox_assets
    wf_copyable_meta
    sla_and_ola_policies_users_and_assets
    business_cal_users
    Workspace.current.config_items.where(id: @copyable_lists[:asset_list])
  end

  def copyable_im_service_asset_list
    service_asset_ids = monitoring_tool_referred_asset_ids
    Account.current.config_items.where(id: service_asset_ids)
  end

  def monitoring_tool_referred_asset_ids
    service_asset_ids = []
    return service_asset_ids unless Workspace.current.non_global_it_like_template?

    page_no = 1
    loop do
      response = fetch_integration_data(page_no)
      return service_asset_ids if response.blank? || response['integrations'].blank?

      extract_asset_ids(response, service_asset_ids)
      break if response['integrations'].count < PER_PAGE_COUNT

      page_no = response.dig('meta', 'next')
      break unless page_no
    end

    service_asset_ids.uniq
  end

  def fetch_integration_data(page_no)
    response = Ams::ProxyService.new(
      { workspace_id: Workspace.current.display_id, page: page_no, per_page: PER_PAGE_COUNT },
      Ams::Constants::ENDPOINTS[:integration],
      :GET
    ).perform
    JSON.parse(response.body)
  rescue StandardError => e
    Rails.logger.error("Error fetching/parsing referred asset ids: #{e.message}")
    {}
  end

  def extract_asset_ids(response, service_asset_ids)
    response['integrations'].each do |integration|
      asset_id = integration.dig('asset_mapping_settings', 'asset_ref_id')
      if asset_id.present?
        service_asset_ids << asset_id if integration.dig('asset_mapping_settings', 'type') == SERVICE_ASSET_MAP[:single]
      elsif integration.dig('asset_mapping_settings', 'type') == SERVICE_ASSET_MAP[:multiple]
        extract_multiple_asset_ids(integration['id'], service_asset_ids)
      end
    end
  end

  def fetch_asset_mappings(page_no, integration_id)
    response = Ams::ProxyService.new(
      { workspace_id: Workspace.current.display_id, page: page_no, per_page: PER_PAGE_COUNT },
      Ams::Constants::ENDPOINTS[:integration_asset_mapping] % { id: integration_id },
      :GET
    ).perform
    JSON.parse(response.body)
  rescue StandardError => e
    Rails.logger.error("Error fetching/parsing referred multiple asset ids: #{e.message}")
    {}
  end

  def extract_multiple_asset_ids(integration_id, service_asset_ids)
    page_no = 1
    loop do
      response = fetch_asset_mappings(page_no, integration_id)
      Rails.logger.info("Response for asset mappings: #{response}")
      return service_asset_ids if response.blank? || response['asset_mappings'].blank?

      response['asset_mappings'].each do |mapping|
        service_asset_ids << mapping['asset_ref_id']
      end

      Rails.logger.info("Total asset mappings ids: #{service_asset_ids}")

      break if response['asset_mappings'].count < PER_PAGE_COUNT

      page_no = response.dig('meta', 'next')
      break unless page_no
    end
  end

  def copyable_documenttemplate_list(sb_acc_available)
    if sb_acc_available
      Workspace.current.catalog_items.where.not(template_id: nil).map(&:template_id).uniq
    else
      Account.current.catalog_items.where.not(template_id: nil).map(&:template_id).uniq
    end
  end

  def copyable_ticketsource_list
    Account.current.ticket_sources.ids
  end

  # Add config type to be copied to sandbox
  def copyable_config_list
    config_list = [::Config::TYPES[:closure_rules_ticket], ::Config::TYPES[:closure_rules_problem], ::Config::TYPES[:requested_for], ::Config::TYPES[:collaboration], ::Config::TYPES[:freddy], ::Config::TYPES[:sla_policy]]
    Account.current.configs.where(config_type: config_list).ids
  end

  def filter_base_column_name(column_name)
    column_name.gsub(/\d+/, '') if column_name.present?
  end

  def copyable_itil_department_user_list
    current_account = Account.current
    department_head_ids = current_account.departments.where.not(head_id: nil).pluck(:head_id)
    current_account.department_users.where("user_id in (?)",department_head_ids).pluck(:id)
  end

  def copyable_tag_list
    wf_copyable_meta
    tag_values = @copyable_lists[:tags_list]
    Sharding.run_on_replica do
      Account.current.tags.where(name: tag_values).ids
    end
  end

  def copyable_businessrule_list
    Account.current.business_rules.where(module_type: BusinessRules::Constants::MODULE_TYPE.values_at(:ticket, :change, :service_request)).ids
  end

  def copyable_wfbase_list
    # since software/cmdb_application/cmdb_application_users module is not supported in sandbox, so we are not copying its wf as well.
    Account.current.all_workflows.where.not(module_id: Workflow::WF_MODULES_LIST['applicationuser']).ids
  end

  def get_folder_name(full_path)
    folders = full_path.split('/')
    folders.pop
    folders.join('/')
  end

  def get_file_name_with_extn(file_id)
    "#{file_id}.txt"
  end

  def get_id_from_file(file_name, model = nil)
    file = File.basename(file_name).gsub(".txt", '')
    return file if model and PK_LESS_MODEL_CONFIG[model.to_sym]
    file.split("_").last.to_i
  end

  def get_parent_id_from_file(file_name)
    file = File.basename(file_name).gsub(".txt", '')
    file.split("_").first.to_i
  end

  def get_associated_vendor_ids(diff)
    vendor_ids = []
    diff[ITIL_PRODUCT_VENDOR_SYMBOL].each do |_operation, details|
      details.each do |_fn, data|
        vendor_ids << data[:vendor_id]
      end
    end
    vendor_ids
  end

  def get_itil_status_name
    Itil::Status.itil_status_names_as_hash_from_cache(Account.current, "change".freeze)
  end

  def get_additional_item_data(catalog_additional_item_pk, attribute)
    Account.current.catalog_additional_item_mappings.find_by(id: catalog_additional_item_pk)&.send(attribute)
  end

  def get_catalog_item_display_id(catalog_item_id)
    Account.current.catalog_items.find_by(id: catalog_item_id)&.display_id
  end

  def get_parent_folder(full_path)
    folders = full_path.split('/')
    folders.pop
    folders.join('/')
  end

  def get_callback_hash(data, model)
    details = data[model]
    return nil unless details.present?
    file_id, detail = details.first
    id = file_id.to_i
    operation, model_info = detail.first
    return id, operation, model_info
  end

  def get_callback_array(data, model)
    details = data[model]
    return [] unless details.present?
    cb_array = []
    details.each_value do |val|
      cb_array.concat(val.values)
    end
    cb_array
  end

  def sb_util_prod_acc_id
    ::Config.sandbox_config.config[:prod][:id]
  end

  def flag_enabled?(flag_name)
    account = Account.current
    return account.safe_send(flag_name) if account.is_prod?
    is_enabled = false
    prod_account_id = account.prod_account_id
    Sharding.select_shard_of(prod_account_id) do
      prod_account = Account.fetch_by_id(prod_account_id).make_current
      is_enabled = prod_account.safe_send(flag_name)
    end
    account.make_current
    ActsAsTenant.current_tenant = account
    is_enabled
  end

  def get_requesters_from_sandbox
    wf_user_ids = copyable_user_list
    account = Account.current
    sandbox_account_id = account.sandbox_account_id
    return if sandbox_account_id.nil?
    sb_email_list = []
    Sharding.select_sandbox_shard do
      sandbox_account = Account.fetch_by_id(sandbox_account_id).make_current
      sb_email_list = sandbox_account.all_contacts.pluck(:email)
    end
    account.make_current
    prod_user_ids_of_req_in_sb = account.contacts.where(email: sb_email_list).ids if sb_email_list.present?
    if prod_user_ids_of_req_in_sb.present?
      wf_user_ids << prod_user_ids_of_req_in_sb
      wf_user_ids.flatten!.uniq!
    end
    wf_user_ids
  end

  # Config model and FDPasswordPolicy::ActsAsAuthentic::PasswordExpiryStatus::Config clash and when we do
  # ActiveRecord::Base.const_get("Config::Config") (defined so in TABLE_ORDER, TABLE_DEPENDENCY and CLONE_DEPENDENCY)
  # it fails in ruby 2.6. We cannot update it now to ActiveRecord::Base.const_get("::Config") as it will affect existing
  # sandbox using customers, hence below fix to get constant it resolves to and then do another root level constant load
  # for the required class. For future, we need to use both "Config::Config" and "::Config" and use a date check
  # to load the right one for old and new sandbox customers, changing the logic of writing sandbox, maintain the setting
  # 6 months and the deprecate "Config::Config" usage after all old sandboxes are purged. Need to create a task for this.

  def get_model_class(model_class_name)
    model_class_name = CMDB_FIELD_DATA_MODEL_MAPPING[model_class_name] if CMDB_FIELD_DATA_MODEL_MAPPING.key?(model_class_name)
    ActiveRecord::Base.const_get(model_class_name) rescue model_class_name.constantize.const_get(model_class_name.demodulize)
  end

  def catalog_item_meta
   ids = Catalog::GroupVisibility.where("group_type = #{Catalog::GroupVisibility::GROUP_TYPE[:requester_group]}").pluck(:group_id)
   @copyable_lists[:req_group_list].concat(ids) if ids.present?
  end

  def lookup_mapper_data(condition_data)
    mapper_hash_data = {}
    if Account.current.ticket_custom_lookup? && condition_data[:data_source].starts_with?('bo_')
      sb_bo_id = condition_data[:data_source].split('_').last.to_i
      condition_data[:data_source] = "bo_#{@import_mapper_info[BUSINESS_OBJECT_MODEL_SYM][sb_bo_id]}" if @import_mapper_info.dig(BUSINESS_OBJECT_MODEL_SYM, sb_bo_id).present?
      mapper_hash_data = @bo_record_display_id_mapper[sb_bo_id]
    elsif LOOKUP_FIELD_MAP.key?(condition_data[:data_source].to_sym)
      mod_type = LOOKUP_FIELD_MAP[condition_data[:data_source].to_sym]
      mapper_hash_data = @import_mapper_info[mod_type.to_sym]
    end
    mapper_hash_data || {}
  end

  def nq_sandbox_destroy(account, expiry_date, additional_args = {})
    account.workspaces.each do |workspace|
      nq_workspace_sandbox_destroy(account, workspace, expiry_date, additional_args)
    end
  end

  def nq_workspace_sandbox_destroy(account, workspace, expiry_date, additional_args = {})
    prod_account_id = account.id
    sandbox_account_id = account.sandbox_account_id
    workspace_id = workspace.display_id
    kairos_jb_id = "#{prod_account_id}_#{workspace_id}"
    return unless account.ws_sandbox?(workspace)
    args = {method: "enque_job".freeze, id: kairos_jb_id, scheduled_time: expiry_date, partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: prod_account_id, sandbox_account_id: sandbox_account_id, workspace_id: workspace_id, to_invoke: 'sandbox_destroy'}}
    args[:webhook_params].merge!(additional_args)
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
  end

  def dq_sandbox_destroy(account)
    account.workspaces.each do |workspace|
      dq_workspace_sandbox_destroy(account, workspace)
    end
  end

  def dq_workspace_sandbox_destroy(account, workspace)
    return unless account.ws_sandbox?(workspace)
    prod_account_id = account.id
    workspace_display_id = workspace.display_id
    args = {method: "deque_job".freeze, id: "#{prod_account_id}_#{workspace_display_id}", partition: KairosWrapper::LOW_RPM, webhook_params: { account_id: prod_account_id, sandbox_account_id: account.sandbox_account_id, workspace_id: workspace_display_id, to_invoke: 'sandbox_destroy'}}
    SidekiqWorker.enqueue(Scheduler::KairosScheduler, args)
  end

  def sb_v2_modified?(operation_type)
    Account.current.v2_prod? && operation_type.eql?(OPERATION_CONFLICT)
  end

  def new_choice_display_id_logic?
    Account.current.sandbox_v3? && (Account.current.has_sandbox? || Account.current.is_sandbox?)
  end

  def prod_addons
    return parent_account_addon if Account.current.cloned_account?
    prod_acc_id = Account.current.fetch_prod_account_id
    @prod_addons ||= begin
      acc = Account.current
      prod_addons = nil
      begin
        Sharding.select_shard_of(prod_acc_id) do
          Account.fetch_by_id(prod_acc_id).make_current
          ActsAsTenant.current_tenant = Account.current
          prod_addons = Account.current.addons_from_cache
        end
      ensure
        acc.make_current
        ActsAsTenant.current_tenant = Account.current
      end
      prod_addons
    end
  end

  # this is used for new sandbox to fetch addon for parent account
  # this is temp code will remove once rever feature sync is handled
  def parent_account_addon
    return {} if Account.current.current_instance.blank?
    prod_acc_id = Account.current.current_instance.parent_account_id
    @parent_acc_addon ||= begin
      acc = Account.current
      parent_acc_addon = nil
      begin
        Sharding.select_shard_of(prod_acc_id) do
          Account.fetch_by_id(prod_acc_id).make_current
          ActsAsTenant.current_tenant = Account.current
          parent_acc_addon = Account.current.addons_from_cache
        end
      ensure
        Sharding.select_shard_of(acc.id) do
          acc.make_current
          ActsAsTenant.current_tenant = Account.current
        end
      end
      parent_acc_addon
    end
  end

  def mod_class_name(mod)
    return CMDB_CI_LEVEL0_FIELD_MODEL if mod.eql?(:"cmdb/ci_level_0_field")
    return CMDB_CI_LEVEL1_FIELD_MODEL if mod.eql?(:"cmdb/ci_level_1_field")
    return CMDB_CI_LEVEL2_FIELD_MODEL if mod.eql?(:"cmdb/ci_level_2_field")
    return CMDB_CI_LEVEL3_FIELD_MODEL if mod.eql?(:"cmdb/ci_level_3_field")
    return CMDB_CI_LEVEL4_FIELD_MODEL if mod.eql?(:"cmdb/ci_level_4_field")
    mod.to_s.camelize
  end
end
