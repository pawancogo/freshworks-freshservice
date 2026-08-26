# frozen_string_literal: true
module Ticket
  class OncallResponderValidation < ApiValidation
    attr_accessor :group_ids, :user_ids
    attr_reader :ticket

    validates :group_ids, data_type:{ rules: Array },
      array: { custom_numericality: { only_integer: true, greater_than: 0 }},
      custom_length: { minimum: ApiTicketConstants::MIN_RESPONDER_GROUPS_LENGTH,
        maximum: ApiTicketConstants::MAX_RESPONDER_GROUPS_LENGTH,  message: :too_long_too_short }
    validates :user_ids, data_type: { rules: Array },
             array: { custom_numericality: { only_integer: true, greater_than: 0 } },
             custom_length: { minimum: ApiTicketConstants::MIN_RESPONDER_AGENTS_LENGTH,
                              maximum: ApiTicketConstants::MAX_RESPONDER_AGENTS_LENGTH, message: :too_long_too_short }
    validate :total_length

    def initialize(params, ticket)
      super(params)
      @ticket = ticket
    end

    private

    def total_length
      return if errors.any?
      errors.add(:group_ids, :too_long_too_short) if group_ids.length == 0 && user_ids.length == 0
    end
  end
end
