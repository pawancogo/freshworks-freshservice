# frozen_string_literal: true

class Sandbox::Transformer::SlaPolicyTransformer
  include Sandbox::Helper::FilterCompTransformHelper

  ESCALATION_CONFIG = [:response, :resolution]
  CONDITION_CONFIG = {
      group_id: :Group,
      department_id: :"Itil::Department",
      source: :"Helpdesk::TicketSource"
  }

  def transform_pre_creation_data(model_data)
    transform_condition_data(model_data, :conditions)
    model_data[:conditions] = ActionController::Parameters.new(model_data[:conditions])
    model_data
  end
  alias_method :transform_diff_calculation_data, :transform_pre_creation_data

  def transform_data(hash_data, import_mapper_info)
    @import_mapper_info = import_mapper_info
    transform_escalations_details(hash_data[:escalations]) if hash_data[:escalations].present?
    # we need to convert parent_entity sym to integer as we're storing integer in db but enum gives us sym.
    hash_data[:parent_entity] = Sla::PolicyConstants::PARENT_ENTITY[hash_data[:parent_entity].to_sym] if hash_data[:parent_entity].present? && !hash_data[:parent_entity].is_a?(Integer) # ola uses same transformer and it has integer value.
    return hash_data unless hash_data[:conditions].present?
    hash_data[:conditions] = transform_conditions_details(hash_data[:conditions])
    hash_data[:conditions] = ActionController::Parameters.new(hash_data[:conditions])
    hash_data
  end

  def transform_rs_data(model_obj, rs_import_info)
    condition_data = model_obj.condition_data
    transform_escalations_details(model_obj.escalations) if model_obj.escalations.present?
    model_obj.condition_data = ActionController::Parameters.new(transform_conditions_details(condition_data))
  end

  private

  def transform_escalations_details(escalation_data)
    ESCALATION_CONFIG.each do |config|
      next unless escalation_data[config].present?
      escalation_data[config].each do |_k, v|
        v[:agents_id] = v[:agents_id].map { |x| @import_mapper_info[:User][x].present? ? @import_mapper_info[:User][x] : x } if v.key?(:agents_id)
        v[:ag_list] = v[:ag_list].map { |x| @import_mapper_info[:Group][x].present? ? @import_mapper_info[:Group][x] : x } if v.key?(:ag_list)
      end
    end
  end

  def transform_conditions_details(condition_data)
    return filter_comp_transform_data(condition_data) if cond_v2?(condition_data)
    CONDITION_CONFIG.each do |column, model|
      condition_data[column] = condition_data[column].map { |x| @import_mapper_info[model][x].present? ? @import_mapper_info[model][x] : x } if condition_data[column]
    end
    condition_data
  end
end
