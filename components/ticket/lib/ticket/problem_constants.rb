# frozen_string_literal: true

module Ticket
  module ProblemConstants
    include Ticket::ItilCommonConstants
    CNAME_FIELDS = [problem: {}]
    PROBLEM_UPDATE_FIELDS = UPDATE_FIELDS + INDEX_FIELDS + CNAME_FIELDS
    PROBLEM_INDEX_FIELDS = INDEX_FIELDS + %w(filter page per_page offset)
  end
end
