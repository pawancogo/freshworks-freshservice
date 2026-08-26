# frozen_string_literal: true
module Itil
  class ItilQuickUpdateValidation < ::Ticket::TicketQuickUpdateValidation
    def validate_status
      valid_status = Account.current.memoized_all_problem_fields_by_name['status'].enabled_choice_ids(@item.workspace).include?(value)
      errors[:status_id] = :invalid_status_id unless valid_status
    end
  end
end
