# frozen_string_literal: true
class ApiOlaPolicyValidation < ApiValidation
  attr_accessor :applicable_to, :name, :description, :parent_entity, :is_default, :active, :ola_targets, :applicable_to, :escalation, :workspace_id

  def initialize(request_params, action, is_escalation_nil_in_params = false)
    @is_current_action_create = action.eql?(:create)
    self.skip_hash_params_for_parameters = %w[api_ola_policy escalation applicable_to]
    super(request_params)
    @is_escalation_nil_in_params = is_escalation_nil_in_params
  end

  group_object_ids_validation_rule = { array: { custom_numericality: { only_integer: true, greater_than: 0 } },
                                       data_type: { rules: Array }
  }

  agent_object_ids_validation_rule = { array: { custom_numericality: { only_integer: true, greater_than: -4 } },
                                       data_type: { rules: Array }
  }

  resolution_hash_validation_rule = { data_type: { required: true, rules: Array },
                                      array: {
                                        hash: {
                                          level: { custom_numericality: { required: true,
                                                                          only_integer: true,
                                                                          greater_than: 0,
                                                                          less_than: 4 } },

                                          ag_list: group_object_ids_validation_rule,
                                          agents_id: agent_object_ids_validation_rule,
                                          escalation_time: { custom_numericality: { required: true,
                                                                                    only_integer: true,
                                                                                    greater_than_or_equal_to: -ApiOlaPoliciesController::SECONDS_IN_WEEK,
                                                                                    less_than_or_equal_to: ApiOlaPoliciesController::SECONDS_IN_MONTH } },
                                        }
                                      }
  }

  ola_target_hash_validation_rule = {
    resolve_within: { custom_numericality: { only_integer: true, greater_than_or_equal_to: 900, less_than_or_equal_to: ApiOlaPoliciesController::SECONDS_IN_YEAR, required: true } },
    business_hours: { data_type: { rules: 'Boolean', required: true } },
    escalation_enabled: { data_type: { rules: 'Boolean', required: true, } },
    resolution_time_unit: { custom_numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: Helpdesk::OlaDetail::TIME_UNITS.size, required: true } }
  }

  @@condition_data_validation_rule = { data_type: { required: true, rules: Array },
                                       array: { data_type: { rules: Hash }, hash: { name: { data_type: { required: true, rules: String } },
                                                                                    value: { data_type: { required: false, rules: 'Any' } },
                                                                                    evaluate_on: { data_type: { required: true, rules: String }, custom_inclusion: { in: ApiOlaPoliciesController::EVALUATE_ON_VALID_KEYS  } },
                                                                                    operator: { data_type: { required: true, rules: String }, custom_inclusion: { in: %w[is is_not includes does_not_include is_empty is_not_empty is_any_value greater_than less_than greater_than_or_eql less_than_or_eql contains does_not_contain starts_with ends_with is_in_the_range selected not_selected] } } } } }

  validates :applicable_to, data_type: { rules: Hash }
  validates :applicable_to, hash: { all: @@condition_data_validation_rule }, if: -> { ParamsHelper.hash_like?(@applicable_to) && @applicable_to[:all].present? }
  validates :applicable_to, hash: { any: @@condition_data_validation_rule }, if: -> { ParamsHelper.hash_like?(@applicable_to) && @applicable_to[:all].blank? }
  validate :subcondition_data_format
  validate :conditions_max_length, if: -> { applicable_to.present? }
  validates :escalation, data_type: { rules: Hash }, unless: -> { @is_escalation_nil_in_params }
  validates :escalation, hash: { resolution: resolution_hash_validation_rule }, unless: -> { @is_escalation_nil_in_params }
  validate :escalation_levels_continuation, unless: -> { @is_escalation_nil_in_params }
  validates :ola_targets, data_type: { rules: Array }, array: { data_type: { rules: Hash }, hash: ola_target_hash_validation_rule }
  validate :ola_targets_length
  validates :name, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 1 }
  validates :description, data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_TEXT }
  validates :parent_entity, data_type: { rules: String }, custom_inclusion: { in: ApiOlaPoliciesController::PARENT_ENTITY_VALUE_TO_KEY_MAP.keys }
  validate :parent_entity_presence_in_update_params, unless: -> { @is_current_action_create }
  validates :applicable_to, :name, :ola_targets, :parent_entity, presence: true, if: -> { @is_current_action_create }
  validates :active, { data_type: { rules: 'Boolean' } }
  validates :workspace_id, custom_numericality: { only_integer: true, greater_than: 0, force_allow_string: true }
  
  def subcondition_data_format
    return unless ParamsHelper.hash_like?(applicable_to)
    applicable_to_data_array = applicable_to[:all] || applicable_to[:any]
    return unless applicable_to_data_array.is_a?(Array)
    nested_field = applicable_to[:all].present? ? 'all' : 'any'

    applicable_to_data_array.each_with_index do |condition_data, index|
      validate_condition_data(condition_data, nested_field, index) if ParamsHelper.hash_like?(condition_data) && condition_data[:subcondition_data].present?
    end
  end

  def validate_condition_data(condition_data, nested_field, index)
    all_or_any = condition_data[:subcondition_data][:all].present? ? 'all' : 'any'
    custom_options = { attributes: :applicable_to, nested_field: nested_field + '[' + index.to_s + ']' + '.subcondition_data', all_or_any => @@condition_data_validation_rule }
    hash_validator = HashValidator.new(custom_options)
    hash_validator.validate_value(self, condition_data[:subcondition_data])
  end

  def conditions_max_length
    errors.add(:applicable_to, message: :ola_maximum_condition_limit_reached, max_conditions_length: ApiOlaPoliciesController::MAX_CONDITIONS_ALLOWED) if applicable_to.size > ApiOlaPoliciesController::MAX_CONDITIONS_ALLOWED
  end

  def ola_targets_length
    return unless ola_targets.is_a?(Array)
    errors.add(:ola_targets, message: :ola_missing_target_value) if ola_targets.empty?
    errors.add(:ola_targets, message: :ola_maximum_target_limit_reached) if ola_targets.size > 1
  end

  def escalation_levels_continuation
    return unless ParamsHelper.hash_like?(escalation)
    escalation_data = escalation[:resolution]
    escalation_data_size = escalation_data.is_a?(Array) ? escalation_data.size : 0
    if escalation_data_size > 3
      errors.add(:resolution, message: :ola_maximum_escalation_objects_exceeded)
      return
    end

    return unless escalation_data_size > 0
    @escalation_data_map = escalation_data.index_by { |escalation_level_internal_object| escalation_level_internal_object[:level] }
    (1..escalation_data_size).each do |expected_level|
      if @escalation_data_map[expected_level].blank?
        errors.add(:resolution, message: :ola_missing_expected_level, expected_level: expected_level)
        return
      end
    end
  end

  def parent_entity_presence_in_update_params
    errors.add(:parent_entity, message: :ola_parent_entity_presence_in_update_params) if parent_entity.present?
  end
end
