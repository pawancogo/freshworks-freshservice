# frozen_string_literal: true

module Ticket
  module ReplyAiOptionsBlueprintHelper
    def follow_up?(ticket)
      return false if ticket.agent_responded_at.blank?
      return true if ticket.requester_responded_at.blank?

      ticket.requester_responded_at < ticket.agent_responded_at
    end

    def first_response?(ticket)
      ticket.notes.visible.include_source('email').blank?
    end

    def response_suggested?(ticket)
      ticket.response_suggestion_info[:generated]
    end
  end
end
