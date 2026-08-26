# frozen_string_literal: true
module Ticket::QueryHashValidationHelper
  def validate_ticket_query_hash(query_hash, error_key)
    query_hash.each_with_index do |query, index|
      query_hash_validator = Ticket::TicketFilterQueryHashValidation.new(query, supported_custom_field_names)
      next if query_hash_validator.valid?
      add_error_messages(query_hash_validator, error_key, index)
    end
  end

  def validate_adv_ticket_query_hash(adv_query_hash, error_key)
    adv_query_hash.each do |match_cond, queries|
      queries.each_with_index do |query, index|
        validate_adv_ticket_query(query, error_key, index, match_cond)
        query[:nested_fields].each do |nested_query|
          validate_adv_ticket_query(nested_query, error_key, index, match_cond)
        end if query[:nested_fields].present?
      end
    end
  end

  def validate_adv_ticket_query(query, error_key, index, match_cond = nil)
    query_hash_validator = Ticket::TicketFilterQueryHashValidation.new(query, supported_custom_field_names_adv, true)
    add_error_messages(query_hash_validator, error_key, index, match_cond) unless query_hash_validator.valid?
  end

  def validate_realted_tickets_query_hash(query_hash, error_key)
    query_hash = JSON.parse(query_hash)
    query_hash.each_with_index do |query, index|
      query_hash_validator = Ticket::TicketFilterQueryHashValidation.new(query, [])
      next if query_hash_validator.valid?
      add_error_messages(query_hash_validator, error_key, index)
    end
  end

  def add_error_messages(query_hash_validator, error_key, index, match_cond = nil)
    message = ErrorHelper.format_error(query_hash_validator.errors, query_hash_validator.error_options)
    messages = message.is_a?(Array) ? message : [message]
    error_index_key = match_cond.present? ? :"#{error_key}[#{match_cond}][#{index}]" : :"#{error_key}[#{index}]"
    errors.add(error_index_key, message: messages.map { |m| "#{m.field}: #{m.message}" }.join(' & '))
  end

  def supported_custom_field_names
    @supported_custom_field_names ||= begin
      Account.current.all_ticket_custom_fields.each_with_object([]) do |field, custom_field_names|
        custom_field_names << ::Ticket::ApiTicketHelper.display_name(field.name) if Ticket::TicketFilterConstants.custom_conditional_field_types.include?(field.field_type)
      end
    end
  end

  def supported_custom_field_names_adv
    @adv_suppported_field_names ||= begin
      Account.current.all_ticket_custom_fields.each_with_object([]) do |field, custom_field_names|
        custom_field_names << ::Ticket::ApiTicketHelper.display_name(field.name) if Ticket::TicketFilterConstants.adv_custom_conditional_field_types.include?(field.field_type)
      end
    end
  end
end
