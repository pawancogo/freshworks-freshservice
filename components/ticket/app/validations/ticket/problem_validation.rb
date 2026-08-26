# frozen_string_literal: true

module Ticket
  class ProblemValidation < FilterValidation
    attr_reader :type

    validates :type, inclusion: { in: [Ticket::ProblemConstants::LINK, Ticket::ProblemConstants::UNLINK],
                                  message: '%{value} is not a valid type' }
  end
end
