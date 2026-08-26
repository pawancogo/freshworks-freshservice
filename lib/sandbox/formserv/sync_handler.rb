module Sandbox::Formserv::SyncHandler

  include Sandbox::Constants
  include Sandbox::ModelConstants
  include Sandbox::Formserv::Utils

  def sync_formserv_table(table_association,table_data,operation,args={})
    @field_name_mapper_with_id = {}

    if operation.eql?(OPERATION_MODIFIED)
      handle_formserv_modification(table_association, table_data, args)
    elsif operation.eql?(OPERATION_ADDED)
      handle_formserv_addition(table_association, table_data)
    elsif operation.eql?(OPERATION_DELETED)
      handle_formserv_deletion(table_association, table_data)
    end
  end

  private

  def handle_formserv_deletion(table_association, field_ids)
    objects = ActiveRecord::Base.const_get(table_association).where(id: field_ids)
    objects.each { |object| object.fserv_form_delete if object.form_exists? }
    objects.delete_all
  end

  def handle_formserv_addition(table_association, table_data)
    return if SERVICE_FORM_MODEL.eql?(table_association) && !Thread.current[:account_clone] # To avoid form addition sync from sandbox to prod, for Task custom fields.
    table_data.deep_symbolize_keys!
    stringify_doc_field_placeholders(table_data)

    table_data[:fields].each do |field|
      store_field_sandbox_field_names(field)
      sanitize_field(field) unless Thread.current[:account_clone]
    end
    sandbox_pk = table_data[:id]
    table_data.delete(:display_id)

    if table_association.eql?(CATALOG_ITEM_MODEL) && Thread.current[:account_clone] && Thread.current[:clone_source_acc_id]
      handle_field_name(table_data, Thread.current[:clone_source_acc_id], Account.current.id)
    end

    model_name = table_association.eql?(SERVICE_FORM_MODEL) ? handle_service_form_model_class(table_data[:name]) : table_association
    object = ActiveRecord::Base.const_get(model_name).new(table_data)
    object.module_id = handle_service_form_module_id(object.name, model_name) if table_association.eql?(SERVICE_FORM_MODEL)
    if table_association.eql?(CATALOG_ITEM_MODEL) || table_association.eql?(DEPARTMENT_FORM_MODEL) || (table_association.eql?(SERVICE_FORM_MODEL) && Thread.current[:account_clone])
      object.created_at ||= Time.now.utc
      object.updated_at ||= Time.now.utc
    end
    # form create on formserv and set corresponding unique form id and version.
    response = object.send(:save_to_service)
    Rails.logger.info "Sandbox::Formserv Response account_id-#{Account.current&.id}, object Name = #{object&.name}, SB PK = #{sandbox_pk}, response = #{response}"
    object.service_form_id = response[:item][:docId]
    object.version = response[:item][:version]
    attrs_to_insert = object.attributes.except('id')
    insert_manager = Arel::InsertManager.new
    insert_manager.into(object.class.arel_table)
    insert_manager.insert(attrs_to_insert.map { |k, v| [object.class.arel_table[k], v] })
    object.id = object.class.connection.insert(insert_manager, nil, object.class.primary_key)
    object.send(:clear_form_cache) if object.is_a?(Itil::ItTaskForm)
    
    object.reload
    object.fields_initialize(false)
    object.include_fields
    prod_fields = object.send(:prepare_fields)
    update_service_catalog_field_mapper(prod_fields)

    @import_mapper_info[table_association.to_sym][sandbox_pk] = object.id
    update_cat_item_bo_lookup_mapping(object)
  end

  def handle_formserv_modification(table_association, table_data, args)

    if SERVICE_FORM_MODEL.eql?(table_association)
      object = ActiveRecord::Base.const_get(handle_service_form_model_class(table_data[:ancestor_data][:name])).find(args[:id])
    else
      object = ActiveRecord::Base.const_get(table_association).find(args[:id])
    end
    object.include_fields

    prod_fields = table_data[:prod_data].delete(:fields)
    ancestor_fields = table_data[:ancestor_data].delete(:fields)
    sandbox_fields = table_data[:sandbox_data].delete(:fields)

    prod_field_ids = prod_fields.map { |k| k[:id] }
    ancestor_field_ids = ancestor_fields.map { |k| k[:id] }
    sandbox_field_ids = sandbox_fields.map { |k| k[:id] }

    if table_association.eql?(CATALOG_ITEM_MODEL)
      @prod_fields_list = fetch_formserv_fields_list(object.fields)
      @sb_fields_list = fetch_sb_fields(sandbox_fields)
      @sb_deleted_fields_list = @prod_fields_list - @sb_fields_list
    else
      @prod_fields_list = @sb_fields_list = @sb_deleted_fields_list = []
    end
    deleted_field_ids = ancestor_field_ids - sandbox_field_ids
    filtered_deleted_fields = filter_deleted_fields(deleted_field_ids, prod_fields, ancestor_fields)
    soft_delete_fields(object, filtered_deleted_fields) if filtered_deleted_fields.present?
    
    created_field_ids = sandbox_field_ids - ancestor_field_ids
    if created_field_ids.present?
      sandbox_name_to_column_name_map = soft_create_fields(object, created_field_ids, sandbox_fields) 
    end

    common_field_ids = prod_field_ids & sandbox_field_ids
    if common_field_ids.present?
      destroyed_choices, updated_choices_hash = soft_update_fields(object, common_field_ids, sandbox_fields)
      #formserv perfer array position over position value in fields
      object.fields.sort! { |a,b| a.position <=>  b.position }
    end
    
    if FORMSERV_MODELS_WITH_SCHEMA.include?(table_association)
      object.assign_attributes(table_data[:sandbox_data])
      res = object.send(:save_to_service)
      Rails.logger.info("Sandbox Sync - Prod Account - #{Account.current.id} - Error in formserv response - #{res[:error]}") if res[:error]
      object.update_columns(object.attributes.slice(*object.changed))
    else
      object.save!
    end
    object.send(:clear_form_cache) if object.is_a?(Itil::ItTaskForm)
    
    post_sync_activities(object, filtered_deleted_fields, sandbox_name_to_column_name_map, table_association)
    if object.is_a?(Itil::ItTaskForm)
      sync_updated_choices(updated_choices_hash, object.taskable_type)
      hard_delete_choices(destroyed_choices)
    end
    update_cat_item_bo_lookup_mapping(object)
  end

  def update_cat_item_bo_lookup_mapping(cat_item_object)
    @cat_item_flds_with_bo_lookup ||= {}
    @cat_item_flds_with_bo_lookup[cat_item_object.id.to_s] =
      cat_item_object.fields.each_with_object([]) do |field, flds_with_bo_lkup|
        flds_with_bo_lkup.push(field.name) if field.field_options['bo_id'].present?
        next if field.fields.blank?
        field.fields.each do |sec_field|
          flds_with_bo_lkup.push(sec_field.name) if sec_field.field_options['bo_id'].present?
        end
      end
  end

  def fetch_formserv_fields_list(object_fields)
    @prod_fields_list ||= []
    object_fields.each do |field|
      @prod_fields_list << field.id
      fetch_formserv_fields_list(field.fields)
    end
    @prod_fields_list
  end

  def fetch_sb_fields(sandbox_fields)
    @sb_fields_list ||= []
    sandbox_fields.each do |sandbox_field|
      @sb_fields_list << sandbox_field[:id]
      if sandbox_field.dig(:fields).present?
        fetch_sb_fields(sandbox_field[:fields])
      end
    end
    @sb_fields_list
  end

  def soft_delete_fields(object, deleted_fields)
    deleted_fields.each do |deleted_field_hash|
      if object.is_a?(Catalog::Item)
        field_to_be_deleted = object.flat_fields.detect { |field_object| deleted_field_hash[:id].eql?(field_object.id) }
        next if field_to_be_deleted.blank?
        field_to_be_deleted.deleted = true
        # rand is added here to maintain uniqueness when fields are created again with the same name.
        uniq_identifier = "#{ITEM_FIELD_DELETED_IDENTIFIER}_#{rand(9999_9999)}"
        new_field_name = field_to_be_deleted.name.split('_').push(uniq_identifier).join('_') # to avoid error due to recreation of field with same name
        object.catalog_item_fields.where(name: field_to_be_deleted.name).update(name: new_field_name)
        field_to_be_deleted.name = new_field_name
      else
        object.delete_field(deleted_field_hash[:id], false)
      end
    end
  end

  def soft_create_fields(object, created_field_ids, sandbox_fields)
    sandbox_name_to_column_name_map = {}
    created_field_ids.each do |field_id|
      sandbox_field = sandbox_fields.detect { |f| f[:id].eql?(field_id) }
      if sandbox_field.present?
        store_field_sandbox_field_names(sandbox_field)
        sandbox_name_to_column_name_map[sandbox_field[:name]] = sandbox_field[:column_name]
        sanitize_field(sandbox_field)
        object.create_field(sandbox_field,false)
      end
    end
    sandbox_name_to_column_name_map
  end

  def soft_update_fields(object, common_field_ids, sandbox_fields)
    destroyed_choice_list = []
    modified_choice_hash = {}
    common_field_ids.each do |field_id|
      sandbox_field = sandbox_fields.detect { |f| f[:id].eql?(field_id) }
      prod_field = object.flat_fields.detect { |f| f.id.eql?(field_id) }
      set_prod_choice_id(prod_field.choices, sandbox_field[:choices])
      if object.is_a?(Catalog::Item) && (sandbox_field.dig(:field_options,:isSection) || prod_field.has_section?)
        prod_section_fields = prod_field.fields.collect(&:id)
        sandbox_section_fields = sandbox_field[:fields].map{ |k| k[:id] }
        handle_sec_field_choices(prod_section_fields & sandbox_section_fields, prod_field, sandbox_field)
        # new added fields
        created_section_fields = sandbox_section_fields - prod_section_fields
        sandbox_field[:fields].each do |section_field|
          sanitize_field(section_field) if created_section_fields.include?(section_field[:id])
        end

        # handle deleted fields
        deleted_section_fields = prod_section_fields - sandbox_section_fields
        deleted_section_fields.each do |field_id|
          next if !@prod_fields_list.nil? && @prod_fields_list.include?(field_id) && @sb_deleted_fields_list.exclude?(field_id)
          section_field = object.find_field_by(:id,field_id)
          section_field.deleted = true
          sandbox_field[:fields] << JSON.parse(section_field.to_json)
        end

      end
      if object.is_a?(Itil::ItTaskForm) && prod_field.type.eql?(Itil::ItTaskFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_dropdown])
        prod_field.choices.each do |choice|
          sandbox_choice = sandbox_field[:choices].detect { |x| x[:id].eql?(choice.id) }
          destroyed_choice_list << choice unless sandbox_choice
          # Handled for task custom status - task custom choices - can be cleaned after sandbox v3
          if prod_field.name.eql?(Task::Status::STATUS_FIELD_NAME) && sandbox_choice
            if choice.ola_timer_sndbx_updated?(sandbox_choice)
              modified_choice_hash[:ola_timer_update] ||= []
              modified_choice_hash[:ola_timer_update] << choice
            end

            if choice.label_state_sndbx_updated?(sandbox_choice)
              modified_choice_hash[:label_state_updated] ||= []
              modified_choice_hash[:label_state_updated] << choice
            end
          end
        end
      end
      sandbox_field.delete(:column_name) if object.is_a?(Itil::ItTaskForm) && Account.current.sandbox_v2? # meta 'column_name' is not allowed to be overwritten during updation
      prod_field.assign_choices([]) if prod_field
      object.update_field(field_id,sandbox_field,false) if sandbox_field.present?
    end
    return destroyed_choice_list, modified_choice_hash
  end

  def sync_updated_choices(choices_hash, taskable_type)
    return if choices_hash.blank?

    # central push for updated choices
    choices_hash[:label_state_updated].each do |choice|
      choice.central_v2_operation = :update
      choice.push_to_central_v2
    end if choices_hash[:label_state_updated]

    # update due by for ola updated choices
    SidekiqWorker.enqueue(Task::TaskOlaUpdate, {
      account_id: Account.current.id,
      taskable_type: taskable_type,
      updated_statuses: choices_hash[:ola_timer_update].map(&:id)
    }) if choices_hash[:ola_timer_update]
  end

  def hard_delete_choices(choices)
    choices.each do |choice|
      choice.push_to_central
      choice.clear_data_table
    end
  end

  def handle_sec_field_choices(common_section_field_ids, prod_field, sandbox_field)
    # can be removed after 6 months. #temp_code_for_choice_id
    common_section_field_ids.each do |section_field_id|
      sandbox_section_field = sandbox_field[:fields].detect { |f| f[:id].eql?(section_field_id) }
      prod_section_field = prod_field.fields.detect { |f| f.id.eql?(section_field_id) }
      set_prod_choice_id(prod_section_field.choices, sandbox_section_field[:choices])
    end
  end

  # can be removed after 6 months. (prod choices were not copied to sandbox)
  def set_prod_choice_id(prod_choices, sb_choices)
    # todo : field is deleted in prod and choice is updated for same field in sb
    prod_choices.each do |p_choice|
      sb_choices.each { |s_choice| s_choice[:id] = p_choice.id if s_choice[:value].eql?(p_choice.value) }
    end
  end

  def hard_delete_fields(table_association, deleted_fields, object = nil)
    deleted_fields.each  do |field|  
      hard_delete_form_field( table_association, {
        :column_name => field[:column_name],
        :field_id => field[:id]
      }, object)
    end
  end

  def hard_delete_form_field(table_association, args = {}, object = nil)
    case table_association
      when DEPARTMENT_FORM_MODEL
        DepartmentFormFieldData.update_all_in_batches("#{args["column_name"]}=null") if args["column_name"].present?
      when SERVICE_FORM_MODEL
        return unless object
        if IT_TASK_PARENT_MODULE.include?(object.module_id)
          args.merge!(mod: FormService::Constants::FORM_MODULES.key(object.module_id).to_s, klass: 'Itil::ItTaskFieldData', klass_text_field: 'Itil::ItTaskTextFieldData')
          SidekiqWorker.enqueue(FormservFields::NullifyFormservFieldValue, args)
        end
      else
        Rails.logger.info("=========>Table Association Mismatch during Hard Delete Form Field - #{table_association}  <=========")
    end
  end

  def post_sync_activities(object, deleted_fields, sandbox_name_to_column_name_map, table_association)
     # delete data of removed fields.
    if table_association.eql?(CATALOG_ITEM_MODEL)
      SidekiqWorker.enqueue(NullifyCustomFields::CatalogFormservDelete, {item_id: object.id} )
    else
      hard_delete_fields(table_association, deleted_fields, object) if deleted_fields.present?
    end
    
    # clear fields instance variable.
    object.fields_initialize(false)
    
    # get latest fields after save.
    object.include_fields
    prod_fields = object.send(:prepare_fields)

    update_service_catalog_field_mapper(prod_fields)

    sandbox_name_to_column_name_map.each do |key, value|
      prod_field = prod_fields.detect { |field| field["name"] == key }
      if prod_field
        @import_column_mapper[table_association] ||= {}
        @import_column_mapper[table_association][value.to_sym] = prod_field["column_name"].to_sym unless prod_field["type"] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
      end
    end
  end

  def sanitize_field(field)
    if field[:name].present?
      field[:name] = transform_name(field[:name], Account.current.sandbox_account_id, Account.current.id)
    elsif field[:label].present? && field[:type] != Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text]
      Rails.logger.info('stale code, non content field')
      field[:name] = "cf_#{field[:label].parameterize('_')}_#{Account.current.id}"
    elsif field[:type] == Catalog::ItemFormField::LEGACY_FIELD_TYPE_KEYS_BY_TOKEN[:custom_static_rich_text] && field[:field_options][:content_name].present?
      Rails.logger.info('stale code, content field')
      field[:name] = "cf_#{field[:field_options][:content_name].parameterize('_')}_#{Account.current.id}"
    else
      Rails.logger.info('stale code, sanitize else case')
      field.delete(:name)
    end
    field.delete(:account_id)
    field.delete(:column_name) if !@prod_fields_list.nil? && @prod_fields_list.exclude?(field[:id])
    sanitize_choices(field[:choices]) if field[:choices].present?
    if field.dig(:field_options, :dependent).to_s.to_bool
      field[:fields].each do |nested_field|
        sanitize_field(nested_field)
      end
    end
    if field.dig(:field_options, :isSection)
      field[:fields].each do |section_field|
        sanitize_field(section_field)
      end
    end
  end

  def sanitize_choices(choices)
    choices.each do |choice|
      choice.delete(:account_id)
    end
  end

  def store_field_sandbox_field_names(sandbox_field)
    @field_name_mapper_with_id[sandbox_field[:id]] = sandbox_field[:name]
    if sandbox_field.dig(:field_options, :dependent).to_s.to_bool
      sandbox_field[:fields].each do |nested_field|
        store_field_sandbox_field_names(nested_field)
      end
    end
    if sandbox_field.dig(:field_options, :isSection)
      sandbox_field[:fields].each do |section_field|
        store_field_sandbox_field_names(section_field)
      end
    end
  end


  def update_service_catalog_field_mapper(prod_fields)
    prod_fields.each do |field|
      if @field_name_mapper_with_id[field["id"]]
        @service_catalog_field_name_mapper[@field_name_mapper_with_id[field["id"]]] = field["name"]
        if field.dig("field_options", "dependent").to_s.to_bool
          update_service_catalog_field_mapper(field["fields"]) if field["fields"].present?
        end
      end
    end
  end

  def handle_service_form_module_id(form_name, model_klass)
    FormService::Constants::FORM_MODULES[(form_name.split(' ').first.downcase + '_task').to_sym] if model_klass.eql?(IT_TASK_FORM_MODEL)
  end

  def handle_service_form_model_class(service_form_name)
    case service_form_name.parameterize.underscore.to_sym
    when :ticket_task_form, :problem_task_form, :change_task_form, :release_task_form
      return IT_TASK_FORM_MODEL
    else
      return SERVICE_FORM_MODEL
    end
  end
end
