# frozen_string_literal: true

class Sandbox::Transformer::BusinessObjectTransformer
  include Sandbox::Constants
  include Sandbox::ModelConstants
  include Itil::BusinessObject::BoConstants
  include Sandbox::Lego::Utils

  def transform_data(sandbox_data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    if @mod.eql?(BUSINESS_OBJECT_MODEL)
      transform_entity_data(@id, sandbox_data, @operation)
    elsif @mod.eql?(OBJECT_RECORDS_MODEL)
      transform_record_data(@parent_id, @id, sandbox_data)
    end
  end

  def transform_entity_data(bo_id, sandbox_data, _record_operation)
    sandbox_data[:fields].each do |field|
      field[:field_options][:field_id] = transform_dd_field_id(field[:field_options]).to_s if field[:type].eql?(FIELD_TYPES[:section]) || ((field[:type].eql?(FIELD_TYPES[:auto_complete]) || field[:type].eql?(FIELD_TYPES[:dropdown])) && !(field[:field_options][:field_type].to_i.eql?(FIELD_OPTIONS_FIELD_TYPE[:auto_complete])))
    end
    set_record_mod_map(bo_id.to_i, sandbox_data[:fields]) if sandbox_data.key?(:fields)
  end

  def transform_dd_field_id(field_options)
    sb_source_id = field_options[:source_id].to_i
    sb_field_id = field_options[:field_id].to_i
    mod = DD_FIELD_MOD_BY_ID[sb_source_id].to_sym
    if field_options.key?(:catalog_item_id)
      item_id = field_options[:catalog_item_id].to_i
      field_options[:catalog_item_id] = @import_mapper_info[CATALOG_ITEM_MODEL_SYM][item_id].to_s if @import_mapper_info[CATALOG_ITEM_MODEL_SYM].key?(item_id) && @import_mapper_info[CATALOG_ITEM_MODEL_SYM][item_id].present?
    end
    # catalog dropdown field_id does not need transformation. sandbox and prod field_id will be same. need to confirm once.
    return @import_mapper_info[mod][sb_field_id] if @import_mapper_info[mod] && @import_mapper_info[mod].key?(sb_field_id) && @import_mapper_info[mod][sb_field_id].present?
    field_options[:field_id]
  end

  def transform_record_data(bo_id, _record_id, sb_record_data)
    bo_record_mod_mapper = fetch_record_mod_map(bo_id)
    sb_record_data.each do |field_name, field_val|
      record_mod = bo_record_mod_mapper[field_name.to_sym].to_s if bo_record_mod_mapper.key?(field_name.to_sym)
      next if record_mod.nil? || field_val.nil?
      set_record_val(record_mod, sb_record_data, field_name, field_val)
    end
  end

  def set_record_val(record_mod, sb_record_data, field_name, field_val)
    # @bo_record_mod_mapper- only dd and lookup fields will be present in field_mod
    if PL_DISPLAY_ID_MODS.include?(record_mod)
      return unless @pl_display_id_mapper[record_mod.to_sym].key?(field_val.to_i) && @pl_display_id_mapper[record_mod.to_sym][field_val.to_i].present?
      lookup_value = @pl_display_id_mapper[record_mod.to_sym][field_val.to_i]
      sb_record_data[field_name] = bo_relationship_field?(field_name) ? lookup_value.to_i : lookup_value.to_s
    else
      # lookup type
      return unless @import_mapper_info[record_mod.to_sym].key?(field_val.to_i) && @import_mapper_info[record_mod.to_sym][field_val.to_i].present?
      lookup_value = @import_mapper_info[record_mod.to_sym][field_val.to_i]
      sb_record_data[field_name] = bo_relationship_field?(field_name) ? lookup_value.to_i : lookup_value.to_s
    end
  end

  def bo_relationship_field?(field_name)
    relationship_flag = Account.current.co_lookup_field_type?
    meta_fields_names = META_FIELDS.pluck(:name)
    return relationship_flag && !meta_fields_names.include?(field_name) unless Thread.current[:account_clone]
    source_account_id = Thread.current[:clone_source_acc_id]
    current_account = Account.current
    begin
      Sharding.select_shard_of(source_account_id) do
        source_account = Account.fetch_by_id(source_account_id).make_current
        ActsAsTenant.current_tenant = Account.current
        relationship_flag = source_account.co_lookup_field_type?
      end
    ensure
      current_account.make_current
      ActsAsTenant.current_tenant = Account.current
    end
    relationship_flag && !meta_fields_names.include?(field_name)
  end
end
