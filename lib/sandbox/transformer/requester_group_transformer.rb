# frozen_string_literal: true

class Sandbox::Transformer::RequesterGroupTransformer
  include Sandbox::Helper::FilterCompTransformHelper

  def transform_pre_creation_data(model_data)
    transform_filter_data(model_data)
    model_data
  end
  alias_method :transform_diff_calculation_data, :transform_pre_creation_data

  def transform_data(hash_data, import_mapper_info)
    return hash_data unless hash_data[:condition_data].present?
    @import_mapper_info = import_mapper_info
    transform_filter_data(hash_data)
    hash_data
  end

  def transform_rs_data(sandbox_record, rs_import_info)
    hash_data = sandbox_record.filter_data&.with_indifferent_access || {}
    hash_data = transform_filter_data(hash_data)
    sandbox_record.filter_data = hash_data
  end

  private

  def transform_filter_data(hash_data)
    conditions = hash_data[:filters]
    return hash_data unless conditions.present?
    conditions.each do |condition|
      condition[:name] = filer_comp_get_field_name(condition[:name])
      transform_condition_values(condition) if @import_mapper_info.present?
    end
    hash_data[:filters] = conditions
    hash_data
  end
end
