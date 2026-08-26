# frozen_string_literal: true
module Ticket
  class PostIncidentReportFilterQueryHashValidation < ApiValidation
    attr_reader :condition, :operator, :value, :type

    validates :condition, required: true, data_type: { rules: String }
    validates :type, required: true, data_type: { rules: String }, custom_inclusion: { in: Ticket::PostIncidentReport::FilterConstants::QUERY_HASH_CONDITION_TYPES }
    validates :operator, required: true, data_type: { rules: String }, custom_inclusion: { in: Ticket::PostIncidentReport::FilterConstants::OPERATORS_LIST }
    validates :value, required: true, data_type: { rules: Array }, array: { data_type: { rules: String } }, if: -> { array_supported_operator? }
    validates :value, data_type: { rules: Array }, array: { data_type: { rules: Hash } }, if: -> { search_field? }
    validate :validate_state, if: -> { condition.eql?('state') }
    validate :validate_approval_status, if: -> { condition.eql?('approval_status') }
    validate :validate_date_field_value, if: :time_range_supported_operator?
    validate :valid_condition_key?, if: -> { errors[:condition].blank? }
    validate :validate_search_value_limit, if: -> { search_field? }
    validate :validate_search_fld_value, if: -> { search_field? && errors[:value].blank? }

    private

    def valid_condition_key?
      possible_condition_keys = Ticket::PostIncidentReport::FilterConstants.pir_default_filtering_fields
      errors.add(:condition, :"is invalid") unless possible_condition_keys.include?(condition)
    end

    def validate_state
      status_ids = value.map(&:to_i)
      allowed_states = Helpdesk::PostIncidentReport.states.values
      errors.add(:value, :invalid_state_ids) if (status_ids - allowed_states).present?
    end

    def validate_approval_status
      status_ids = value.map(&:to_i)
      valid_statuses = Itil::Approval::APPROVAL_KEYS_BY_TOKEN.values
      errors.add(:value, :invalid_value) if (status_ids - valid_statuses).present?
    end

    def array_supported_operator?
      Ticket::PostIncidentReport::FilterConstants::ARRAY_SUPPORTED_OPERATORS.include?(operator) && !search_field?
    end

    def search_field?
      Ticket::PostIncidentReport::FilterConstants::AUTOCOMPLETE_FIELDS.include?(condition)
    end

    def time_range_supported_operator?
      operator.eql?(Ticket::PostIncidentReport::FilterConstants::TIME_RANGE_SUPPORTED_OPERATOR) && ParamsHelper.hash_like?(value)
    end

    def validate_date_field_value
      errors.add(:value, :query_hash_dependent_value_missing) if value['from'].blank? || value['to'].blank?
    end

    def validate_search_value_limit
      return if value.count <= Ticket::PostIncidentReport::FilterConstants::AUTOCOMPLETE_LIMIT

      errors.add(:value, :array_too_long, max_count: Ticket::PostIncidentReport::FilterConstants::AUTOCOMPLETE_LIMIT, element_type: :characters)
    end

    def validate_search_fld_value
      value.each do |hsh|
        next if hsh.key?('id')
        errors.add(:value, :"invalid keys") && break
      end
    end
  end
end
