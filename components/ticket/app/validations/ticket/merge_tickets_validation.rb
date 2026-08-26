# frozen_string_literal: true
class Ticket::MergeTicketsValidation < ApiValidation
  attr_reader :target, :source

  validates :source, required: true, data_type: { rules: Hash }
  validates :target, required: true, data_type: { rules: Hash }
  validate :source_tickets
  validate :source_target_params, on: :complete_merge, if: :private_api? # for public API, note, and is_private values are predefined based on input params.

  private

  def check_tickets_count
    max_count = ::Ticket::ApiTicketConstants::BULK_ACTION_LIMIT
    errors.add(:source_ticket_ids, :max_ticket_count_limit_exceeded) if source['ticket_ids'].length > max_count - 1
  end

  def source_tickets
    return if errors.include?(:source)
    return errors.add(:source_ticket_ids, message: :array_invalid_format, code: :array_invalid_format, accepted: 'positive integers array') if !source['ticket_ids'].is_a?(Array) || !source['ticket_ids'].all? { |i| i.is_a?(Integer) && i > 0 }
    return errors.add(:source_ticket_ids, :blank) unless source['ticket_ids'].size > 0
    check_tickets_count
    target_tickets
  end

  def target_tickets
    return if errors.include?(:target)
    return errors.add(:target_ticket_id, message: :array_datatype_mismatch, code: :array_datatype_mismatch, expected_data_type: 'positive integer') unless target['ticket_id'].is_a?(Integer) && target['ticket_id'] > 0
    errors.add(:duplicate_value, I18n.t('api_error_messages.merge.duplicate_ticket')) if source['ticket_ids'].include?(target['ticket_id'])
  end

  def source_target_params
    {'source': source, 'target': target}.each do |key, value|
      next if errors[key].present?
      errors.add("#{key}_note", message: :array_datatype_mismatch, code: :array_datatype_mismatch, expected_data_type: 'string') unless value['note'].is_a?(String)
      errors.add("#{key}_is_private", message: :array_datatype_mismatch, code: :array_datatype_mismatch, expected_data_type: 'boolean') unless value['is_private'].boolean?
    end
  end
end
