# frozen_string_literal: true

class Sandbox::Transformer::BusinessCalendarTransformer
  include Sandbox::Constants
  include Sandbox::Utils
  include Sandbox::Helper::FilterCompTransformHelper

  def transform_pre_creation_data(model_data)
    transform_condition_data(model_data, :condition_data)
    model_data[:condition_data] = model_data[:condition_data].present? ? model_data[:condition_data].to_json : nil
    transform_business_hours(model_data, :business_time_data) if Account.current.sandbox_v2?
    model_data
  end

  def transform_rs_data(model_obj, rs_import_info)
    model_data = {}
    model_data[:condition_data] = model_obj.condition_data
    model_data = transform_condition_data(model_data, :condition_data)
    model_obj.condition_data = model_data[:condition_data].to_json
  end

  def transform_diff_calculation_data(model_data)
    transform_condition_data(model_data, :condition_data)
    model_data
  end

  def transform_data(hash_data, import_mapper_info)
    return hash_data unless hash_data[:condition_data].present?
    @import_mapper_info = import_mapper_info
    condition_data = filter_comp_transform_data(hash_data[:condition_data])
    hash_data[:condition_data] = condition_data.present? ? condition_data.to_json : nil
    transform_position(hash_data) if @operation.eql?(OPERATION_ADDED) && !Thread.current[:account_clone]
    hash_data
  end

  private

  def transform_position(hash_data)
    return if Thread.current[:v2_diff] || Thread.current[:sandbox_pk_transform]
    max_position = Account.current.business_calendar.non_default.maximum(:position)
    max_position = max_position.presence || 1 # if no custom business calendar is present then max postion should be consider as default position which is 1
    return hash_data if hash_data[:position] < max_position
    hash_data[:position] = max_position + 1
    hash_data
  end

  def transform_business_hours(model_data, business_time_data)
    working_hours = model_data.dig(business_time_data, :working_hours)
    model_data[business_time_data][:working_hours] = transform_working_hours(working_hours) if working_hours.present?
    model_data
  end

  def transform_working_hours(working_hours)
    transformed_wh = {}
    working_hours.each do |key, val|
      transformed_wh[key.to_s.to_i] = val
    end
    transformed_wh
  end
end
