# frozen_string_literal: true
class Ticket::RelatedTicketValidation < ApiValidation
  include Ticket::QueryHashValidationHelper
  attr_accessor :id, :ticket_id, :search_term, :ticket_ids, :type, :query_hash

  validates :id, required: :true, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  validates :ticket_id, required: :true, custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }, if: -> { @action.in?(%w(remove_minor_ticket associate_child_ticket associate_parent_ticket)) }
  validates :ticket_ids, required: :true, data_type: { rules: Array, allow_nil: false }, array: { custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }}, if: -> { @action.in?(%w(associate_child_tickets)) }
  validates :search_term, data_type: { rules: String, allow_nil: true }, custom_length: { minimum: ApiConstants::MIN_SUGGEST_TERM_LENGTH, maximum: ApiConstants::MAX_LENGTH_STRING, message: :too_long_too_short }, if: -> { @action.in?(%w(suggest_child_tickets suggest_parent_tickets)) }
  validates :type, data_type: { rules: String, allow_nil: true }, custom_inclusion: { in: %w(archived active) }, if: -> { @action.eql?('fetch_child_tickets') }
  validate :validate_query_hash, if: -> { query_hash.present? }

  private

  def validate_query_hash
    validate_realted_tickets_query_hash(query_hash, 'query_hash')
  end
end
