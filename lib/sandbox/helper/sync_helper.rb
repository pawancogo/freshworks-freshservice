# frozen_string_literal: true
module Sandbox::Helper::SyncHelper
  include Sandbox::Handler::ImportHandler
  include Sandbox::Constants
  include Sandbox::Formserv::SyncHandler
  include Sandbox::Lego::SyncHandler
  include Sandbox::Handler::Transformer
  include Sandbox::Handler::ValidationHandler
  include Sandbox::TableInfo
  include Sandbox::Helper::CmdbHelper
  include Itil::BusinessObject::LegoUtil
  include Sandbox::Helper::TicketFieldsHelper
  include Sandbox::SandboxMapperHelper
  include Sandbox::SandboxMapperUtil

  def self.dependency_keys(dependencies, model_name)
    return dependencies.keys unless Sandbox::ModelConstants::SUPER_PARENT_DEPENDENCIES.key?(model_name)
    dependencies.collect { |model, dep| dep.is_a?(Array) ? dep.last.keys.unshift(model) : model }.flatten
  end

  TABLE_SYNC_ORDER = TABLE_ORDER.collect { |k, v| (v.nil? ? k.underscore.to_sym : [k.underscore.to_sym] << (dependency_keys(v, k).map { |x| x.underscore.to_sym })) }.flatten

  def get_parent_module(mod)
     return mod if TABLE_ORDER.keys.include?(mod)
     @child_parent_hash ||= build_parent_hash
     return @child_parent_hash[mod] if @child_parent_hash[mod]
     NEST_MOD_PARENT_CLASS_FOR_TRANSACTION[mod]
  end

  def remove_given_keys_in_hash(hash,key_list)
    hash.reject! {|k| key_list.include?(k) }
  end

  def reinitiate_sync(branch_diff = nil)
    tr_hash = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
    transaction_hash = YAML.load(read_diff_from_s3(@sandbox_job.account_id, @sandbox_job.sandbox_account_id, 'sync_hash', true))
    transaction_hash = tr_hash.merge!(transaction_hash)
    failed_module,failed_pk = @sandbox_job.additional_data[:sync_failed_at].first

    # There should be failed_module,failed_pk data if the initial sync got failed, there is also
    # possibility of failure before sync starts. In that case we have to set explicitly some dummy
    # additional_data[:sync_failed] if the resync has to be started.

    raise "No Failed module found at additional_data" if failed_module.nil? or failed_pk.nil?

    # list of modules alreay imported.

    failed_module_index = TABLE_ORDER.keys.index(failed_module)
    raise "Resync could not be initiated as it could not find failed module" if failed_module_index.nil?

    if(failed_module_index != 0)
       modules_imported = TABLE_ORDER.keys.slice(0..failed_module_index-1)
       remove_given_keys_in_hash(transaction_hash,modules_imported)
    end
    # list of objects already imported
    failed_pk_index = transaction_hash[failed_module].keys.index(failed_pk)

    raise "Resync could not be initiated as it could not find given failed pk" if failed_pk_index.nil?

    if failed_pk_index != 0
      pks_imported_list = transaction_hash[failed_module].keys.slice(0..failed_pk_index-1)
      remove_given_keys_in_hash(transaction_hash[failed_module],pks_imported_list)
    end
    if OBJECT_RECORDS_MODEL.eql?(failed_module)
      child_sync_failed_at = @sandbox_job.additional_data[:child_sync_failed_at]
      if child_sync_failed_at
        failed_child_mod = child_sync_failed_at.keys.first
        failed_child_record_id = child_sync_failed_at[failed_child_mod]
        failed_child_record_index = transaction_hash[failed_module][failed_pk][failed_child_mod].keys.index(failed_child_record_id)
        raise "Resync could not be initiated as it could not find given failed child record" if failed_child_record_index.nil?

        if failed_child_record_index != 0
          child_pks_imported_list = transaction_hash[failed_module][failed_pk][failed_module].keys.slice(0..failed_child_record_index - 1)
          remove_given_keys_in_hash(transaction_hash[failed_module][failed_pk][failed_module], child_pks_imported_list)
        end
      end
    end
    perform_sync_validation(branch_diff.deep_dup) if branch_diff.present?
    initiate_sync(transaction_hash)
  end

  def import_diff(branch_diff, retry_sync)
    return reinitiate_sync(branch_diff)  if retry_sync
    if Workspace.multi_workspace_mode? && Workspace.current.global_workspace?
      populate_import_mapper(true)
      branch_diff = transform_branch_diff_pk(branch_diff)
    end
    perform_sync_validation(branch_diff.deep_dup)
    clear_import_mapper if Workspace.multi_workspace_mode? && Workspace.current.global_workspace?
    @sandbox_job.update_progress(SYNC_STATE[:validate_sync])
    transaction_hash = construct_transaction_hash(branch_diff)
    @sandbox_job.update_progress(SYNC_STATE[:construct_txn_hash])
    # storing the transaction_hash constructed first time in S3, as this will be the source of truth
    CloudAdapter::Storage.store(diff_content_path(@sandbox_job.account_id, @sandbox_job.sandbox_account_id, 'sync_hash'), transaction_hash.to_yaml, S3_CONFIG[:bucket])
    initiate_sync(transaction_hash)
  end

  def transform_branch_diff_pk(branch_diff)
    transformed_diff = branch_diff.deep_dup
    branch_diff.keys.each do |mod|
      parent_mod = get_parent_module(mod.to_s.camelize)
      branch_diff[mod].keys.each do |op|
        branch_diff[mod][op].each do |file_name , content|
          parent_id = get_parent_id_from_file(file_name.to_s)
          parent_id = transform_pk_id(parent_id, parent_mod) if parent_id.present? && file_name.to_s.include?("_")
          curr_mod = mod_class_name(mod)
          record_id = get_id_from_file(file_name.to_s, curr_mod)
          record_id = transform_pk_id(record_id, curr_mod)
          new_file_name = file_name.to_s.include?("_") ? "#{parent_id}_#{record_id}.txt" : "#{record_id}.txt"
          if file_name.to_s != new_file_name
            if FORMSERV_MODELS.include?(curr_mod) || LEGO_MODELS.include?(curr_mod)
              content[:ancestor_data][:id] = record_id if content.key?(:ancestor_data) && content[:ancestor_data].key?(:id)
              content[:sandbox_data][:id] = record_id if content.key?(:sandbox_data) && content[:sandbox_data].key?(:id)
              content[:prod_data][:id] = record_id if content.key?(:prod_data) && content[:prod_data].key?(:id)
            else
              content[:id] = record_id if content.key?(:id)
            end
            transformed_diff[mod][op].delete(file_name)
            transformed_diff[mod][op][new_file_name.to_sym] = content
          end
        end
      end
    end
    transformed_diff
  end

  def validate_sync(branch_diff)
    @validation_error_message ||= {}
    TABLE_DEPENDENCY.each do |mod, extensions|
      model_data = branch_diff[mod.underscore.to_sym]
      if model_data
        next if ITIL_NESTED_MODEL.eql?(mod) || TICKET_NESTED_MODEL.eql?(mod)
        run_validation(mod,model_data, branch_diff)
      end
    end
  end

  def validate_diff(branch_diff, prod_account_id = nil, sandbox_account_id = nil)
    global_dep = detect_global_dependency(branch_diff, sandbox_account_id) if Workspace.multi_workspace_mode?
    return @sandbox_job.update(status: SandboxJob::STATUSES[:completed]) if global_dep
    if Workspace.multi_workspace_mode? && Workspace.current.global_workspace?
      populate_import_mapper(true)
      branch_diff = transform_branch_diff_pk(branch_diff)
    end
    perform_sync_validation(branch_diff.deep_dup)
    if @validation_error_message.present?
      @unique_record_mapper ||= {}
      @unique_record_mapper[:unique_hash] = @unique_hash if @unique_hash.present?
      additional_data = @sandbox_job.additional_data
      additional_data.merge!(@validation_error_message.merge(@unique_record_mapper))
      @sandbox_job.additional_data = additional_data
    end
    clear_import_mapper if Workspace.multi_workspace_mode? && Workspace.current.global_workspace?
    @sandbox_job.update_attribute(:status, SandboxJob::STATUSES[:completed])
  end

  def validate_unique_records(branch_diff)
    @validation_error_message ||= {}
    @unique_hash ||= {}
    TABLE_DEPENDENCY.each do |mod, _extensions|
      model_data = branch_diff[mod.underscore.to_sym]
      if model_data
        perform_uniq_validation(mod.to_sym, model_data)
      end
    end
  end

  def construct_transaction_hash(diff_hash)
    tr_hash = Hash.new{|h,k| h[k]=Hash.new(&h.default_proc) }
    @ci_type_map = ci_type_mapper(diff_hash) if Thread.current[:account_clone]
    (TABLE_SYNC_ORDER & diff_hash.keys).each do |mod|
      handle_workflow_conflict(diff_hash[mod]) if mod.in?([WORKFLOW_SYMBOL, WORKFLOW_EVENT_SYMBOL, WORKFLOW_NODE_SYMBOL]) && diff_hash[mod].key?(OPERATION_CONFLICT) && !diff_hash[mod].key?(OPERATION_MODIFIED)
      mod_oper_data = add_resolve_sync_error_data(diff_hash[mod])
      curr_mod = mod_class_name(mod)
      parent_mod = get_parent_module(curr_mod)
      (OPERATION_ORDER & mod_oper_data.keys).each do |op|
        mod_oper_data[op].each do |file_name,content|
          parent_id = get_parent_id_from_file(file_name.to_s).to_s
          record_id = get_id_from_file(file_name.to_s, curr_mod).to_s
          if SUPER_PARENT_DEPENDENCIES.values.flatten.include?(curr_mod)
            parent_mod = get_parent_module(parent_mod)
            parent_id = @ci_type_map[parent_id]
          end
          tr_hash[parent_mod][parent_id][curr_mod][record_id][op] = content
        end
      end
    end
    tr_hash
  end
  def reorder_trans_hash(tf_hash)
    keys = tf_hash.keys.map(&:to_i)
    keys.sort!
    keys.each do |k|
      key = k.to_s
      temp = tf_hash.delete(key)
      tf_hash.merge!({key => temp})
    end
  end

  def handle_workflow_conflict(model_data)
    model_data[OPERATION_MODIFIED] = model_data[OPERATION_CONFLICT]
    model_data.delete(OPERATION_CONFLICT)
  end

  def add_resolve_sync_error_data(model_data)
    return model_data unless model_data[OPERATION_RESOLVED_SYNC_ERROR].present?
    model_data[OPERATION_ADDED] ||= {}
    model_data[OPERATION_ADDED] = model_data[OPERATION_ADDED].merge(model_data.delete(OPERATION_RESOLVED_SYNC_ERROR))
    model_data
  end

  def fetch_import_mapper
    return unless !Thread.current[:account_clone] && Workspace.multi_workspace_mode?
    sync_jobs = execute_on_sandbox_mapper(:find_list, { workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, account_id: Account.current.id })
    build_import_mapper(sync_jobs) if sync_jobs.present?
  end

  def initiate_sync(transaction_hash)
    begin
      @import_mapper = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
      fetch_import_mapper
      @import_mapper_info = @import_mapper["import_mapper_info"]
      @import_mapper_info.merge!({'sync_deleted_fields': {}})
      @import_column_mapper = @import_mapper["import_column_mapper"]
      @field_transform_mapper = @import_mapper["field_transform_mapper"]
      @field_ff_transform_mapper = @import_mapper["field_ff_transform_mapper"]
      @service_catalog_field_name_mapper = @import_mapper["service_catalog_field_name_mapper"]
      @pl_display_id_mapper = @import_mapper['pl_display_id_mapper']
      @bo_record_mod_mapper = @import_mapper['bo_record_mod_mapper']
      @cat_item_flds_with_bo_lookup = @import_mapper['cat_item_flds_with_bo_lookup']
      @tpcr_fields_bo_lookup_mapping = Hash.new { |h , k| h[k] = Array.new }
      @bo_record_display_id_mapper = @import_mapper['bo_record_display_id_mapper']
      @bo_relationship_fields = Hash.new { |h , k| h[k] = Array.new }
      if !Thread.current[:account_clone] && @sandbox_job.additional_data[:import_mapper]
        additional_data = @sandbox_job.additional_data[:import_mapper] # This is for backward compatibility in case saving data to mapper table fails
        @import_mapper.merge!(additional_data)
        @import_mapper_info.merge!(@import_mapper["import_mapper_info"])
        @import_column_mapper.merge!(@import_mapper["import_column_mapper"])
        @field_transform_mapper.merge!(@import_mapper["field_transform_mapper"])
        @field_ff_transform_mapper.merge!(@import_mapper["field_ff_transform_mapper"])
        @service_catalog_field_name_mapper.merge!(@import_mapper["service_catalog_field_name_mapper"])
        @pl_display_id_mapper.merge!(@import_mapper['pl_display_id_mapper'])
        @bo_record_mod_mapper.merge!(@import_mapper['bo_record_mod_mapper'])
        @available_ci_field_columns = @import_mapper["available_ci_field_columns"]
        @available_ci_field_columns.merge!(@sandbox_job.additional_data[:available_ci_field_columns] || {})
        @ci_type_map = (@sandbox_job.additional_data[:ci_type_map] || {})
      end
      dependency = Thread.current[:account_clone] ? CLONE_DEPENDENCY : TABLE_DEPENDENCY
      TABLE_ORDER.each do |parent_mod, _dep|
        process_transaction_data(transaction_hash, parent_mod, dependency) if transaction_hash[parent_mod].present?
      end
      save_import_mapper if populate_mapper?
      @sandbox_job.update_progress(SYNC_STATE[:sync]) if !Thread.current[:account_clone]
    rescue => e
      raise e
    ensure
      sync_fields_for_analytics
    end
  end
  # we need to proceed with the sync process if the transaction fails due to duplicate email
  # issue, as we are not copying entire users, this could happen. During this process we will
  # allow sync if he is a requester in both sb/prod or agent in both sb/prod

  # handled sandbox/callback/field_handler module's data sync for analytics here
  # TODO: handle this logic in sandbox handler's post transaction callbacks
  def sync_fields_for_analytics
    SB_ANALYTICS_FIELD_MODELS.each do |model_name|
      sync_params = {account_id: Account.current.id, model: model_name, pipeline: 'central', meta: 'analytics'}
      job_id = SidekiqWorker.enqueue_at(2.minutes.from_now, Central::SyncWorker, sync_params)
      Central::SyncStatus.new({job_id: job_id, account_id: Account.current.id, entity: model_name}).persist
      Rails.logger.info("Enqueue sandbox central sync for account: #{Account.current.id}, job_id: [#{job_id}], params: [#{sync_params}]")
    end
  end

  def process_transaction_data(transaction_hash, parent_mod, dependency)
    # reordering to solve bug when new section and field inside that is created in sandbox FS-21575 and also for location FS-31869
    reorder_trans_hash(transaction_hash[parent_mod]) if parent_mod.in?(REORDER_MODULES)
    transaction_hash[parent_mod].each do |parent_id, data|
      clear_account_caches
      cb_obj = get_callback_obj(parent_mod, parent_id)
      next if dup_found?(parent_mod) && proceed_if_duplicate(parent_mod, parent_id, data, cb_obj, dependency)
      begin
        if OBJECT_RECORDS_MODEL.eql?(parent_mod)
          handle_lego_record_sync(data, dependency, parent_id)
        else
          handle_record_sync(data, cb_obj, dependency, parent_id)
        end
        clear_account_caches
        cb_obj&.perform_workflow_audit_log if data[WORKFLOW_EVENT_MODEL].present? || data[WORKFLOW_NODE_MODEL].present?
      rescue => e
        if Thread.current[:account_clone]
          clear_account_caches
          Rails.logger.error("Copy failed for mod #{parent_mod} id - #{parent_id} with #{e.message}\nBacktrace -\n#{e.backtrace.join("\n")}")
          next
        end
        save_import_mapper(parent_mod, parent_id)
        raise e
      end
    end
  end

  def clear_account_caches
    Account.current&.clear_global_workspace_cache
  end

  def save_import_mapper(parent_mod = nil, parent_id = nil)
    if parent_mod.present? && parent_id.present?
      @sandbox_job.additional_data[:sync_failed_at] = { parent_mod => parent_id }
      if OBJECT_RECORDS_MODEL.eql?(parent_mod) && @failed_child_record_id.present?
        @sandbox_job.additional_data[:child_sync_failed_at] = { @failed_child_mod => @failed_child_record_id }
      else
        @sandbox_job.additional_data.delete(:child_sync_failed_at)
      end
    end
    @sandbox_job.additional_data[:import_mapper] = @import_mapper
    @sandbox_job.additional_data[:available_ci_field_columns] = @available_ci_field_columns
    @sandbox_job.additional_data[:ci_type_map] = @ci_type_map
    @sandbox_job.additional_data[:bo_lookup_relationship_fields] = @bo_relationship_fields
    @sandbox_job.update_columns(additional_data: @sandbox_job.additional_data)
    @import_mapper['import_mapper_info'].merge!(@import_mapper_info)
    @import_mapper['field_ff_transform_mapper'].merge!(@field_ff_transform_mapper)
    @import_mapper['field_transform_mapper'].merge!(@field_transform_mapper)
    populate_sandbox_mapper
  end

  def dup_found?(parent_mod)
    return false unless @unique_hash.present?
    module_name = parent_mod.to_s.underscore
    dup_found = @unique_hash[module_name].present?
    child_mods = *TABLE_ORDER[parent_mod]&.keys
    child_mods.each do |mod|
      dup_found ||= @unique_hash[mod.underscore].present?
    end
    return false unless dup_found
    true
  end

  def handle_record_sync(data, cb_obj, dependency, parent_id = nil)
    ActiveRecord::Base.transaction do
      clear_account_caches
      cb_obj&.perform_pre_sync_callbacks(data, @import_mapper_info)
      (dependency.keys & data.keys).each do |mod|
        data[mod].each do |record_id, record_data|
          record_data.each do |record_operation, record_content|
            clear_account_caches
            sync_model_data(mod, record_id, record_operation, record_content, parent_id)
            clear_account_caches
          end
        end
      end
      clear_account_caches
      cb_obj&.perform_post_sync_callbacks
    end
    begin
      cb_obj.perform_post_transaction_callbacks if cb_obj&.respond_to?(:perform_post_transaction_callbacks)
    rescue => e
      Rails.logger.info "After commit Central push failed for account:#{Account.current.id}, Handler: #{cb_obj.class}, Exception:#{e.message}, trace: #{e.backtrace.join("\n")}"
    end
  end

  # Each child record is handled separately & not within a mysql transaction
  def handle_lego_record_sync(data, dependency, parent_id = nil)
    (dependency.keys & data.keys).each do |mod|
      data[mod].each do |record_id, record_data|
        record_data.each do |record_operation, record_content|
          begin
            sync_model_data(mod, record_id, record_operation, record_content, parent_id)
          rescue => e
            Rails.logger.error("LegoRecord Sync Failed #{mod} exception: #{e.inspect}, record_content: #{record_content.inspect}, trace: #{e.backtrace}")
            @failed_child_record_id = record_id
            @failed_child_mod = mod
            raise e
          end
        end
      end
    end
  end

  def get_callback_obj(parent_mod, parent_id)
    cb_handler = get_callback_module(parent_mod)
    return if cb_handler.nil?
    klass = Sandbox::Callback.const_get("#{cb_handler.camelize}Handler").new
    klass.instance_variable_set(:@mod, parent_mod)
    klass.instance_variable_set(:@parent_id, parent_id)
    klass.instance_variable_set(:@field_transform_mapper, @field_transform_mapper)
    klass.instance_variable_set(:@field_ff_transform_mapper, @field_ff_transform_mapper)
    klass
  end

  def sync_model_data(mod, record_id, record_operation, record_content, parent_id = nil)
    if record_operation == :deleted
      handle_data_deletions(mod, record_id, parent_id)
    else
      handle_data_modifications(mod, record_id, record_operation, record_content, parent_id)
    end
  end

  def handle_data_deletions(mod, record_id, parent_id = nil)
    if FORMSERV_MODELS.include?(mod)
        removed_file_ids = [record_id.to_i]
        sync_formserv_table(mod, removed_file_ids, OPERATION_DELETED)
    elsif LEGO_MODELS.include?(mod)
      handle_lego_deletion(mod, record_id, parent_id)
    else
      model = get_model_class(mod)
      if (column_list = PK_LESS_MODEL_CONFIG[mod.to_sym]) && column_list.present?
          id_list = record_id.split('_')
          condition = {}.tap {|h| column_list.zip(id_list) { |k,v| h[k.to_sym] = v.to_i }}
          delete_matching_records(model, condition)
      else
        removed_file_ids = [record_id.to_i]
        delete_records(model, removed_file_ids)
      end
    end
  end

  def handle_data_modifications(mod, record_id, record_operation, record_content, parent_id = nil)
    # need to check record cotent for form as as earlier we were getting vlaue from hash_data[:sandbox_data]
    if record_operation.eql?(:modified)
      if FORMSERV_MODELS.include?(mod)
        transform_model_data(mod, record_content[:sandbox_data], TABLE_DEPENDENCY[mod], record_operation)
        sync_formserv_table(mod, record_content, record_operation, {:id => record_id})
      elsif LEGO_MODELS.include?(mod)
        transform_column_data(mod, record_content[:sandbox_data], record_operation, record_id, parent_id)
        handle_lego_modification(mod, record_id, record_operation, record_content, parent_id)
      else
        modified_hash = {}.tap{|h| record_content.each { |key,value| h[key] = value.last }}
        transform_model_data(mod, modified_hash, TABLE_DEPENDENCY[mod], record_operation, record_id)
        update_record(mod, record_id.to_i, modified_hash)
      end
    elsif record_operation.eql?(:added)
      dependency = Thread.current[:account_clone] ? CLONE_DEPENDENCY : TABLE_DEPENDENCY
      if FORMSERV_MODELS.include?(mod)
          transform_model_data(mod, record_content, dependency[mod], record_operation)
          sync_formserv_table(mod,record_content,record_operation)
      elsif LEGO_MODELS.include?(mod)
        transform_column_data(mod, record_content, record_operation, record_id, parent_id)
        handle_lego_addition(mod, record_id, record_content, record_operation, parent_id)
      else
        sb_pk = record_content.delete(:id) if record_content[:id]
        sb_pk = record_content.delete(:choice_id) if TICKET_SOURCE_MODEL.include?(mod) && !Thread.current[:account_clone]
        sb_pk ||= record_id.to_i if mod.eql?('Cmdb::ConfigItem')
        if STATUS_MODEL.include?(mod) && !Thread.current[:account_clone]
          sb_pk = mod.eql?(CMDB_CI_TYPE_FIELD_VALUES_MODEL) ? record_content.delete(:state_id) : record_content.delete(:status_id)
        end
        record_content[:occasional] = 1 if mod.eql?("Agent") && Account.current.reached_agent_limit?
        transform_model_data(mod, record_content, dependency[mod], record_operation)
        begin
          prod_pk = insert_record(mod, record_content)
        rescue ActiveRecord::RecordNotUnique => e
          Rails.logger.error("Duplicate entry found for mod #{mod} record_content - #{record_content.inspect}, message:: #{e.backtrace}")
          raise ActiveRecord::RecordNotUnique.new(e.message) unless @unique_hash
          prod_pk = @unique_hash.dig(mod.to_s.underscore, record_id)
        end
        update_tpcr_fields_bo_lookup_mapping('ticket', mod, prod_pk) if TICKET_FIELD_MODEL.eql?(mod)
        return if (STATUS_MODEL.include?(mod) || TICKET_SOURCE_MODEL.include?(mod)) && Thread.current[:account_clone]
        item, prod_pk = update_internal_pk(mod, prod_pk, record_id)
        @import_mapper_info[item.to_sym][sb_pk] = prod_pk if sb_pk.present? && prod_pk.present?
      end
    end
  end

  def handle_dependency_modifications(mod, record_id, record_operation, record_content, parent_id = nil)
    if record_operation.eql?(:modified)
      if FORMSERV_MODELS.include?(mod)
        transform_model_data(mod, record_content[:sandbox_data], TABLE_DEPENDENCY[mod], record_operation)
      elsif LEGO_MODELS.include?(mod)
        transform_column_data(mod, record_content[:sandbox_data], record_operation, record_id, parent_id)
      else
        modified_hash = {}.tap { |h| record_content.each { |key, value| h[key] = value.last } }
        transform_model_data(mod, modified_hash, TABLE_DEPENDENCY[mod], record_operation, record_id)
        record_content = modified_hash
      end
    elsif record_operation.eql?(:added)
      dependency = Thread.current[:account_clone] ? CLONE_DEPENDENCY : TABLE_DEPENDENCY
      if FORMSERV_MODELS.include?(mod)
        transform_model_data(mod, record_content, dependency[mod], record_operation)
      elsif LEGO_MODELS.include?(mod)
        transform_column_data(mod, record_content, record_operation, record_id, parent_id)
      else
        record_content.delete(:id) if record_content[:id]
        record_content.delete(:choice_id) if TICKET_SOURCE_MODEL.include?(mod) && !Thread.current[:account_clone]
        if STATUS_MODEL.include?(mod) && !Thread.current[:account_clone]
          mod.eql?(CMDB_CI_TYPE_FIELD_VALUES_MODEL) ? record_content.delete(:state_id) : record_content.delete(:status_id)
        end
        record_content[:occasional] = 1 if mod.eql?("Agent") && Account.current.reached_agent_limit?
        transform_model_data(mod, record_content, dependency[mod], record_operation)
      end
    end
    record_content
  end

  def get_callback_module(mod)
    if TICKET_FIELD_MODEL.eql?(mod) || ITIL_FIELD_MODEL.eql?(mod) || TICKET_STATUS_MODEL.eql?(mod) || ITIL_STATUS_MODEL.eql?(mod) || TICKET_SOURCE_MODEL.eql?(mod)
      method_suffix = "field"
    elsif CATALOG_ITEM_MODEL.eql?(mod)
      method_suffix = mod.gsub('::','').underscore
    elsif WORKFLOW_NODE_MODEL.eql?(mod) ||  WORKFLOW_EVENT_MODEL.eql?(mod) || WORKFLOW_MODEL.eql?(mod)
      method_suffix = "workflow"
    elsif CATALOG_ITEM_MODEL.eql?(mod)
      method_suffix = "catalog_item"
    elsif CATALOG_CATEGORY_MODEL.eql?(mod)
      method_suffix = "catalog_category"
    elsif DOCUMENT_TEMPLATE_MODEL.eql?(mod)
      method_suffix = "document_template"
    else
      method_suffix = mod.demodulize if CALLBACKS_HANDLER_CLASSES.include?(mod.demodulize)
    end
    method_suffix
  end

  def update_tpcr_fields_bo_lookup_mapping(module_name, model, record_id)
    field = ActiveRecord::Base.const_get(model).find(record_id)
    @tpcr_fields_bo_lookup_mapping[module_name] << record_id if field.bo_lookup?
  end

  def update_internal_pk(mod, prod_pk, record_id)
    if STATUS_MODEL.include?(mod)
      prod_record = ActiveRecord::Base.const_get(mod).find(prod_pk)
      prod_pk = mod.eql?(CMDB_CI_TYPE_FIELD_VALUES_MODEL) ? prod_record.state_id : prod_record.status_id
      if mod.eql?("Itil::Status")
        mod = "#{STATUS_TYPE_MAP[prod_record.custom_field_type]}"
        @import_mapper_info[mod.to_sym] ||= {}
      end
    elsif TICKET_SOURCE_MODEL.include?(mod)
      prod_record = ActiveRecord::Base.const_get(mod).find(prod_pk)
      prod_pk = prod_record.choice_id
    end
    if [TICKET_SOURCE_MODEL, TICKET_STATUS_MODEL, ITIL_STATUS_MODEL].include?(prod_record.class.name)
      @import_mapper_info[prod_record.class.name.to_sym][:pk_by_id] ||= {}
      @import_mapper_info[prod_record.class.name.to_sym][:pk_by_id][record_id] = [prod_record.id, prod_pk] # this is used in callback after sandbox sync (callback/field_hander.rb).
    end
    return mod, prod_pk
  end

  def load_sandbox_job(current_account_id, sandbox_account_id, args)
    if args[:validate_sync]
      @sandbox_job = search_sandbox_job(current_account_id, sandbox_account_id, SandboxJob::JOB_TYPES[:validate_sandbox], SandboxJob::STATUSES[:in_progress], args[:workspace_id]).last
    elsif args[:retry_sync]
      @sandbox_job = search_sandbox_job(current_account_id, sandbox_account_id, SandboxJob::JOB_TYPES[:sync_sandbox], SandboxJob::STATUSES[:error], args[:workspace_id]).last
    else
      @sandbox_job = search_sandbox_job(current_account_id, sandbox_account_id, SandboxJob::JOB_TYPES[:sync_sandbox], SandboxJob::STATUSES[:in_progress], args[:workspace_id]).last
    end
  end

  def perform_sync_validation(branch_diff)
    Sharding.run_on_replica do
      @ci_type_map = ci_type_mapper(branch_diff)
      @validate_ci_columns = construct_available_ci_field_columns(branch_diff).deep_dup
      @validation_error = false
      validate_unique_records(branch_diff)
      validate_sync(branch_diff)
      validate_copilot_license if Account.current.freddy_addons_enabled?
    end
  end

  def validate_copilot_license
    sb_job_args = { job_type: SandboxJob::JOB_TYPES[:diff_calculation], sandbox_account_id: @sandbox_job.sandbox_account_id, account_id: @sandbox_job.account_id, status: SandboxJob::STATUSES[:completed] }
    sb_job_args[:workspace_id] = @sandbox_job.workspace_id
    diff_calc_job = SandboxJob.where(sb_job_args).last
    return if diff_calc_job.nil?
    required_copilot_license = diff_calc_job.additional_data[:required_copilot_license] || 0
    return unless Account.current.available_co_pilot_count < required_copilot_license
    @validation_error = true
    @validation_error_message.merge!({"copilot_agent": { limit_reached: I18n.t('js_translations.sandbox.freddy_agent_limit_reached') }})
  end
  # Invoked before record gets synced.
  # @unique_hash has a hash of model-wise duplicate record mapping
  #
  # 1. Checks whether a duplicate entry is present for the given model.
  # 2. For parent record duplicates, whole record(data hash) is ignored.
  # 3. For child record duplicates, respective child entities alone ignored.
  # 4. Special handling done for User Entity.
  #
  # Unique Hash is stored in additional_data with <b> {<model_name> => {sb_rec_id => prod_rec_id }}} </b>
  #   Ex: {"user"=>{6002=>36}, "user_email"=>{6002=>32}, "helpdesk/ticket_field"=>{6000=>102}}
  #
  # Returns true to <b> skip the record's sync </b>; false otherwise.
  def proceed_if_duplicate(parent_mod, parent_id, data, cb_obj, dependency)
    module_name = parent_mod.to_s.underscore
    child_mods = *TABLE_ORDER[parent_mod]&.keys
    if data[parent_mod].blank?
      Rails.logger.info "SyncWorkerNew :: proceed_if_duplicate return true :: parent_mod :: #{parent_mod.inspect} :: data :: #{data.inspect}"
      return true
    end
    parent_mod_info = data[parent_mod].first&.[](1)
    return true if parent_mod_info.present? && parent_mod_info.key?(:deleted) && @unique_hash[module_name].present? && @unique_hash[module_name]&.values&.include?(parent_id.to_i)
    case parent_mod
    when USER_MODEL
      return handle_user_duplicate(parent_mod, parent_id, data, cb_obj, dependency, child_mods, module_name, parent_mod_info)
    else
      return handle_parent_duplicate(parent_mod, parent_id, data, child_mods, module_name, parent_mod_info)
    end
  end

  def handle_user_duplicate(parent_mod, parent_id, data, cb_obj, dependency, child_mods, module_name, user_info)
    unique_user_hash = @unique_hash&.[](module_name)
    prod_user_id = unique_user_hash&.[](parent_id.to_i)
    if user_info.present? && user_info.key?(:added) && unique_user_hash&.key?(parent_id.to_i)
      if prod_user_id.present?
        user_email = user_info[:added][:email]
        user = Account.current.all_users.find_by(email: user_email) || Account.current.all_users.find_by(id: prod_user_id)
        @import_mapper_info[parent_mod.to_sym][parent_id.to_i] = user.id
        # Requester is not copied to sandbox and added as agent in Sandbox manually
        agent_in_sb = data[AGENT_MODEL].first&.[](1)&.key?(:added) rescue false
      else
        # This handling is done to prevent the user object from being created in prod if the new user email is already present in prod as secondary email
        email_present_as_secondary_email = prod_user_id.nil? && (@unique_hash&.[]("user_email")&.keys & data[USER_EMAIL_MODEL]&.keys.map(&:to_i))
      end
      sync_dup_agent(data, cb_obj, dependency, user, user_info) if agent_in_sb || email_present_as_secondary_email
    else
      # Removing duplicates any in child entities
      handle_child_duplicates(data, user_info, child_mods)
      return false
    end
    true
  end

  def sync_dup_agent(data, cb_obj, dependency, user, user_info)
    # We are ignoring the all the user and agent related data when user is already an agent in prod (user.agent?)
    # or when user's email is already present in prod as secondary email for other user (user.nil?)
    # else we ignore only user related data and sync back agent data to prod (agent, user_role model, helpdesk_agent, privileges_adv) (else part)
    if user.nil? || user.agent?
      data.except!(USER_MODEL, USER_EMAIL_MODEL, CONTACT_FIELD_DATA_MODEL, AGENT_MODEL, USER_ROLE_MODEL)
    else
      data.except!(USER_MODEL, USER_EMAIL_MODEL, CONTACT_FIELD_DATA_MODEL)
      data[USER_MODEL][user.id.to_s][:modified] = {helpdesk_agent: [false, true], privileges_adv: [user.privileges_adv, user_info[:added][:privileges_adv]]}
      handle_record_sync(data, cb_obj, dependency)
    end
  end

  def handle_parent_duplicate(parent_mod, parent_id, data, child_mods, module_name, parent_mod_info)
    # if parent itself a duplicate, then remove everything and return true
    if parent_mod_info.present? && @unique_hash[module_name].present? && @unique_hash&.[](module_name)&.[](parent_id.to_i).present?
      dependencies = []
      dependencies << parent_mod
      dependencies.push(child_mods)
      data.except!(*dependencies.flatten)
      sandbox_prod_mappings = @unique_hash[module_name]
      @import_mapper_info[parent_mod.to_sym][parent_id.to_i] = sandbox_prod_mappings[parent_id.to_i]
    else
      handle_child_duplicates(data, parent_mod_info, child_mods)
      return false
    end
    true
  end

  def handle_child_duplicates(data, parent_mod_info, child_mods)
    child_mods.each do |ch_mod|
      if (parent_mod_info&.[](ch_mod)).blank? && data[ch_mod].blank?
        Rails.logger.info "SyncWorkerNew :: handle_child_duplicates ::: ch_mod :: #{ch_mod.inspect} :: parent_mod_info :: #{parent_mod_info.inspect} :: data :: #{data.inspect}"
        next
      end
      # :nocov:
      ch_mod_info = (parent_mod_info&.[](ch_mod)).present? ? parent_mod_info&.[](ch_mod) : (data[ch_mod].present? ? data[ch_mod].first&.[](1) : nil)
      # :nocov:
      remove_child_duplicates(data, ch_mod) if @unique_hash[ch_mod.underscore].present? && ch_mod_info.present?
    end
  end

  def remove_child_duplicates(data, ch_mod)
    if %w(agent agent_group user_role user_email itil/department_user).include?(ch_mod.underscore)
      @unique_hash[ch_mod.underscore].keys.each { |id| data[ch_mod].except!(id.to_s) }
    else
      data.except!(ch_mod)
    end
  end

  def detect_global_dependency(branch_diff, sandbox_account_id)
    return if Workspace.current.display_id == Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    global_diff_jobs = execute_on_sandbox_mapper(:find_list, {account_id: Account.current.id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID, mapper_key: MAPPER_OPERATION})
    if global_diff_jobs.blank?
      if @sandbox_job.additional_data.present? && @sandbox_job.additional_data[:global_dependency]
        @sandbox_job.additional_data.delete(:global_dependency)
        @sandbox_job.additional_data.delete(:dependency_list)
      end
      return
    end
    ws_sandbox_dependency(sandbox_account_id, branch_diff, global_diff_jobs)
    @sandbox_job.additional_data ||= {}
    @sandbox_job.additional_data[:progress] = rand(SYNC_STATE[:validate_sync]..SYNC_STATE[:validate_sync] + 5)
    @sandbox_job.additional_data[:global_dependency] = true if @dependency_list.present?
    @sandbox_job.additional_data[:dependency_list] = @dependency_list if @dependency_list.present?
    @dependency_list.present?
  end

  def ws_sandbox_dependency(sandbox_account_id, branch_diff, global_diff_jobs)
    prod_account = Account.current
    Sharding.select_sandbox_shard do
      Sharding.run_on_replica do
        Account.fetch_by_id(sandbox_account_id).make_current unless Rails.env.test?
        build_dependency_mapper(global_diff_jobs)
        initialize_mapper_constant
        find_dependency(branch_diff)
        clear_import_mapper
      end
    end
    prod_account.make_current
  end

  def find_dependency(branch_diff)
    @dependency_list = {}
    transaction_hash = construct_transaction_hash(branch_diff)
    TABLE_ORDER.each do |parent_mod, _dep|
      Sharding.run_on_replica do
        process_dependency_data(transaction_hash, parent_mod, TABLE_DEPENDENCY) if transaction_hash[parent_mod].present?
      end
    end
  end

  def process_dependency_data(transaction_hash, parent_mod, dependency)
    @dependency_list[parent_mod] ||= []
    transaction_hash[parent_mod].each do |parent_id, data|
      begin
        (dependency.keys & data.keys).each do |mod|
          next if mod.in?(SKIP_FIELD_MODELS)
          data[mod].each do |record_id, record_data|
            record_data.each do |record_operation, record_content|
              next if record_operation == :deleted || (record_content.key?(:deleted) && (record_content[:deleted].eql?(true) || (record_content[:deleted].is_a?(Array) && record_content[:deleted][1].eql?(true))))
              record_content.delete(:name) if mod.in?(FIELD_MODELS) && record_content[:name].present?
              record_content = handle_dependency_modifications(mod, record_id, record_operation, record_content, parent_id)
              is_dependent = record_content.to_s.include?(GLOBAL_DEPENDENCY)
              @dependency_list[parent_mod] << parent_id if is_dependent && @dependency_list[parent_mod].exclude?(parent_id)
            end
          end
        end
      rescue => e
        raise e
      end
    end
    @dependency_list.delete(parent_mod) if @dependency_list[parent_mod].blank?
  end
end
