# frozen_string_literal: true

module Ticket
  class ChangeValidation < FilterValidation
    attr_reader :action, :type, :change_type, :source

    validates :type, inclusion: { in: [Ticket::ChangeConstants::LINK, Ticket::ChangeConstants::UNLINK],
                                  message: '%{value} is not a valid type' }, if: -> { action.eql?('update') }
    validates :change_type, inclusion: { in: [Ticket::ChangeConstants::CHANGE_TYPE, Ticket::ChangeConstants::CHANGE_CAUSE_TYPE],
                                  message: '%{value} is not a valid change_type' }

    validates :source, allow_nil: true, inclusion: { in: Ticket::ChangeConstants::SOURCES, message: '%{value} is not a valid source'},  if: -> { action.eql?('associate') }
  end
end
