# frozen_string_literal: true
module Itil
  class MultiAssociationService < ApplicationService
    ASSOCIATION_HANDLERS = {
      helpdesk_ticket: ::Ticket::ItilAssociation::Handler,
      helpdesk_ticket_cause: ::Ticket::ItilAssociation::Handler,
      itil_change: ::Change::ItilAssociation::Handler,
      itil_change_cause: ::Change::ItilAssociation::Handler,
      itil_problem: ::Problem::ItilAssociation::Handler,
      itil_release: ::Release::ItilAssociation::Handler,
      journey_request: ::Ticket::ItilAssociation::Handler
    }
    attr_accessor :base_item, :associated_items, :associated_item_type, :action

    # base_item - Item to which the associations are to be mapped. AR object
    # associated_items - ID's of the items to be associated
    # associated_item_type - Type of the associated items
    # action - link/unlink
    def initialize(base_item:, associated_items:, associated_item_type:, action:)
      @base_item = base_item
      @associated_items = Array(associated_items)
      @associated_item_type = associated_item_type
      @action = action
    end

    def call
      case action.to_sym
      when :link
        primary_handler.link_association
      when :unlink
        primary_handler.unlink_association
      end
    end

    def primary_handler
      @primary_handler ||= Object.const_get("#{ASSOCIATION_HANDLERS[base_item.class.name.parameterize('_').to_sym]}").new(base_item: base_item, associated_items: associated_items, associated_item_type: associated_item_type)
    end
  end
end
