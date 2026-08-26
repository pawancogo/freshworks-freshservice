# frozen_string_literal: true
module Itil
  class MultiAssociationValidation
    ASSOCIATION_VALIDATORS = {
      helpdesk_ticket: ::Ticket::ItilAssociation::Validator,
      helpdesk_ticket_cause: ::Ticket::ItilAssociation::Validator,
      itil_change: ::Change::ItilAssociation::Validator,
      itil_change_cause: ::Change::ItilAssociation::Validator,
      itil_problem: ::Problem::ItilAssociation::Validator,
      journey_request: ::Ticket::ItilAssociation::Validator
    }
    attr_accessor :items, :item_type, :item_column, :current_user, :validation_handler

    delegate :valid?, :permitted_items, to: :validation_handler

    # items - objects to validate. Array of values (id/display_id) based on the item_column that is passed.
    # item_type - type of the item to validate (helpdesk_ticket, helpdesk_ticket_cause, itil_change, itil_change_cause, itil_problem)
    # item_column - column which needs to be loaded as part of where condition
    # current_user - User object to apply permissible checks
    def initialize(items:, item_type:, item_column: :id, current_user: User.current)
      @items = Array(items).map!(&:to_i)
      @item_type = item_type
      @item_column = item_column
      @current_user = current_user
    end

    def validation_handler
      @validation_handler ||= Object.const_get("#{ASSOCIATION_VALIDATORS[item_type.to_sym]}").new(items: items, current_user: current_user, item_column: item_column)
    end
  end
end
