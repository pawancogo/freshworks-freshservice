# frozen_string_literal: true
module Itil
  class ItilFilterQueryHashValidation < ApiValidation
    include LookupFields::HandlerMethods
    attr_reader :condition, :operator, :value, :type, :datasource, :module_type, :evaluate_on, :nested_fields

    MAX_REQUESTER_LIMIT = 3

    validates :condition, required: true, data_type: { rules: String }
    validates :operator, required: true, data_type: { rules: String }, custom_inclusion: { in: Itil::ItilFilterConstants.all_operators }
    validates :type, data_type: { rules: String }, custom_inclusion: { in: Itil::ItilFilterConstants.query_type_options }
    validates :value, required: true
    validates :value, data_type: { rules: Array }, array: { data_type: { rules: String } }, if: -> { array_operator? && !autocomplete_field? }
    validates :value, data_type: { rules: Array }, array: { data_type: { rules: Hash } }, if: -> { array_operator? && autocomplete_field? }
    validates :evaluate_on, data_type: { rules: String }, custom_inclusion: { in: ::Change::ChangeFilterConstants.evaluate_on_options }, if: -> { @advanced && !Account.current.itam_powered_from_device42? }
    validates :evaluate_on, data_type: { rules: String }, custom_inclusion: { in: ::Change::ChangeFilterConstants.evaluate_on_options_with_itam_fields }, if: -> { @advanced && Account.current.itam_powered_from_device42? }
    validates :nested_fields, data_type: { rules: Array }, array: { data_type: { rules: Hash } }, if: -> { @advanced }
    validate :check_requester_limit, if: -> { requester_condition? && errors[:value].blank? }
    validate :itil_field_condition_and_type, if: -> { errors[:condition].blank? && errors[:type].blank? }
    validate :date_field_value, if: :date_field?
    validate :autocomplete_field_value, if: -> { autocomplete_field? && errors[:value].blank? }
    validate :validate_lookup_datasource, if: -> { module_type.eql?('Change') && datasource.present? && @errors[:value].blank? }

    def initialize(query, custom_field_names, advanced = false)
      super(query)
      @custom_field_names = custom_field_names
      @advanced = advanced
    end

    private

    def date_field?
      (condition.eql?('created_at') || condition.eql?('planned_start_date') || condition.eql?('planned_end_date')) && operator.eql?('is_greater_than') && ParamsHelper.hash_like?(value)
    end

    def array_operator?
      Itil::ItilFilterConstants.array_valued_operators.include?(operator)
    end

    def autocomplete_field?
      Itil::ItilFilterConstants.autocomplete_fields.include?(condition) || datasource.present?
    end

    def requester_condition?
      condition.eql?('requester_id')
    end

    def itil_field_condition_and_type
      errors.add(:type, :"is invalid") and return unless type
      default_conditional_fields = (@advanced && module_type.eql?('Change')) ? "::#{module_type}::#{module_type}FilterConstants".constantize.adv_default_conditional_fields : "::#{module_type}::#{module_type}FilterConstants".constantize.default_conditional_fields
      default_conditional_fields |= Itil::ItilFilterConstants::WORKSPACE_FIELD
      if type.eql?('default') && !default_conditional_fields.include?(condition)
        errors.add(:condition, :"is invalid")
      elsif type.eql?('custom_field') && !@custom_field_names.include?(condition)
        errors.add(:condition, :"is invalid")
      end
    end

    def date_field_value
      errors.add(:value, :query_hash_dependent_value_missing) if value['from'].blank? || value['to'].blank?
    end

    def check_requester_limit
      return if value.count <= MAX_REQUESTER_LIMIT
      errors.add(:value, :array_too_long, max_count: limit, element_type: 'key/value pairs')
    end

    def autocomplete_field_value
      value.each do |h|
        errors.add(:value, :"invalid keys") && break if (h.keys - %w(id name)).present?
      end
    end

    def validate_lookup_datasource
      errors.add(:value, :invalid_datasource) unless (bo_lookup_datasource?(datasource) && Account.current.business_objects.exists?(id: bo_id_from_datasource(datasource).to_i)) || DATA_SOURCES_KEYS.include?(datasource)
    end
  end
end
