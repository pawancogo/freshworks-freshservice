# frozen_string_literal: true
module Onboarding
    class RequestFilterQueryHashValidation < ApiValidation
      include LookupFields::HandlerMethods
      attr_reader :condition, :operator, :value, :type, :datasource, :module_type
  
      MAX_REQUESTER_LIMIT = 3
  
      validates :condition, required: true, data_type: { rules: String }
      validates :operator, required: true, data_type: { rules: String }, custom_inclusion: { in: Onboarding::OnboardingFilterConstants.all_operators }
      validates :type, data_type: { rules: String }, custom_inclusion: { in: Onboarding::OnboardingFilterConstants.query_type_options }
      validates :value, required: true
      validates :value, data_type: { rules: Array }, array: { data_type: { rules: String } }, if: -> { array_operator? && !autocomplete_field? }
      validates :value, data_type: { rules: Array }, array: { data_type: { rules: Hash } }, if: -> { array_operator? && autocomplete_field? }
      validates :datasource, data_type: { rules: Integer }, custom_inclusion: { in: LookupFields::Constants::DATA_SOURCES_KEYS }, if: -> { module_type.eql?('Onboarding') }
      validate :check_requester_limit, if: -> { requester_condition? && errors[:value].blank? }
      validate :request_field_condition_and_type, if: -> { errors[:condition].blank? && errors[:type].blank? }
      validate :date_field_value, if: :date_field?
      validate :autocomplete_field_value, if: -> { autocomplete_field? && errors[:value].blank? }
      validate :validate_lookup_datasource, if: -> { module_type.eql?('Onboarding') && datasource.present? && @errors[:value].blank? }
  
      def initialize(query, custom_field_names)
        super(query)
        @custom_field_names = custom_field_names
      end
  
      private
  
      def request_field_condition_and_type
        errors.add(:type, :"is invalid") and return unless type
        default_conditional_fields = "::#{module_type}::#{module_type}FilterConstants".constantize.default_conditional_fields
        if type.eql?('default') && !default_conditional_fields.include?(condition)
          errors.add(:condition, :"is invalid")
        elsif type.eql?('custom_field') && !@custom_field_names.include?(condition)
          errors.add(:condition, :"is invalid")
        end
      end
  
      def date_field_value
        errors.add(:value, :query_hash_dependent_value_missing) if value['from'].blank? || value['to'].blank?
      end
  
      def date_field?
        (condition.eql?('created_at') || condition.eql?('planned_start_date') || condition.eql?('planned_end_date')) && operator.eql?('is_greater_than') && ParamsHelper.hash_like?(value)
      end
  
      def array_operator?
        Onboarding::OnboardingFilterConstants.array_valued_operators.include?(operator)
      end
  
      def autocomplete_field?
        Onboarding::OnboardingFilterConstants.autocomplete_fields.include?(condition) || datasource.present?
      end
  
      def requester_condition?
        condition.eql?('requester_id')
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
        errors.add(:value, :invalid_datasource) unless (bo_lookup_datasource?(datasource) && LookupFields::ViewHandler.bo_emp_onb_offb_sources.key?(bo_id_from_datasource(datasource).to_i)) || DATA_SOURCES_KEYS.include?(datasource)
      end
    end
  end