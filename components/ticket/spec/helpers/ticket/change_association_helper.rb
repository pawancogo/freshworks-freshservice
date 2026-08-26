# frozen_string_literal: true
require(Rails.root.join('spec/support/itil/modules_association_helper.rb'))
module Ticket
  module ChangeAssociationHelper
    include Itil::ModulesAssociationHelper
    def link_change(ticket, change)
      map_itil_records(ticket, change.id, :change, :link)
    end

    def link_change_cause(ticket, change_cause)
      map_itil_records(ticket, change_cause.id, :change_cause, :link)
    end

    def unlink_change(ticket, change)
      map_itil_records(ticket, change.id, :change, :unlink)
    end

    def unlink_change_cause(ticket, change_cause)
      map_itil_records(ticket, change_cause.id, :change_cause, :unlink)
    end

    def last_ticket_display_id
      @account.tickets.last.display_id
    end

    def invalid_ticket_display_id
      last_ticket_display_id + Faker::Number.number(digits: 3).to_i
    end

    def last_change_display_id
      @account.itil_changes.last.display_id
    end

    def invalid_change_display_id
      last_change_display_id + Faker::Number.number(digits: 3).to_i
    end

    def link_change_param
      {type: Ticket::ChangeConstants::LINK, change_type: Ticket::ChangeConstants::CHANGE_TYPE}
    end

    def link_change_cause_param
      {type: Ticket::ChangeConstants::LINK, change_type: Ticket::ChangeConstants::CHANGE_CAUSE_TYPE}
    end
  end
end
