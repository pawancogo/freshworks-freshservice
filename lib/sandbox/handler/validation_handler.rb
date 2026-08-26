# frozen_string_literal: true

module Sandbox::Handler::ValidationHandler

  include Sandbox::Constants
  include Sandbox::Utils

  VALIDATION_HANDLER_CLASSES.each do |handler_class|
    define_method "validate_#{handler_class}_data" do |model_data, mod, branch_diff = nil|
      klass = Sandbox::Validation.const_get("#{handler_class.camelize}Handler").new
      if CI_TYPE_FIELD_TRANSACTION_MODELS.include?(mod)
        klass.instance_variable_set(:@validate_ci_columns, @validate_ci_columns)
        klass.instance_variable_set(:@ci_type_map, @ci_type_map)
      end
      if mod.eql?(CMDB_CONFIG_ITEM_MODEL)
        klass.perform_validation(model_data, branch_diff)
      else
        klass.perform_validation(model_data)
      end
      message = klass.instance_variable_get(:@validation_message)
      @validation_error_message.merge!(message) if message.present?
    end
  end

  def validate_field_data(model_data, mod, nest_data)
    return unless model_data.present?
    klass = Sandbox::Validation::FieldHandler.new
    klass.perform_validation(model_data, mod, nest_data)
    message = klass.instance_variable_get(:@validation_message)
    @validation_error_message.merge!(message) if message.present?
  end

  def run_validation(mod,model_data, branch_diff)
    if TICKET_FIELD_MODEL.eql?(mod) || ITIL_FIELD_MODEL.eql?(mod)
      nest_data = branch_diff[FIELD_NEST_MAP[mod].underscore.to_sym]
      validate_field_data(model_data, mod, nest_data)
    else
      handler_class_name = mod.gsub('::', '_').downcase
      safe_send("validate_#{handler_class_name}_data", model_data, mod, branch_diff) if VALIDATION_HANDLER_CLASSES.include?(handler_class_name)
    end
  end

  def perform_uniq_validation(mod, model_data)
    added_data = model_data[OPERATION_ADDED]
    modified_data = model_data[OPERATION_MODIFIED]
    return unless (added_data.present? || modified_data.present?) && mod.in?(UNIQUE_MODEL_DATA.keys)
    uniq_attributes = UNIQUE_MODEL_DATA[mod]
    uniq_attributes.each do |uniq_columns|
      perform_uniq_check(modified_data, added_data, mod, uniq_columns)
    end
  end

  def perform_uniq_check(modified_data, added_data, mod, uniq_columns)
    @error_message = {}
    @modified_map = {}
    if mod.eql?(BUSINESS_OBJECT_MODEL_SYM)
      # added seperate method. since, we need to query the data from lego and modify the changes.
      lego_uniquness_check(modified_data, mod, true) if modified_data.present?
      lego_uniquness_check(added_data, mod) if added_data.present?
    else
      uniqueness_check(modified_data, mod, uniq_columns, true) if modified_data.present?
      uniqueness_check(added_data, mod, uniq_columns) if added_data.present?
    end
    @validation_error_message.merge!(@error_message) if @error_message.present?
  end

  def uniqueness_check(data, mod, uniq_columns, is_modified = false)
    data.each do |file_name, changes|
      changes = { title: [changes[:ancestor_data][:title], changes[:sandbox_data][:title]]} if is_modified && mod.eql?(BUSINESS_OBJECT_MODEL_SYM) && bo_title_modified?(changes)
      changes = handle_uniq_transformation(mod.to_s, changes, Account.current.id)
      uniq_column_hash = changes.select { |k, _| k.in?(uniq_columns) }
      next unless uniq_column_hash.present?
      file_id = get_id_from_file(file_name.to_s)
      if is_modified
        uniq_column_hash_miss = uniq_columns.select { |k| !changes.keys.include?(k) }
        record = get_model_class(mod.to_s).where(account_id: Account.current.id).find_by(id: file_id)
        if record.blank?
          handle_rec_deleted(mod, file_id)
          next
        end
        uniq_column_hash = alter_modified_data(uniq_column_hash,uniq_column_hash_miss,record)
        uniq_column_hash.each {|column, value| record.safe_send(:write_attribute, column, value) }
        @modified_map[file_id] = record  # newer record after modification
      end
      mod_name = mod.to_s.underscore
      # handle a case, when record is dependent on parent table and parent table ids got changed
      transform_dependent_ids(uniq_column_hash, mod_name, file_id) if %w(agent user_role itil/department_user agent_group).include?(mod_name)
      model_class = get_model_class(mod.to_s)
      if Workspace.multi_workspace_mode? && model_class.column_names.include?('workspace_id')
        matching_record = model_class.where(account_id: Account.current.id, workspace_id: Workspace.current.display_id).where(uniq_column_hash).first
      else
        matching_record = model_class.where(account_id: Account.current.id).where(uniq_column_hash).first
      end
      if matching_record.present?
        next unless is_record_modified?(matching_record, uniq_column_hash)
        # build unique hash - key as sandbox_record_id and value as prod_record_id
        @unique_hash[mod_name] ||= {}
        @unique_hash[mod_name][file_id] = matching_record.id
        mod = matching_record.type.to_sym if mod.to_s.eql?("Group")
        # The below handling is done, when uniq hash needs to be constructed even if unique user is not present in prod
        # ex case: User's email present as secondary email in prod account,
        # in this case all user related data from sandbox needs to ignored as email is already in use in prod
        if mod.to_s.eql?(USER_EMAIL_MODEL) && changes[:primary_role] && !matching_record.primary_role && @unique_hash.dig("user", changes[:user_id]).nil? && !is_modified
          @unique_hash.key?("user") ? (@unique_hash["user"][changes[:user_id]] = nil) : @unique_hash.merge!("user" => {changes[:user_id] => nil})
        end
        display_id = file_id
        display_id = is_modified ? changes[:sandbox_data][:display_id] : changes[:display_id] if mod.eql?(CATALOG_ITEM_MODEL.to_sym)
        log_uniq_err(mod, mod_name, matching_record, display_id)
      end
    end
  end

  def transform_dependent_ids(uniq_column_hash, mod_name, file_id = nil)
    if @unique_hash&.[]("user")&.key?(uniq_column_hash[:user_id])
      return  @unique_hash.key?("#{mod_name}") ? (@unique_hash["#{mod_name}"][file_id] = nil) : @unique_hash.merge!("#{mod_name}" => {file_id => nil}) if @unique_hash["user"][uniq_column_hash[:user_id]].nil?
      uniq_column_hash[:user_id] = @unique_hash["user"][uniq_column_hash[:user_id]]
    end
    uniq_column_hash[:role_id] = @unique_hash["role"][uniq_column_hash[:role_id]] if mod_name.eql?('user_role') && @unique_hash&.[]("role")&.[](uniq_column_hash[:role_id]).present?
  end

  # rubocop:disable Naming/PredicateName
  def is_record_modified?(matching_record, new_sb_data, lego_module = false)
    return unless @modified_map
    #check if the record is modified in prod and return if the record is not modified in prod
    new_prod_data = lego_module ? @modified_map[matching_record[:id]] : @modified_map[matching_record.id]
    return true unless new_prod_data

    old_length = new_sb_data.length
    if lego_module
      new_sb_data.select! { |key, value| value[1].eql?(new_prod_data[key]) }
    else
      new_sb_data.select! { |key, value| value == new_prod_data.safe_send(key) }
    end
    new_length = new_sb_data.length
    old_length == new_length
  end

  def handle_rec_deleted(mod, file_id)
    matching_record = nil
    prod_account = Account.current
    sandbox_account_id = prod_account.sandbox_account_id
    begin
      Sharding.select_sandbox_shard do
        Account.fetch_by_id(sandbox_account_id).make_current
        ActsAsTenant.current_tenant = Account.current
        matching_record = get_model_class(mod.to_s).where(account_id: sandbox_account_id).find_by(id: file_id)
      end
    rescue => e
      Rails.logger.info "Exception occured while getting data from sandbox when prod data is deleted exception #{e.message} bactrace #{e.backtrace} "
    ensure
      prod_account.make_current
      ActsAsTenant.current_tenant = Account.current
    end
    mod_name = mod.to_s.underscore
    @unique_hash[mod_name] ||= {}
    @unique_hash[mod_name][file_id] = file_id
    log_uniq_err(mod, mod_name, matching_record, file_id)
  end
  # rubocop:enable Naming/PredicateName

  def alter_modified_data(uniq_column_hash,uniq_column_hash_miss,record)
    modified_uniq_column_hash = {}
    uniq_column_hash.each do |key, val|
      modified_uniq_column_hash.store(key, val[1])
    end
    uniq_column_hash_miss.each do |key|
      modified_uniq_column_hash.store(key, record.safe_send(key))
    end
    modified_uniq_column_hash.store(:account_id, Account.current.id)
    modified_uniq_column_hash
  end

  def modified_lego_changes(data)
    modified_data = {}
    modified_data[:title] = [data[:ancestor_data][:title], data[:sandbox_data][:title]] if data.key?(:sandbox_data) && !(data[:sandbox_data][:title].eql?(data[:ancestor_data][:title]))
    prod_fields = ({}).tap { |h| data[:prod_data][:fields].each { |f| h[f[:label]] = f[:id] if !f[:name].to_sym.in?(BO_FIELDS_CONFLICT_IGNORE) } } if data.key?(:prod_data)
    sb_fields = ({}).tap { |h| data[:sandbox_data][:fields].each { |f| h[f[:label]] = f[:id] if !f[:name].to_sym.in?(BO_FIELDS_CONFLICT_IGNORE) } } if data.key?(:sandbox_data)
    common_field_names = ([]).tap { |unique| prod_fields.each { |key, value|  unique.push([key, key])if sb_fields.key?(key) && sb_fields[key] != value } }
    modified_data[:field_name] = common_field_names if common_field_names.present?
    modified_data
  end

  def lego_uniquness_check(data, mod, is_modified = false)
    data.each do |file_name, changes|
      uniq_columns = UNIQUE_MODEL_DATA[mod]
      changes = modified_lego_changes(changes) if is_modified
      uniq_column_hash = changes.select { |k, _| k.in?(uniq_columns) }
      next unless uniq_column_hash.present?
      file_id = get_id_from_file(file_name.to_s)
      if is_modified
        uniq_column_hash = uniq_column_hash.collect { |key, value| { key => value[1] } }.first
        entity_id = ActiveRecord::Base.const_get(mod.to_s).where(account_id: Account.current.id).find(file_id)&.lego_entity_id
        entity = JSON.parse(Lego::LegoEntity.find(entity_id).to_json).deep_symbolize_keys! if entity_id.present?
        @modified_map[entity[:id]] = entity if entity.present?
      end
      entity_id = ActiveRecord::Base.const_get(mod.to_s).where(uniq_column_hash).first&.lego_entity_id
      matching_lego_entity = JSON.parse(Lego::LegoEntity.find(entity_id).to_json).deep_symbolize_keys! if entity_id.present?
      if matching_lego_entity.present?
        next unless is_record_modified?(matching_lego_entity, uniq_column_hash, true)
        @error_message[mod.to_s.underscore] ||= {}
        @error_message[mod.to_s.underscore][:uniq_error] ||= []
        @error_message[mod.to_s.underscore][:uniq_error] << file_id
      end
    end
  end

  private

  def handle_uniq_transformation(mod, model_data, account_id)
    if mod.eql?(TICKET_FIELD_MODEL) || mod.eql?(TICKET_NESTED_MODEL)
      replace_accid_uniq_validation(model_data, account_id) if model_data[:flexifield_def_entry_id]
    elsif mod.eql?(ITIL_FIELD_MODEL) || mod.eql?(ITIL_NESTED_MODEL) || mod.eql?(CATALOG_ITEM_FIELD_MODEL)
      replace_accid_uniq_validation(model_data, account_id) if model_data[:name]
    end
    model_data
  end

  def replace_accid_uniq_validation(model_data, account_id)
    column = FIELD_NAME_COLUMN.to_sym
    original_value = model_data[column]
    return model_data if original_value.blank?
    col_items = original_value.split('_')[0..-2].push(account_id)
    transformed_value = col_items.join('_')
    model_data[column] = transformed_value
  end

  def log_uniq_err(mod, mod_name, matching_record, file_id)
    @error_message[mod_name] ||= {}
    if mod.eql?("Itil::DepartmentUser".to_sym)
      dept_id = matching_record.department_id
      @error_message[mod_name][:uniq_error] ||= {}
      @error_message[mod_name][:uniq_error][dept_id] ||= []
      @error_message[mod_name][:uniq_error][dept_id] << matching_record.user_id
    else
      record_id = file_id
      @error_message[mod_name][:uniq_error] ||= []
      @error_message[mod_name][:uniq_error] << record_id
    end
  end
end
