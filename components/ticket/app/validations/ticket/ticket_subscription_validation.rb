# frozen_string_literal: true

class Ticket::TicketSubscriptionValidation < ApiValidation
  attr_accessor :id, :user_id, :ids, :action

  validates :id, required: true, custom_numericality: { only_integer: true, greater_than: 0,
    ignore_string: :allow_string_param }, unless: -> { action.eql?('unwatch_multiple') }

  validates :user_id, required: true, custom_numericality: { only_integer: true, greater_than: 0,
    ignore_string: :allow_string_param }, if: -> { action.eql?('create') || action.eql?('unwatch') }

  validates :ids, required: true, data_type: { rules: Array }, array: {
    custom_numericality: { only_integer: true, greater_than: 0, ignore_string: :allow_string_param }
  }, if: -> { action.eql?('unwatch_multiple') }
end
