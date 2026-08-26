# frozen_string_literal: true
class Ticket::TicketFilterQueryHashValidation < ApiValidation
  include LookupFields::HandlerMethods
  attr_reader :condition, :operator, :value, :type, :datasource, :evaluate_on, :nested_fields

  MAX_USER_NEW_LIMIT = 25

  validates :condition, required: true, data_type: { rules: String }
  validates :operator, required: true, data_type: { rules: String }, custom_inclusion: { in: Ticket::TicketFilterConstants.all_operators }
  validates :type, data_type: { rules: String }, custom_inclusion: { in: Ticket::TicketFilterConstants.query_type_options }
  validates :value, required: true
  validates :value, data_type: { rules: Array }, array: { data_type: { rules: String } }, if: -> { array_operator? && !autocomplete_field? }
  validates :value, data_type: { rules: Array }, array: { data_type: { rules: Hash } }, if: -> { array_operator? && autocomplete_field? }
  validates :datasource, data_type: { rules: Integer }, custom_inclusion: { in: LookupFields::Constants::DATA_SOURCES_KEYS }, unless: -> { Account.current.ticket_custom_lookup? }
  validates :evaluate_on, data_type: { rules: String }, custom_inclusion: { in: Ticket::TicketFilterConstants.evaluate_on_options }, if: -> { @advanced && !Account.current.itam_powered_from_device42? }
  validates :evaluate_on, data_type: { rules: String }, custom_inclusion: { in: Ticket::TicketFilterConstants.evaluate_on_options_with_itam_fields }, if: -> { @advanced && Account.current.itam_powered_from_device42? } # Remove method evaluate_on_options_with_itam_fields and update the evaluate_on_options method during flag cleanup
  validates :nested_fields, data_type: { rules: Array }, array: { data_type: { rules: Hash } }, if: -> { @advanced }
  validate :check_autocomplete_limit, if: -> { array_operator? && autocomplete_limit_condition? && errors[:value].blank? }
  validate :ticket_field_condition_and_type, if: -> { errors[:condition].blank? && errors[:type].blank? }
  validate :date_field_value, if: :date_field?
  validate :autocomplete_field_value, if: -> { array_operator? && autocomplete_field? && errors[:value].blank? }
  validate :validate_lookup_datasource, if: -> { Account.current.ticket_custom_lookup? && datasource.present? && @errors[:value].blank? }
  validate :validate_xla_filter_values, if: -> { xla_filter_condition? && errors[:value].blank? }

  def initialize(query, custom_field_names, advanced = false)
    super(query)
    @custom_field_names = custom_field_names
    @advanced = advanced
  end

  private

  def ticket_field_condition_and_type
    errors.add(:type, :"is invalid") and return unless type
    default_conditional_fields = @advanced ? Ticket::TicketFilterConstants.adv_default_conditional_fields : Ticket::TicketFilterConstants.default_conditional_fields
    default_conditional_fields |= Ticket::ApiTicketConstants::WORKSPACE_FIELD
    if type.eql?('default') && !default_conditional_fields.include?(condition)
      errors.add(:condition, :"is invalid")
    elsif type.eql?('custom_field') && !@custom_field_names.include?(condition)
      errors.add(:condition, :"is invalid")
    end
    Rails.logger.tagged('MF-VALIDATION-ERROR') { Rails.logger.info("Error - Verify custom fields: #{condition}, #{@custom_field_names.inspect}") } if errors[:condition].present?
  end

  def date_field_value
    errors.add(:value, :query_hash_dependent_value_missing) if value['from'].blank? || value['to'].blank?
  end

  def date_field?
    (condition.eql?('created_at') || condition.eql?('planned_start_date') || condition.eql?('planned_end_date')) && operator.eql?('is_greater_than') && ParamsHelper.hash_like?(value)
  end

  def array_operator?
    Ticket::TicketFilterConstants.array_valued_operators.include?(operator)
  end

  def autocomplete_field?
    (type.eql?('default') && Ticket::TicketFilterConstants.autocomplete_fields.include?(condition)) || datasource.present?
  end

  def autocomplete_limit_condition?
    fields = %w(requester_id created_by).tap do |arr|
      arr.push('workspace_id') if Account.current.msp_ws_multi_select?
    end
    type.eql?('default') && fields.include?(condition)
  end

  def check_autocomplete_limit
    limit = MAX_USER_NEW_LIMIT
    return if value.count <= limit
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

  def xla_filter_condition?
    condition.in?(%w[xla_score xla_score_level])
  end

  def validate_xla_filter_values
    unless Account.current.itsm_ticket_xla_policy?
      errors.add(:condition, :"is invalid")
      return
    end

    (condition == 'xla_score_level') ? validate_xla_score_level_value : validate_xla_score_value
  end

  def validate_xla_score_level_value
    invalid = value - ::XlaConstants::VALID_LEVEL_NAMES.map(&:to_s)
    errors.add(:value, :"has invalid score level(s): #{invalid.join(', ')}") if invalid.present?
  end

  def validate_xla_score_value
    numeric_val = Float(value.to_s, exception: false)
    return if numeric_val && numeric_val.between?(0, 100)

    errors.add(:value, :'is invalid for xla_score')
  end
end
