module Sandbox::Helper::CmdbHelper
  include Sandbox::Utils
  include Itil::CustomFieldMethods

  def construct_available_ci_field_columns(diff)
    @available_ci_field_columns = Hash.new { |h, k| h[k] = Hash.new(&h.default_proc) }
    new_ci_type_ids = diff[CMDB_CI_TYPE_SYMBOL][OPERATION_ADDED]&.keys&.map { |filename| filename.to_s.remove('.txt') } if diff[CMDB_CI_TYPE_SYMBOL].present?
    process_diff_hash(diff, CMDB_CI_TYPE_FIELD_MODEL, new_ci_type_ids) if diff[CMDB_CI_TYPE_FIELD_MODEL.underscore.to_sym].present?
    process_diff_hash(diff, CMDB_NESTED_FIELD_MODEL, new_ci_type_ids) if diff[CMDB_NESTED_FIELD_MODEL.underscore.to_sym].present?
    @available_ci_field_columns
  end

  def ci_type_mapper(diff)
    ci_type_mapper = {}
    diff[CMDB_CI_TYPE_FIELD_MODEL.underscore.to_sym].each do |_operation, data|
      data.keys.each { |filename| ci_type_mapper[get_id_from_file(filename.to_s).to_s] = get_parent_id_from_file(filename.to_s).to_s }
    end
    map_nested_ci_type_dependencies(ci_type_mapper, diff)
    ci_type_mapper
  end

  def get_modified_workflow_ci_types(diff)
    ci_type_ids = []
    diff[WORKFLOW_SYMBOL][OPERATION_MODIFIED].each do |_fn, data|
      ci_id = data[:additional_config][1][:asset_type_id] if data[:additional_config]
      ci_type_ids << ci_id if ci_id
    end
    ci_type_ids
  end

  private

  def process_diff_hash(diff, model, new_ci_type_ids)
    model_name = model.underscore.to_sym
    diff[model_name][OPERATION_ADDED].each do |filename, changes|
      ci_type_id = model.eql?(CMDB_CI_TYPE_FIELD_MODEL) ? get_parent_id_from_file(filename.to_s).to_s : @ci_type_map[get_parent_id_from_file(filename.to_s).to_s]
      col_type = (model.eql?(CMDB_NESTED_FIELD_MODEL) || changes[:col_type].eql?('dropdown')) ? 'text' : changes[:col_type]
      assign_availabale_columns(ci_type_id, col_type, new_ci_type_ids)
    end
  end

  def assign_availabale_columns(ci_type_id, col_type, new_ci_type_ids)
    if new_ci_type_ids&.include?(ci_type_id)
      @available_ci_field_columns[ci_type_id][col_type] = Cmdb::CiTypeField::FIELD_COLUMN_MAPPING[col_type][1].dup
    else
      @available_ci_field_columns[ci_type_id][col_type] = get_available_ci_type_field_columns(ci_type_id, col_type) unless @available_ci_field_columns[ci_type_id][col_type].present?
    end
  end

  def get_available_ci_type_field_columns(ci_type_id, col_type)
    ci_fields = Account.current.ci_types.find(ci_type_id).all_ci_type_fields.includes(:all_nested_fields).where(col_type: Cmdb::CiTypeField::FIELD_COLUMN_MAPPING[col_type][0])
    Cmdb::CiTypeField::FIELD_COLUMN_MAPPING[col_type][1] - get_used_columns(ci_fields, {})
  end

  def map_nested_ci_type_dependencies(mapper_hash, diff)
    field_ids = []
    SUPER_PARENT_DEPENDENCIES.values.flatten.each do |mod|
      diff[mod.underscore.to_sym].each do |_operation, data|
        data.keys.each { |filename| field_ids << get_parent_id_from_file(filename.to_s) }
      end
    end
    mapper_hash.tap { |hsh| Cmdb::CiTypeField.where(id: field_ids.uniq).collect { |field| hsh[field.id.to_s] = field.ci_type_id.to_s } } if field_ids.present?
  end
end
