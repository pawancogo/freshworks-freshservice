# frozen_string_literal: true
class Freshdesk::ConversationFilterValidation < Ticket::ConversationFilterValidation
  attr_accessor :private, :limit, :offset, :order_type, :order_by, :include
  validates :private, data_type: { rules: 'Boolean',  ignore_string: :allow_string_param }
end
