class Sandbox::Transformer::CatalogItemTransformer

  include Sandbox::Constants
  include Sandbox::Utils

  def transform_data(hash_data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    handle_requested_for_transformation(hash_data) if @operation.eql?(OPERATION_MODIFIED) && @mod.eql?(CATALOG_ITEM_MODEL)
    return unless @operation.eql?(OPERATION_ADDED) || @operation.eql?(OPERATION_MODIFIED)
    case @mod
      when CATALOG_ITEM_MODEL
        handle_requested_for_transformation(hash_data)
        handle_item_field_global_pk_transformation(hash_data) if !Thread.current[:account_clone] && Workspace.multi_workspace_mode? && !Workspace.current.global_workspace?
      when CATALOG_ITEM_FIELD_MODEL
        handle_item_field_transformation(hash_data)
      when CATALOG_NESTED_FIELDS_MODEL
        handle_nested_fields_transformation(hash_data)
      when CATALOG_ADDITIONAL_ITEM_MODEL
        handle_additional_item_transformation(hash_data)
      when CATALOG_ITEM_PICKLIST_VALUES_MODEL
        handle_item_picklist_transformation(hash_data) 
      when CATALOG_ITEM_VISIBILTY_MODEL
        handle_item_visibility_transformation(hash_data)
    else
    end
  end

  def transform_pre_creation_data(model_data)
    return model_data unless CATALOG_FIELD_TRANSFORM_MODELS.include?(@mod)
    return model_data if Thread.current[:account_clone]
    sb_acc = Account.current
    model_data['name'] = handle_field_name(model_data['name'], sb_util_prod_acc_id, sb_acc.id)
    model_data
  end

  def transform_diff_calculation_data(model_data)
    return model_data unless CATALOG_FIELD_TRANSFORM_MODELS.include?(@mod)
    sb_acc = Account.current
    model_data['name'] = handle_field_name(model_data['name'], sb_acc.id, sb_acc.prod_account_id)
    model_data
  end

  private

  def handle_field_name(name, from_acc_id, to_acc_id)
    data_split = name.split('_')
    data_split[-1] = to_acc_id if data_split[-1].to_i.eql?(from_acc_id)
    data_split.join('_')
  end

  def handle_item_visibility_transformation(hash_data)
    grp_mod = (hash_data[:group_type] == 1) ? REQ_GROUP_MODEL.to_sym : GROUP_MODEL.to_sym
    hash_data[:group_id] = transform_catalog_attributes(hash_data[:group_id], grp_mod)
    hash_data[:item_id] = transform_catalog_attributes(hash_data[:item_id], CATALOG_ITEM_MODEL.to_sym)
    hash_data[:category_id] = transform_catalog_attributes(hash_data[:category_id], CATALOG_CATEGORY_MODEL.to_sym)
  end

  def transform_catalog_attributes(item_id, mod_key)
    (@import_mapper_info[mod_key] && @import_mapper_info[mod_key][item_id.to_s.to_i].present?) ? @import_mapper_info[mod_key][item_id.to_s.to_i] : item_id
  end

  def handle_requested_for_transformation(hash_data)
    if Account.current.api_requested_for_lookup? && hash_data.dig(:configs, :requested_for, :api_config).present?
      transform_api_config(hash_data)
    elsif hash_data.dig(:configs, :requested_for, :conditions).present?
      transform_requested_for_conditions(hash_data)
    end
  end

  def transform_api_config(hash_data)
    credential_id = hash_data.dig(:configs, :requested_for, :api_config, :credential_id)
    transformed_name = Account.current.itil_credentials.find_by(id: credential_id)&.name if credential_id.present? && !credential_id.eql?(Itil::CredentialsConstants::INLINE_CREDENTIAL)
    return if credential_id.nil? || credential_id.eql?(Itil::CredentialsConstants::INLINE_CREDENTIAL)
    transformed_id = @import_mapper_info.dig(ITIL_CREDENTIAL_MODEL.to_sym, credential_id.to_i)
    hash_data[:configs][:requested_for][:api_config][:credential_display_name] = transformed_name if transformed_name.present?
    hash_data[:configs][:requested_for][:api_config][:credential_id] = transformed_id.to_s if transformed_id.present?
  end

  def transform_requested_for_conditions(hash_data)
    conditions = JSON.parse(hash_data.dig(:configs, :requested_for, :conditions))
    return unless conditions.present?
    conditions.each do |cond|
      old_id = cond['value']
      model_name = WORKFLOW_COLUMN_MOD_MAP[cond['name'].to_sym]
      next unless old_id.present? && (!old_id.is_a?(Hash) && @import_mapper_info.dig(model_name, old_id.to_i).present?)
      cond['value'] = @import_mapper_info.dig(model_name, old_id.to_i)
    end
    hash_data[:configs][:requested_for][:conditions] = conditions.to_json
  end

  def handle_item_field_transformation(hash_data)
    name_as_array = hash_data[:name].split('_')
    item_id = name_as_array.pop.to_i
    new_catalog_item_pk = @import_mapper_info.dig(CATALOG_ITEM_MODEL.to_sym,item_id)
    if new_catalog_item_pk.present?
      new_name = name_as_array.push(new_catalog_item_pk).join('_')
      hash_data[:name] = new_name
    end
  end

  def handle_item_field_global_pk_transformation(hash_data)
    hash_data[:fields].each do |field|
      next if field[:field_options].blank? || field[:field_options][:conditions].blank?
      conditions_hash = JSON.parse(field[:field_options][:conditions]) if field[:field_options][:conditions].class.eql?(String)
      conditions_hash.each do |_key, conditions|
        conditions.each do |cond|
          old_id = cond['value']
          model_name = WORKFLOW_COLUMN_MOD_MAP[cond['name'].to_sym]
          next unless old_id.present? && (!old_id.is_a?(Hash) && @import_mapper_info.dig(model_name, old_id.to_i).present?)
          cond['value'] = @import_mapper_info.dig(model_name, old_id.to_i)
        end
      end
      field[:field_options][:conditions] = JSON.generate(conditions_hash)
    end
  end

  def handle_nested_fields_transformation(hash_data)
    if hash_data[:item_field_id].present?
      new_name = hash_data[:name].split('_')[0..-2].push(hash_data[:item_field_id]).join('_')
      hash_data[:name] = new_name
    end
  end

  def handle_additional_item_transformation(hash_data)
    new_additional_item_id = @import_mapper_info.dig(CATALOG_ITEM_MODEL.to_sym, hash_data[:additional_item_id])
    new_item_id = @import_mapper_info.dig(CATALOG_ITEM_MODEL.to_sym, hash_data[:item_id])
    hash_data[:additional_item_id] = new_additional_item_id if new_additional_item_id.present?
    hash_data[:item_id] = new_item_id if new_item_id.present?
  end

  def handle_item_picklist_transformation(hash_data)
    transform_pickable_id = @import_mapper_info.dig(hash_data[:pickable_type].to_sym,hash_data[:pickable_id])
    hash_data[:pickable_id] = transform_pickable_id if transform_pickable_id.present?
  end
end
