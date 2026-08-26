require 'rugged'
module Sandbox::Helper::DataHelper

  include Sandbox::Helper::FileHelper
  include Sandbox::Utils
  include Sandbox::Constants
  include Sandbox::Handler::ImportHandler
  include Sandbox::Handler::Transformer
  include Sandbox::Formserv::ImportHandler
  include Sandbox::Lego::ImportHandler
  include Sandbox::TableInfo
  include Sandbox::ModelConstants
  include Sandbox::SandboxMapperHelper

  def dump_object(object, path, file_name, options = nil, class_name = nil)
    file_name = object.id if file_name.nil?
    class_name = object.class.name unless class_name
    if FORMSERV_MODELS.include?(class_name)
      return if SERVICE_FORM_MODEL.include?(class_name) && IT_TASK_PARENT_MODULE.exclude?(object.module_id)
      dump_formserv_object(object, path, file_name, class_name)
    elsif BUSINESS_OBJECT_MODEL.eql?(class_name)
      dump_lego_object(object, path, file_name, class_name)
    else
      options ||= {}
      mod_filter = MODEL_FILTER_COLUMNS[object.class.name.to_sym]
      filter_columns = create_filter(object).presence ? create_filter(object) : FILTER_COLUMNS
      filter = mod_filter.present? ? mod_filter.concat(filter_columns) : filter_columns
      filter.delete_if { |column_name| column_name.eql?("cf_text_blob") && Thread.current[:account_clone] }
      options[:except] = filter
      object_as_hash = create_object_hash(object, options, class_name)
      Rails.logger.info "dump_object :: object_as_hash :: #{object_as_hash.inspect} :: class_name :: #{class_name.inspect}"
      write_to_file(file_name,YAML.dump(object_as_hash),path)
    end
  end

  def dump_data_to_file(account_id, sb_acc_available = false)
    @field_transform_mapper ||= {}
    @field_ff_transform_mapper ||= {}
    Sharding.select_shard_of(account_id) do
      TABLE_ORDER.each do |model_class, dependencies|
        next if model_class == 'WorkSchedule' && !Account.current.features_included?(:work_schedule)
        populate_import_mapper(true) if sb_acc_available && Workspace.multi_workspace_mode? && !Workspace.current.global_workspace? && [LEGO_MODELS, FORMSERV_MODELS].flatten.include?(model_class)
        copyable_ids = send("copyable_#{model_class.demodulize.downcase}_list") if TRUNCATABLE_MODEL_LIST.include?(model_class)
        copyable_ids = send(:copyable_documenttemplate_list, sb_acc_available) if model_class.eql?('DocumentTemplate')
        copyable_ids = send(:exclude_mismatching_users, copyable_ids) if sb_acc_available && model_class.eql?('User') && Thread.current[:sandbox_creation]
        create_files_for_batch(model_class, dependencies, copyable_ids, sb_acc_available)
        clear_import_mapper if sb_acc_available && Workspace.multi_workspace_mode? && !Workspace.current.global_workspace? && [LEGO_MODELS, FORMSERV_MODELS].flatten.include?(model_class)
      end
    end
  end

  def bulk_import_data(table_association, path, sb_acc_available = false)
    dir_path = File.join(path, table_association.underscore)
    file_index = 0
    remaining_file_count = file_count(dir_path)
    table_data = {}
    table_data[table_association] = {}
    while remaining_file_count > 0  do
      current_batch = [BATCH_SIZE,remaining_file_count].min
      file_to_hash(table_data, dir_path, table_association, file_index, file_index + current_batch, sb_acc_available)
      insert_bulk_records(table_association, table_data) unless table_data.empty?
      file_index += current_batch
      remaining_file_count -=current_batch
    end
    nest_associations = NEST_MOD_CLASS_MAP[table_association.to_sym]
    nest_associations.each do |nest_association|
      bulk_import_data(nest_association, path)
    end if nest_associations.present?
  end

  def file_to_hash(table_data, path, table_association, start_index, end_index, sb_acc_available = false)
      file_path = File.join(path, "*.txt")
      file_array = Dir[file_path]
      column_values = []
      for file in file_array[start_index..end_index]
        model_data = get_model_data(table_association, file, nil, sb_acc_available)
        next if model_data.blank?
        table_data[table_association][:column_name] ||= model_data.keys
        if table_association.in?(DECIMAL_TRANSFORMER_CLASSES)
          # Since BigDecimal is not behaving as expected in YAML load & dump
          MODEL_DECIMAL_FIELDS[table_association].each do |field_name|
            field_name = field_name.to_sym unless model_data.keys.first.is_a?(String)
            model_data[field_name] = model_data[field_name].presence if model_data.key?(field_name)
          end
        end
        column_values <<  model_data.values
      end
      table_data[table_association][:column_values] = column_values
  end

  def get_model_data(table_association, file, operation = nil, sb_acc_available = false)
    model_data = (operation.eql?(:deleted) ? {} : YAML.load_file(file))
    model_data["account_id"] = Account.current.id if "Features::Feature".eql?(table_association)
    model_data["id"] = get_id_from_file(file) if ATTACHMENT_MODELS.include?(table_association)
    @job_type = SandboxJob::JOB_TYPES[:data_migration]
    transform_creation_data(model_data, table_association)
    return model_data unless sb_acc_available && Workspace.multi_workspace_mode? && Workspace.current.display_id != Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    Thread.current[:sandbox_pk_transform] = true
    model_data.deep_symbolize_keys!
    transform_model_data(table_association, model_data, TABLE_DEPENDENCY[table_association], OPERATION_ADDED, model_data[:id])
    transform_id_data(model_data, table_association)
    Thread.current[:sandbox_pk_transform] = nil
    model_data
  end

  def delete_git_branch(prod_account_id,sandbox_account_id,create_tag)
    (Rails.env.development? || Rails.env.test?) ? delete_branch_development(prod_account_id,sandbox_account_id) : delete_branch_from_codecommit(prod_account_id,sandbox_account_id,create_tag)
  end

  def repo_path_cleanup(prod_account_id, sandbox_account_id, workspace_id = nil)
    prod_repo_path = get_sb_path(prod_account_id, workspace_id)
    sandbox_repo_path = get_sb_path(sandbox_account_id, workspace_id)
    remove_directory(prod_repo_path)
    remove_directory(sandbox_repo_path)
  end

  def create_files_for_batch(model, dependencies, copyable_ids = nil, sb_acc_available = false)
    return if model.eql?(OBJECT_RECORDS_MODEL)
    @path = get_dump_path
    model_class = get_model_class(model)
    return unless !sb_acc_available || (model_class == Workspace || copyable_ids.present?) || model_class.column_names.include?('workspace_id')
    model_class = model_class.includes(dependency_values(dependencies, model)) if dependencies.present?
    model_class = filter_model_class(model_class, copyable_ids, sb_acc_available)
    current_record_directory = "#{@path}/#{model.underscore}"
    create_directory(current_record_directory)
    model_class.find_each(batch_size: 300) do |object|
      options = {:methods => INHERIT_COLUMN_NAME} if MODEL_WITH_INHERIT_COLUMN.include?(model)
      file_name = get_file_name(model, object)
      dump_object(object,current_record_directory, file_name, options, model)
      dependencies.each {|model_name, association|
        next if model_name.eql?(ITIL_ATTACHMENT_MODEL) && !Account.current.catalog_item_icon_sb?
        dir = "#{@path}/#{model_name.underscore}"
        handle_object_dump(object, association, object, dir, model_name)
      }
    end
  end

  def get_dump_path
    get_sb_path(Account.current.id, Workspace.current.try(:display_id))
  end

  def filter_model_class(model_class, copyable_ids, sb_acc_available)
    return filter_model_class_v2_diff(model_class, copyable_ids, sb_acc_available) if Thread.current[:v2_diff]
    workspace_id = Workspace.current.display_id unless model_class == Workspace || !sb_acc_available || !model_class.column_names.include?('workspace_id')
    copyable_ids = Workspace.current.id if sb_acc_available && model_class == Workspace
    copyable_ids = transform_filter_ids(model_class.name, copyable_ids) if copyable_ids && sb_acc_available && Workspace.multi_workspace_mode? && !Workspace.current.global_workspace?

    query = {account_id: Account.current.id}
    query[:workspace_id] = workspace_id if workspace_id.present?
    query[:id] = copyable_ids if copyable_ids
    model_class.where(query)
  end

  def transform_filter_ids(klass_name, filter_ids)
    populate_import_mapper(true)
    return if @import_mapper_info.blank?
    mapper = @import_mapper_info[klass_name.camelize.to_sym]
    return filter_ids if mapper.blank?
    sb_values = mapper.values
    transformed_ids = []
    filter_ids.each do |id|
      sb_values.include?(id) ? transformed_ids << mapper.key(id) : transformed_ids << id
    end
    clear_import_mapper
    transformed_ids
  end

  def filter_model_class_v2_diff(model_class, copyable_ids, sb_acc_available)
    return model_class.where(account_id: Account.current.id, id: copyable_ids) if copyable_ids
    model_class
  end

  def dependency_values(dependencies, model_name)
    return dependencies.values unless SUPER_PARENT_DEPENDENCIES.keys.include?(model_name)
    dependencies.values.collect { |dep| dep.is_a?(Array) ? dep.first : dep }
  end

  def dump_nest(object, parent, parent_name)
    associations = NEST_MOD_MAP[parent_name.to_sym]
    associations.each do |association|
      handle_object_dump(object, association, parent)
    end
  end

  def handle_object_dump(object, association, parent, dir = nil, model_name = nil)
    child_objects = fetch_child_objects(object, association)
    child_objects = Array(child_objects) unless child_objects.is_a?(Array)
    child_objects.each do |child|
      next if child.new_record?
      unless model_name
        model_name = child.class.name
        dir = "#{@path}/#{model_name.underscore}"
      end
      create_directory(dir)
      file_name = get_file_name(model_name, child, parent)
      dump_object(child, dir, file_name)
      dump_nest(child, parent, model_name) if NEST_MOD_MAP.key?(model_name.to_sym)
      association.last.each do |_model, association_name|
        handle_object_dump(child, association_name, child)
      end if association.is_a?(Array)
    end
  end

  def fetch_child_objects(object, association)
    object.safe_send(association.is_a?(Array) ? association.first : association)
  end

  def get_file_name(model, object, parent = nil)
    return PK_LESS_MODEL_CONFIG[model.to_sym].map { |f| object.safe_send(f) }.join('_') if PK_LESS_MODEL_CONFIG.key?(model.to_sym)
    object_id = object.id
    object_id = transform_pk_id(object.id, object.class.name, false) if Thread.current[:v2_diff] && Workspace.multi_workspace_mode? && Workspace.current.global_workspace? && Account.current.is_prod?
    parent_id = parent.present? ? parent.id : nil
    parent_id = transform_pk_id(parent.id, parent.class.name, false) if parent.present? && Thread.current[:v2_diff] && Workspace.multi_workspace_mode? && Workspace.current.global_workspace? && Account.current.is_prod?
    parent_id ? "#{parent_id}_#{object_id}" : object_id
  end

  def transform_pk_id(id, mod, value_to_key = true)
    mapper_aware_name = Sandbox::Helper::DataHelper.mapper_aware_module_name(mod.to_s)
    mapper_aware_name_sym = mapper_aware_name.to_sym
    return id if @import_mapper_info.blank? || @import_mapper_info[mapper_aware_name_sym].blank?
    if value_to_key
      new_id_hash = @import_mapper_info[mapper_aware_name_sym].select { |_k , v| v == id }
      return id if new_id_hash.blank?
      new_id = new_id_hash.key(id)
    else
      new_id = @import_mapper_info[mapper_aware_name_sym][id]
    end
    return id if new_id.blank?
    new_id
  end

  def self.mapper_aware_module_name(class_name)
    underscore_name = Sandbox::Constants::MODULES_NAME_MAPPER[class_name]
    underscore_name.present? ? underscore_name.camelize : class_name
  end

  def cleanup_diff_files(sandbox_account_id, workspace_id = nil)
    content_path = diff_content_path(Account.current.id, sandbox_account_id, nil, workspace_id)
    CloudAdapter::Storage.delete(content_path, S3_CONFIG[:bucket])
    ui_diff_path = diff_content_path(Account.current.id, sandbox_account_id, UI_DIFF, workspace_id)
    CloudAdapter::Storage.delete(ui_diff_path, S3_CONFIG[:bucket])
  end

  def initate_gitclient(path,branch_name)
    begin
      retries ||= 0
      dir_exist?(path) ? empty_directory(path) : create_directory(path)
      git_client = Sandbox::GitClient.new(path, branch_name)
      return git_client
    rescue => e # Cathing globle exception for now as will restrict to specific restriction in future
        retry if (retries += 1) < 3
        raise e
    end
  end

  def populate_import_mapper(prod_to_sb = false)
    current_account = Account.current
    Sharding.select_sandbox_shard do
      account_id = @pd_acc_id || (Account.current.is_sandbox? ? Account.current.prod_account_id : Account.current.id)
      @import_mapper = Hash.new { |h , k| h[k] = Hash.new(&h.default_proc) }
      # take in asc order
      sync_jobs = SandboxMapping.where({account_id: account_id, workspace_id: Workspace::GLOBAL_WORKSPACE_DISPLAY_ID}).where.not(prod_record_id: nil).order('id asc')
      if sync_jobs.present?
        prod_to_sb ? build_import_mapper_prod_to_sb(sync_jobs) : build_import_mapper(sync_jobs)
      end
      initialize_mapper_constant
    end
    current_account.make_current
  end

  def clear_import_mapper
    @import_mapper = nil
    @import_mapper_info = nil
    @import_column_mapper = nil
    @field_transform_mapper = nil
    @field_ff_transform_mapper = nil
    @service_catalog_field_name_mapper = nil
    @pl_display_id_mapper = nil
    @bo_record_mod_mapper = nil
    @bo_record_display_id_mapper = nil
    @cat_item_flds_with_bo_lookup = nil
    @tpcr_fields_bo_lookup_mapping = nil
    @bo_relationship_fields = nil
  end

  private

    def delete_branch_development(prod_account_id,sandbox_account_id)
      repo_path = get_sb_repo_path
      repo_client = Rugged::Repository.new(repo_path)
      branches_list = repo_client.branches.to_a.collect(&:name)
      prod_branch = get_branch(prod_account_id)
      repo_client.branches.delete(prod_branch) if branches_list.include?(prod_branch)
      return unless sandbox_account_id
      sandbox_branch = get_branch(sandbox_account_id)
      repo_client.branches.delete(sandbox_branch) if branches_list.include?(sandbox_branch)
    end

    def delete_branch_from_codecommit(prod_account_id,sandbox_account_id,create_tag)
      prod_branch = get_branch(prod_account_id)
      sandbox_branch = get_branch(sandbox_account_id)
      if create_tag
        path = get_sb_path(prod_account_id)
        Rails.logger.info "Destroy sandbox operation repo path :: #{path}"
        git_client = initate_gitclient(path,prod_branch)  
        git_client.checkout_branch(prod_branch)
        git_client.create_tag(get_backup_branch(prod_account_id),prod_branch)
        git_client.checkout_branch(sandbox_branch)
        git_client.create_tag(get_backup_branch(sandbox_account_id),sandbox_branch)
      end
      repo_name = get_sb_repo_name
      CloudAdapter::Codecommit.delete_branch({repository_name: repo_name, branch_name: prod_branch})
      CloudAdapter::Codecommit.delete_branch({repository_name: repo_name, branch_name: sandbox_branch}) if sandbox_account_id
    end

end
