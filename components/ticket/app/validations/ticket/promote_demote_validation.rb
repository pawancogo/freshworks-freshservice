# frozen_string_literal: true

module Ticket
  class PromoteDemoteValidation
    ACTION_CLASS_MAP = {
      'promote_to_mi' => 'Promote',
      'demote_mi'     => 'Demote'
    }.freeze

    def self.call(params, action)
      const_get(ACTION_CLASS_MAP[action.to_s]).new(params)
    end

    class Promote < ApiValidation
      attr_accessor :type
      validates :type, required: true, data_type: { rules: String }, custom_inclusion: { in: [TicketConstants::MAJOR_INCIDENT]}
    end

    class Demote < ApiValidation
      attr_accessor :type
      validates :type, required: true, data_type: { rules: String }, custom_inclusion: { in: [TicketConstants::INCIDENT]}
    end
  end
end
