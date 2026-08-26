# frozen_string_literal: true
module Task
  class TaskFilterQueryHashValidation < ApiValidation
    attr_reader :condition, :operator, :value, :type

    validates :condition, required: true, data_type: { rules: String }
    validates :type, required: true, data_type: { rules: String }, custom_inclusion: { in: Task::FilterConstants::QUERY_HASH_CONDITION_TYPES }
    validates :operator, required: true, data_type: { rules: String }, custom_inclusion: { in: Task::FilterConstants::OPERATORS_LIST }
    validates :value, required: true, data_type: { rules: Array }, array: { data_type: { rules: String } }, if: -> { array_supported_operator? }
    validates :value, data_type: { rules: Array }, array: { data_type: { rules: Hash } }, if: -> { autocomplete_field? && !workspace_id_condition? }
    validate :validate_active_statuses, if: :non_project_status_condition?
    validate :validate_date_field_value, if: :time_range_supported_operator?
    validate :valid_condition_key?, if: -> { errors[:condition].blank? }
    validate :validate_autocomplete_value_limit, if: -> { autocomplete_field? }
    validate :validate_autocomplete_fld_value, if: -> { autocomplete_field? && errors[:value].blank? }

    def initialize(query, custom_fld_names, parent_mod)
      super(query)
      @filter_supported_custom_fields = custom_fld_names
      @parent_mod = parent_mod
    end

    private

    def non_project_status_condition?
      return false unless @parent_mod
      condition.eql?('status') && @parent_mod != :projects
    end

    def array_supported_operator?
      Task::FilterConstants::ARRAY_SUPPORTED_OPERATORS.include?(operator) && !autocomplete_field?
    end

    def autocomplete_field?
      Task::FilterConstants.autocomplete_fields.include?(condition)
    end

    def time_range_supported_operator?
      operator.eql?(Task::FilterConstants::TIME_RANGE_SUPPORTED_OPERATOR) && ParamsHelper.hash_like?(value)
    end

    def workspace_id_condition?
      Task::FilterConstants::TASK_FILTERING_WORKSPACE_FIELDS.include?(condition.to_sym)
    end

    def valid_condition_key?
      possible_condition_keys = Task::FilterConstants::TASK_DEFAULT_FILTERING_FIELDS
      possible_condition_keys |= @filter_supported_custom_fields
      errors.add(:condition, :"is invalid") unless possible_condition_keys.include?(condition)
    end

    def validate_active_statuses
      status_ids = value.map(&:to_i).reject { |st| st == Itil::ApiItilConstants::UNRESOLVED_STATUS_FILTER.to_i }
      errors.add(:value, :invalid_task_status_ids) if (status_ids - Task::Status.fetch_active_status_ids(@parent_mod)).present?
    end

    def validate_date_field_value
      errors.add(:value, :query_hash_dependent_value_missing) if value['from'].blank? || value['to'].blank?
    end

    def validate_autocomplete_value_limit
      return if workspace_id_condition? && !value.is_a?(Array)
      return if value.count <= Task::FilterConstants::AUTOCOMPLETE_LIMIT
      errors.add(:value, :array_too_long, max_count: Task::FilterConstants::AUTOCOMPLETE_LIMIT, element_type: 'key/value pairs')
    end

    def validate_autocomplete_fld_value
      return if workspace_id_condition? && !(value.is_a?(Array) && value.any? { |val| val.is_a?(Hash) || val.is_a?(ActionController::Parameters) })
      value.each do |hsh|
        next if hsh.key?('id')
        errors.add(:value, :"invalid keys") && break
      end
    end
  end
end
