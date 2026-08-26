module Sandbox::Handler::DiffDecorator
  include Sandbox::Constants
  include Sandbox::Utils
  include Sandbox::TableInfo
  include Sandbox::Helper::CmdbHelper
  include Sandbox::ModelConstants

  DIFF_TEMPLATE_MAP = {
      :user => Sandbox::Decorator::UserTemplate,
      :agent => Sandbox::Decorator::UserTemplate,
      workspace_privilege: Sandbox::Decorator::UserTemplate,
      :role => Sandbox::Decorator::RoleTemplate,
      :group => Sandbox::Decorator::GroupTemplate,
      ITIL_FIELD_MODEL.underscore.to_sym => Sandbox::Decorator::FieldMarkupTemplate,
      TICKET_SOURCE_MODEL.underscore.to_sym => Sandbox::Decorator::TicketSourceTemplate,
      HELPDESK_SECTION_MODEL.underscore.to_sym => Sandbox::Decorator::FieldMarkupTemplate,
      DEPARTMENT_FORM_SYMBOL => Sandbox::Decorator::DepartmentFormTemplate,
      CATALOG_ITEM_SYMBOL => Sandbox::Decorator::CatalogItemTemplate,
      ITIL_DEPARTMENT_SYMBOL => Sandbox::Decorator::ItilDepartmentTemplate,
      CMDB_CI_TYPE_SYMBOL => Sandbox::Decorator::CmdbCiTypeTemplate,
      :"state_machine/state_flow" => Sandbox::Decorator::StateFlowTemplate,
      :"workflow/wf_base" => Sandbox::Decorator::WorkflowTemplate,
      :"workflow/workflow_node" => Sandbox::Decorator::WorkflowTemplate,
      OBJECT_RECORDS_UNDERSCORE => Sandbox::Decorator::BusinessObjectTemplate,
      BUSINESS_OBEJCT_UNDERSCORE => Sandbox::Decorator::BusinessObjectTemplate,
      TICKET_FIELD_MODEL.underscore.to_sym => Sandbox::Decorator::FieldMarkupTemplate,
      SERVICE_FORM_SYMBOL => Sandbox::Decorator::ServiceFormTemplate,
      CMDB_CONFIG_ITEM_SYMBOL => Sandbox::Decorator::CmdbConfigItemTemplate,
      document_template: Sandbox::Decorator::DocumentTemplate
  }

  REMOVABLE_MODULES = [:"features/feature", :day_pass_config, FLEXI_FIELD_DEF_MODEL.underscore.to_sym, :"catalog/item_field", :"catalog/nested_field", :"catalog/item_picklist_value"]

  CHILD_TEMPLATE_MAP = {
      CONTACT_FIELD_DATA_MODEL.underscore.to_sym => Sandbox::Decorator::UserFieldDataTemplate
  }

  def decorate_diff_content(diff)
    return diff if diff.key?(:status) && diff.value?('diff_queued'.freeze)
    REMOVABLE_MODULES.each{|item| diff.delete(item)}
    @parent_hash = build_parent_hash.map { |parent, child| [parent.underscore, child.underscore] }.to_h
    @ci_type_map = ci_type_mapper(diff)
    mapper_data = get_mapper_data(diff)
    create_parent_details(diff)
    decorate_diff_details(diff)
    DIFF_TEMPLATE_MAP.each do |model, klass|
      next unless diff[model].present?
      template_class = klass.new
      template_class.instance_variable_set(:@mapper_data, mapper_data)
      template_class.instance_variable_set(:@field_model, model)
      template_class.decorate_data(diff)
    end
    mapper_data[:conflict_mapper].deep_merge!(conflict_mapper(diff))
    cleanup_empty_values(diff)
    rearrange_keys_for_sidebar(diff)
    remove_workspace_privilege_diff(diff)
    {diff_content: diff, mapper_data: mapper_data}
  end

  def remove_workspace_privilege_diff(diff)
    return diff if diff.blank? || diff[:workspace_privilege].blank?
    diff.except!(:workspace_privilege)
  end

  def rearrange_keys_for_sidebar(diff)
    if diff[CATALOG_CATEGORY_SYMBOL]
      diff[:service_catalog] ||= {}
      diff[:service_catalog][CATALOG_CATEGORY_SYMBOL] = diff.delete(CATALOG_CATEGORY_SYMBOL)
    end
    if diff[CATALOG_ITEM_SYMBOL]
      diff[:service_catalog] ||= {}
      diff[:service_catalog][CATALOG_ITEM_SYMBOL] = diff.delete(CATALOG_ITEM_SYMBOL)
    end
  end

  def decorate_diff_details(diff)
    diff.each do |mod, detail|
      class_name = mod.to_s.camelize
      handle_column_removal(detail, DECORATOR_REMOVAL_MAP[class_name],class_name) if DECORATOR_REMOVAL_MAP[class_name].present?
      handle_parent_child_nest(diff, mod) unless mod.eql?(:agent)
    end
  end

  def handle_column_removal(detail, column_names, class_name)
    detail.each do |operation, changes|
      changes.each do |record, data|
        if FORMSERV_MODELS.include?(class_name) && (operation.eql?(OPERATION_MODIFIED) || operation.eql?(OPERATION_CONFLICT))
          data.each do |key, item|
            next if item.nil?
            item.delete_if { |key, value| column_names.include?(key.to_sym) }
          end
        else
          data.delete_if  { |key, value| column_names.include?(key.to_sym) }
        end
      end
    end
  end


  def handle_parent_child_nest(diff, model)
    parent_name = @parent_hash[model.to_s]
    return unless parent_name.present?
    parent = parent_name.to_sym
    nest_child_under_parent(diff, model, parent)
  end

  def nest_child_under_parent(diff, child, parent)
    parent_info = diff[parent]
    parent_info = diff[@parent_hash[parent.to_s].to_sym] if (SUPER_PARENT_DEPENDENCIES.values.flatten << CMDB_CI_TYPE_FIELD_MODEL).include?(parent.to_s.camelize)
    child_info = diff.delete(child)
    diff_map = {}.tap{|h| parent_info.each{|k,v| v.keys.each{|a| h[get_parent_id_from_file(a.to_s)] = k }}}
    decorator = CHILD_TEMPLATE_MAP[child].new if CHILD_TEMPLATE_MAP[child]
    child_info.each do |operation, file_info|
      file_info.each do |file_name, data|
        decorator.decorate_data(data) if decorator
        parent_file_id = get_parent_id_from_file(file_name.to_s)
        file_id = get_id_from_file(file_name.to_s)
        parent_file_name = "#{parent_file_id}.txt".to_sym
        parent_operation = (diff_map[parent_file_id] || (operation if operation.eql?(OPERATION_CONFLICT)) || (OPERATION_CONFLICT if Account.current.v2_prod?) || OPERATION_MODIFIED).to_sym
        parent_info[parent_operation] ||= {}
        parent_info[parent_operation][parent_file_name] ||= {}
        parent_info[parent_operation][parent_file_name][child] ||= {}
        parent_info[parent_operation][parent_file_name][child][operation] ||= {}
        parent_info[parent_operation][parent_file_name][child][operation]["#{file_id}.txt".to_sym] = data
      end
    end
  end

  def add_workflow_status
    hash = {}
    Workflow::STATES.each do |name, id|
      hash[id] = I18n.t("admin.workflow.#{name}")
    end
    {:workflow_states => hash}
  end

  def add_workspace_names
    hash = {}
    Account.current.workspaces.each do |ws|
      hash[ws.display_id] = ws.name
    end
    {workspaces: hash}
  end

  def get_mapper_data(diff)
    object_hash = Hash.new{|h,k| h[k]=Hash.new(&h.default_proc) }
    conflict_hash = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
    diff.each do |mod, detail|
      unless PK_LESS_MODEL_CONFIG.key?(mod.to_s.camelize.to_sym)
        parent_id_list = []
        file_id_list = []
        additional_id_list = []
        contact_field_name_list = []
        detail.each do |operation, detail|
          detail.each do |file_name, changes|
            if operation == :conflict || operation == :sync_error
              changes.each do |column, _column_change|
                conflict_hash[mod][file_name][column] = nil
              end
            end
            contact_field_name_list << changes.keys if mod.eql?(CONTACT_FIELD_DATA_MODEL.underscore.to_sym)
            file_name = file_name.to_s
            file_id_list << get_id_from_file(file_name)
            parent_id_list << get_parent_id_from_file(file_name)
            if mod.eql?(CATALOG_ADDITIONAL_ITEM_SYMBOL)
              if Account.current.v2_prod?
                catalog_item_id = operation.eql?(OPERATION_CONFLICT) ? get_additional_item_data(get_id_from_file(file_name.to_s), :additional_item_id) : changes[:additional_item_id]
              else
                catalog_item_id = operation.eql?(OPERATION_MODIFIED) ? get_additional_item_data(get_id_from_file(file_name.to_s), :additional_item_id) : changes[:additional_item_id]
              end
              changes[:item_display_id] = get_catalog_item_display_id(catalog_item_id)
              parent_id_list <<  catalog_item_id
            end
            if mod.eql?(CATALOG_ITEM_SYMBOL) && ( changes.dig(:sandbox_data,:category_id) !=  changes.dig(:prod_data,:category_id) )
              parent_id_list << changes[:sandbox_data][:category_id]
              parent_id_list << changes[:prod_data][:category_id]
            end
            additional_id_list << changes[:user_id] if mod.eql?(ITIL_DEPARTMENT_USERS_SYMBOL) || mod.eql?(:workspace_privilege)
          end
        end
        fill_mapper_data(mod, file_id_list, object_hash) unless OBJECT_RECORDS_UNDERSCORE.eql?(mod)
        fill_mapper_data(@parent_hash[mod.to_s].to_sym, parent_id_list, object_hash) if @parent_hash[mod.to_s]
        if @parent_hash[mod.to_s].eql?(CMDB_CI_TYPE_FIELD_MODEL.underscore)
          ci_type_id_list = parent_id_list.uniq.map { |id| @ci_type_map[id.to_s] }
          fill_mapper_data(CMDB_CI_TYPE_SYMBOL, ci_type_id_list, object_hash)
        end
        fill_mapper_data(BUSINESS_OBEJCT_UNDERSCORE, parent_id_list, object_hash) if mod.eql?(OBJECT_RECORDS_UNDERSCORE)
        fill_mapper_data(CMDB_CI_TYPE_SYMBOL, get_modified_workflow_ci_types(diff), object_hash) if mod.eql?(WORKFLOW_SYMBOL)
        fill_mapper_data(ITIL_VENDOR_MODEL.underscore.to_sym, get_associated_vendor_ids(diff), object_hash) if mod.eql?(ITIL_PRODUCT_VENDOR_SYMBOL)
        fill_mapper_data(CATALOG_ITEM_SYMBOL, parent_id_list, object_hash) if mod.eql?(CATALOG_ADDITIONAL_ITEM_SYMBOL) && parent_id_list.present?
        fill_mapper_data(CATALOG_CATEGORY_SYMBOL, parent_id_list, object_hash) if mod.eql?(CATALOG_ITEM_SYMBOL) && parent_id_list.present?
        fill_mapper_data(:user, additional_id_list, object_hash) if mod.eql?(ITIL_DEPARTMENT_USERS_SYMBOL) || mod.eql?(:workspace_privilege)
        fill_mapper_data(CONTACT_FIELD_MODEL.underscore.to_sym, contact_field_name_list.flatten.uniq, object_hash, :column_name) if contact_field_name_list.present?
        object_hash[mod].merge!(get_state_flow_status_mapper) if mod.eql?(STATE_FLOW_SYMBOL)
      end
      get_nest_name_hash(mod, detail, object_hash)
    end
    object_hash.merge!(add_workflow_status)
    object_hash.merge!(add_workspace_names)
    object_hash.merge!({:model_constants => MODEL_CONSTANTS_FOR_MAPPER})
    object_hash.merge!({conflict_mapper: conflict_hash})
    object_hash
  end

  def get_nest_name_hash(mod, details, object_hash)
    mod_name = mod.to_s.camelize
    return unless TABLE_DEPENDENCY[mod_name]
    dependencies = TABLE_DEPENDENCY[mod_name].invert.deep_symbolize_keys
    details.each do |operation, detail|
      # next if operation.eql?(OPERATION_DELETED)
      detail.values.each do |changes|
        resolvable = dependencies.keys & changes.keys
        resolvable.each do |key|
          module_name = dependencies[key]
          mod = module_name.underscore.to_sym
          diff_info = object_hash[mod] || {}
          model = get_model_class(module_name)
          column_name = get_column_name(module_name)
          if changes[key].is_a?(Array)
            old_value = changes[key].first
            new_value = changes[key].last
            diff_info[old_value] = model.where(id: old_value).first.try(column_name)
            diff_info[new_value] = model.where(id: new_value).first.try(column_name)
          else
            diff_info[changes[key]] = model.where(id: changes[key]).first.try(column_name)
          end
          object_hash[mod] = diff_info
        end
      end
    end
  end

  def fill_mapper_data(mod, file_id_list, object_hash, query_param = :id)
    name_map = {}
    object_mapper_map = {}
    display_id_mapper = {}
    model_name = mod.to_s.camelize
    model = get_model_class(model_name)
    column_name = get_column_name(model_name)
    matching_records = model.where(query_param => file_id_list)
    matching_records.each do |record|
      key = mod.eql?(CATALOG_ITEM_SYMBOL) ? record.display_id : record.id
      display_id_mapper[record.display_id] = record.id if mod.eql?(CATALOG_ITEM_SYMBOL)
      name_map[key] = model_name.in?(DATA_COLUMN_MODEL_LIST) ? column_name : record.try(column_name)
      object_mapper_map[key] = Workflow::WF_MODULES_LIST_INVERTED[record.try(:module_id)] if mod.eql?(WORKFLOW_SYMBOL)
      object_mapper_map[key] = BusinessRules::Constants::MODULE_TYPE.invert[record.try(:module_type)].to_s if mod.eql?(BUSINESS_RULE_SYMBOL)
      object_mapper_map[key] = record.try(:parent_entity) if mod.eql?(HELPDESK_SLA_POLICY_SYMBOL)
      object_mapper_map["#{record.item_id}_#{record.additional_item_id}"] = record.id if mod.eql?(CATALOG_ADDITIONAL_ITEM_SYMBOL)
    end
    add_reporting_manager_mapper(name_map, file_id_list, column_name) if mod.eql?(CONTACT_FIELD_MODEL.underscore.to_sym)
    object_hash[:display_id_mapper][mod].merge!(display_id_mapper) if display_id_mapper.present?
    object_hash[mod].present? ? object_hash[mod].merge!(name_map) : (object_hash[mod] = name_map)
    object_mapper_map.present? && object_hash[:mod_map][mod].present? ? object_hash[:mod_map][mod].merge!(object_mapper_map) : (object_hash[:mod_map][mod] = object_mapper_map)
  end

  def add_reporting_manager_mapper(name_map, file_id_list, column_name)
    return unless file_id_list.include?(ContactFieldData.reporting_manager)
    reporting_manager_field = Account.current.contact_form.fields.find_by(name: 'reporting_manager')
    name_map.merge!({ reporting_manager_field.id => reporting_manager_field.try(column_name) }) if reporting_manager_field
  end

  def process_item_changes(mod, diff, &block)
    diff[mod].each do |type, details|
      details.each do |record, changes|
        yield changes
      end
    end
  end

  def cleanup_empty_values(item)
    if item.is_a?(Hash)
      item.each do |key, value|
        cleanup_empty_values(value)
        next if key.in?([:valid_sync_error, :"configs.doc_field_mapping", :"configs.signature_list", :e_signature_configs])
        item.delete(key) and next unless value.present?
      end
    end
  end

  def get_column_name(model_name)
    if DATA_COLUMN_MODEL_LIST.include?(model_name)
      column_name = DATA_MODEL_COLUMN_MAPPER[model_name]
    elsif LABEL_MODEL_LIST.include?(model_name)
      column_name = :label
    elsif VALUE_COLUMN_MODELS.include?(model_name)
      column_name = :value
    elsif WORKFLOW_MODEL.eql?(model_name)
      column_name = :transformed_name
    elsif BUSINESS_OBJECT_MODEL.eql?(model_name)
      column_name = :title
    else
      column_name = :name
    end
    column_name
  end

  def create_parent_details(diff)
    TABLE_ORDER.keys.each do |parent_mod|
      diff[parent_mod.underscore.to_sym] ||= {}
    end
    diff[:agent] ||= {} if diff[:user].present? || diff[:user_role].present? || diff[:user_email].present? || diff[:contact_field_data].present?
    diff[:"itil/cab"] ||= {} if diff[:group].present? || diff[:agent_group].present?
    if diff[ITIL_FIELD_MODEL.underscore.to_sym].present? || diff[ITIL_PL_MODEL.underscore.to_sym].present? || diff[ITIL_STATUS_MODEL.underscore.to_sym].present?
      diff[ITIL_CHANGE_MODEL.underscore.to_sym] ||= {}
      diff[ITIL_PROBLEM_MODEL.underscore.to_sym] ||= {}
      diff[ITIL_RELEASE_MODEL.underscore.to_sym] ||= {}
    end
    diff[TICKET_FIELD_MODEL.underscore.to_sym] ||= {}  if diff[HELPDESK_SECTION_MODEL.underscore.to_sym].present?
  end

  def get_state_flow_status_mapper
    {status: { 1=> I18n.t("js_translations.sandbox.change_lifecycle.draft"), 2 => I18n.t("js_translations.sandbox.change_lifecycle.inactive"), 3 => I18n.t("js_translations.sandbox.change_lifecycle.published"), 4 => I18n.t("js_translations.sandbox.change_lifecycle.archive")},
    state: get_itil_status_name}
  end

  def conflict_mapper(diff)
    conflict_hash = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
    diff.each do |mod, detail|
      next unless detail[:conflict].present?
      detail[:conflict].each do |file_name, changes|
        conflict_hash[mod] ||= {}
        conflict_hash[mod][file_name] ||= {}
        changes.each do |column, _column_change|
          conflict_hash[mod][file_name][column] = nil
        end
      end
    end
    conflict_hash
  end
end
