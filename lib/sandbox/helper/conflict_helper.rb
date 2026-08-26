# frozen_string_literal: true

module Sandbox::Helper::ConflictHelper
  include Sandbox::Helper::ConflictFormservHelper
  include Sandbox::Helper::ConflictParser
  include Sandbox::Helper::ConflictUtil
  include Sandbox::Helper::SyncErrorHelper
  include Sandbox::Helper::TicketFieldsHelper
  include Sandbox::Helper::UnresolvedConflict

  # rubocop:disable Metrics/AbcSize
  def handle_conflict(args)
    conflict_hash = parse_conflict_data(args[:conflict_data])
    reorder_conflict_hash(conflict_hash)
    prod_account_id = args[:prod_account_id]
    # Need clean since diff_data is moved as instance variable
    ui_diff_conflict_mapper = @ui_diff_data[:mapper_data][:conflict_mapper]
    conflict_hash.each do |_module_type, conflict_data|
      conflict_data.each do |mod_name, resolve_config|
        module_name = handle_model_name(mod_name)
        child_mod_name = child_mod_name(mod_name)
        ui_service_form_name(mod_name) if module_name.eql?('service_form')
        conflict_mapper = {}
        if diff_data.key?(module_name) || diff_data.key?(child_mod_name)
          if FORMSERV_MODULES.include?(module_name)
            conflict_mapper = ui_diff_conflict_mapper[module_name.to_sym]
            conflict_mapper ||= ui_diff_conflict_mapper[module_name.to_sym] = {}
            handle_formserv_module(diff_data, resolve_config, module_name, conflict_mapper)
          else
            conflict_mapper = ui_diff_conflict_mapper[mod_name.to_sym]
            resolve_config = parse_resolve_config(resolve_config) if mod_name == 'helpdesk/ticket_source' && Account.current.v2_prod?
            handle_general_module(diff_data, resolve_config, mod_name, module_name, conflict_mapper)
          end
          diff_data.delete(module_name) if diff_data[module_name].blank?
        end
        diff_data[mod_name] = handle_module_conflict(diff_data[mod_name], resolve_config, conflict_mapper, mod_name.to_sym) if mod_name == AGENT_MODEL.downcase && diff_data.dig(mod_name, :conflict).present?
        diff_data.delete(mod_name) if diff_data[mod_name].blank?
      end
    end
    sync_source_selection(ui_diff_conflict_mapper, diff_data)
  end

  private


  # This is to ensure the order of the hash
  def reorder_conflict_hash(conflict_hash)
    return conflict_hash unless Account.current.v2_prod?
    return conflict_hash if conflict_hash[:parent].blank?
    service_catalog = conflict_hash[:parent].delete('service_catalog')
    catalog_item = conflict_hash[:parent].delete(CATALOG_ITEM_SYMBOL.to_s)
    conflict_hash[:parent]['service_catalog'] = service_catalog if service_catalog.present?
    conflict_hash[:parent][CATALOG_ITEM_SYMBOL.to_s] = catalog_item if catalog_item.present?
    conflict_hash
  end

  def handle_formserv_module(diff_data, resolve_config, module_name, conflict_mapper)
    diff_conflict = diff_data[module_name] || {}
    diff_field_data = diff_data[CATALOG_ITEM_FIELD_SYMBOL.to_s] if diff_data.dig(CATALOG_ITEM_FIELD_SYMBOL.to_s, :conflict) && module_name == CATALOG_ITEM_SYMBOL.to_s
    diff_data[module_name] = handle_formserv_module_conflict(diff_conflict, resolve_config, module_name, conflict_mapper, diff_field_data)
    diff_data[CATALOG_ITEM_FIELD_SYMBOL.to_s] = handle_formserv_field_diff(diff_field_data, conflict_mapper) if diff_field_data
    diff_data[LEGO_RECORD.to_s] = handle_lego_record_conflict_v2(diff_data[LEGO_RECORD.to_s], resolve_config, conflict_mapper) if module_name = 'itil/business_object' && diff_data.dig(LEGO_RECORD.to_s, :conflict)
    diff_data[CATALOG_ITEM_VISIBILTY_MODEL.underscore] = handle_visibility_diff(diff_data[CATALOG_ITEM_VISIBILTY_MODEL.underscore], conflict_mapper) if diff_data[CATALOG_ITEM_VISIBILTY_MODEL.underscore].present?
  end

  def handle_general_module(diff_data, resolve_config, mod_name, module_name, conflict_mapper)
    handle_field_conflict(diff_data, resolve_config, mod_name, conflict_mapper)
    diff_conflict = diff_data[module_name] || diff_data[mod_name]
    conflict_key = diff_data[module_name].blank? ? mod_name : module_name
    return if diff_conflict.blank?
    diff_data[conflict_key] = handle_module_conflict(diff_conflict, resolve_config, conflict_mapper, mod_name.to_sym) if diff_conflict[:conflict].present?
    handle_module_sync_error(diff_data, resolve_config, conflict_mapper, module_name) if diff_conflict[:sync_error].present?
    delete_from_mapping_table(diff_data, diff_data[module_name], DEPENDENCY_CONSTANT[mod_name.to_sym]) if Account.current.v2_prod? && (mod_name == 'helpdesk/ticket_field' || mod_name == 'itil/custom_form_field')
    diff_data
  end

  def handle_field_conflict(diff_data, resolve_config, mod_name, conflict_mapper)
    handle_department_field_conflict(conflict_mapper, diff_data['department_form_field_data'], resolve_config) if mod_name == 'itil/department' && diff_data.dig('department_form_field_data', :conflict)
    handle_contact_field_conflict(conflict_mapper, diff_data['contact_field_data'], resolve_config) if mod_name == 'contact_field_data' && diff_data.dig('contact_field_data', :conflict)
  end

  def handle_module_conflict(diff_conflict, resolve_config, conflict_mapper, mod_name)
    return handle_module_conflict_v2(diff_conflict, resolve_config, conflict_mapper, mod_name) if Account.current.v2_prod?
    resolve_config.each do |id, column_configs|
      column_configs.each do |col_name, sync_source|
        system_diff_id =  system_diff_id(mod_name, id, col_name)
        if diff_conflict[:conflict].present? && diff_conflict[:conflict]["#{system_diff_id}.txt"].present? && conflict_mapper[:"#{id}.txt"][col_name].blank?
          if sync_source == 'sandbox'
            diff_conflict = handle_sandbox_source(diff_conflict, system_diff_id, col_name.to_sym)
          else
            diff_conflict = handle_prod_source(diff_conflict, system_diff_id, col_name.to_sym)
          end
          delete_ignorable_conflict(diff_conflict, mod_name, system_diff_id, col_name.to_sym, sync_source)
          conflict_mapper[:"#{id}.txt"][col_name] = sync_source
        end
        ignore_position_conflict(diff_conflict, mod_name, system_diff_id, conflict_mapper)
      end
    end
    diff_conflict
  end

  def handle_module_conflict_v2(diff_conflict, resolve_config, conflict_mapper, mod_name)
    resolve_config.each do |id, column_configs|
      column_configs[:name] = column_configs[:deleted] if mod_name == :'helpdesk/sla_policy' && column_configs.key?(:deleted)
      column_configs.each do |col_name, sync_source|
        system_diff_id =  system_diff_id(mod_name, id, col_name)
        system_diff_ids = system_diff_id.to_s.end_with?("_") ? fetch_child_system_diff_ids(diff_conflict, system_diff_id) : Array(system_diff_id)
        system_diff_ids.each do |system_diff_id|
          config_id = id.end_with?("_") ? system_diff_id : id
          compute_module_conflict(diff_conflict, resolve_config, conflict_mapper, mod_name, sync_source, system_diff_id, col_name, config_id)
          ignore_position_conflict(diff_conflict, mod_name, system_diff_id, conflict_mapper)
        end
      end
    end
    diff_conflict
  end

  def compute_module_conflict(diff_conflict, resolve_config, conflict_mapper, mod_name, sync_source, system_diff_id, col_name, id)
    return if diff_conflict[:conflict].blank? || diff_conflict[:conflict]["#{system_diff_id}.txt"].blank?
    return if col_name != :sla_targets && conflict_mapper[:"#{id}.txt"][col_name].present?
    cols = fetch_column_name(mod_name, col_name, id, conflict_mapper)
    cols.each do |col|
      if diff_conflict[:conflict].present? && diff_conflict[:conflict]["#{system_diff_id}.txt"].present?
        if Account.current.v2_prod? && mod_name.to_s.in?(ID_BASED_RESOLUTION)
          diff_conflict[:modified] ||= {}
          conflict_data = diff_conflict[:conflict].delete("#{system_diff_id}.txt")
          diff_conflict[:modified]["#{system_diff_id}.txt"] = conflict_data if sync_source == 'sandbox'
        elsif sync_source == 'sandbox'
          diff_conflict = handle_sandbox_source(diff_conflict, system_diff_id, col.to_sym)
        else
          diff_conflict = handle_prod_source(diff_conflict, system_diff_id, col.to_sym)
        end
      end
      delete_ignorable_conflict(diff_conflict, mod_name, system_diff_id, col.to_sym, sync_source)
      conflict_mapper[:"#{id}.txt"][col] = sync_source
    end
  end

  def handle_module_sync_error(diff_data, resolve_config, conflict_mapper, module_name)
    resolve_config.each do |id, column_configs|
      column_configs.each do |_col_name, sync_source|
        handle_sync_error(diff_data, id, sync_source, conflict_mapper, module_name)
      end
    end
    diff_data
  end

  def system_diff_id(mod_name, id, col_name)
    return id unless mod_name.in?(PARENT_MOD_COL)
    return @ui_diff_data.dig(:diff_content, mod_name, :conflict, "#{id}.txt".to_sym, PARENT_MOD_COL[mod_name]) unless [:signature_html, :occasional].include?(col_name) && mod_name == AGENT_MODEL.downcase.to_sym
    agent_name = @ui_diff_data.dig(:mapper_data, :agent, id.to_i)
    parent_mapper = @ui_diff_data.dig(:mapper_data, :user) if agent_name.present?
    parent_mapper_by_value = parent_mapper.invert if parent_mapper.present?
    return "#{parent_mapper_by_value[agent_name]}_#{id}" if parent_mapper_by_value.present?
  end

  def delete_ignorable_conflict(diff_conflict, mod_name, id, col_name, sync_source)
    col_name = IGNORABLE_COLUMN_DIFF[mod_name]
    return diff_conflict unless col_name.present?
    return diff_conflict unless diff_conflict.dig(:conflict, "#{id}.txt", col_name).present?
    if sync_source == 'sandbox'
      diff_conflict = handle_sandbox_source(diff_conflict, id, col_name)
    else
      diff_conflict = handle_prod_source(diff_conflict, id, col_name)
    end
    diff_conflict
  end

  def ignore_position_conflict(diff_conflict, mod_name, id, conflict_mapper)
    return diff_conflict unless diff_conflict.dig(:conflict, "#{id}.txt", :position).present?
    diff_conflict = handle_sandbox_source(diff_conflict, id, :position)
    conflict_mapper[:"#{id}.txt"][:position] = 'sandbox'
    diff_conflict
  end

  def ui_service_form_name(ui_mod_name = nil)
    return @ui_service_form unless ui_mod_name
    @ui_service_form = ui_mod_name
  end

  # rubocop:disable Metrics/AbcSize
  def handle_department_field_conflict(conflict_mapper, diff_conflict, resolve_config)
    resolve_config.each do |id, column_configs|
      field_data_id = DepartmentFormFieldData.where(account_id: Account.current.id, department_id: id).ids.first
      system_diff_id = "#{id}_#{field_data_id}"
      column_configs.each do |col_name, sync_source|
        col_name = col_name.to_s.gsub('_', ' ')
        cust_field_name = Account.current.department_form_from_cache.custom_fields.detect { |k| k.label == col_name }&.column_name
        if diff_conflict[:conflict].present? && diff_conflict[:conflict]["#{system_diff_id}.txt"].present? && conflict_mapper[:"#{id}.txt"][col_name].blank? && cust_field_name.present?
          if sync_source == 'sandbox'
            diff_conflict = handle_sandbox_source(diff_conflict, system_diff_id, cust_field_name.to_sym)
          else
            diff_conflict = handle_prod_source(diff_conflict, system_diff_id, cust_field_name.to_sym)
          end
          conflict_mapper[:"#{id}.txt"][col_name] = sync_source
        end
      end
    end
  end

  def handle_contact_field_conflict(conflict_mapper, diff_conflict, resolve_config)
    resolve_config.each do |id, column_configs|
      column_configs.each do |col_name, sync_source|
        system_diff_id =  system_diff_id('contact_field_data', id, col_name)
        cust_field_name = Account.current.contact_form.fields.detect { |k| k.id.to_s.eql?(col_name.to_s) }&.column_name
        if diff_conflict[:conflict].present? && cust_field_name.present? && diff_conflict[:conflict].dig("#{system_diff_id}.txt", cust_field_name.to_sym)
          if sync_source == 'sandbox'
            diff_conflict = handle_sandbox_source(diff_conflict, system_diff_id, cust_field_name.to_sym)
          else
            diff_conflict = handle_prod_source(diff_conflict, system_diff_id, cust_field_name.to_sym)
          end
          conflict_mapper[:"#{id}.txt"][col_name] = sync_source
        end
      end
    end
  end

  def parse_resolve_config(resolve_config)
    new_resolve_config = {}
    resolve_config.each do |key, value|
      new_key = key.to_s.split('_')[1]
      new_resolve_config[new_key] = value
    end
    new_resolve_config
  end

  # this method is used to update sync source of hidden fields like leader in agent_group
  def sync_source_selection(conflict_mapper, diff_data)
    conflict_mapper.each do |mod, mod_mapper|
      mod_mapper.each do |_id, id_data|
        (Rails.logger.info "sandbox_v1_ignorable_error id_data is not a Hash id_data: #{id_data}" && next) unless id_data.respond_to?(:values)
        selected_sync_source = id_data.values.uniq.compact
        selected_sync_source = ((selected_sync_source.size == 1 and 'production'.in?(selected_sync_source)) ? 'production' : 'sandbox')
        id_data.each do |k, _v|
          if mod.to_s.in?(FORMSERV_MODULES) && k.to_sym.in?(FORMSERV_MODULES_BASIC_KEYS)
            id_data[k] = PRODUCTION_BRANCH
          else
            id_data[k] ||= selected_sync_source
          end
        end
      end
    end
    @diff_data = update_diff_conflict_v2(diff_data, conflict_mapper) if Account.current.v2_prod?
  end

  def update_conflict_status(diff_data)
    conflict_exist = diff_data.values.detect { |h| h.key?(:conflict) && h[:conflict].present? }.present?
    status = conflict_exist ? SandboxJob::STATUSES[:error] : SandboxJob::STATUSES[:completed]
    @ui_diff_data[:confirm_changes] = status
  end

  def diff_data
    @diff_data ||= get_system_diff(args[:prod_account_id], Account.current.id, args[:workspace_id])
  end
end
