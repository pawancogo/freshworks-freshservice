# frozen_string_literal: true
module Helpdesk
  class MlSimilarTicketSuggestion
    def initialize(args)
      @args = args
      @ml_response = @args[:ml_response].with_indifferent_access
      @ticket_id = @args[:ticket_id]
      @agent_id = @args[:current_user_id]
      @acl_applied = @args[:acl_applied].with_indifferent_access
    end

    def call
      Account.current.users.find_by(id: @agent_id).make_current
      ticket.safe_send(:push_to_central_v2, similar_ticket_event_params) if ticket
    end

    private

    def similar_ticket_event_params
      ticket.collect_properties_v2.merge!(
        central_properties: model_properties,
        payload_type: 'similar_ticket_suggestion'
      )
    end

    def model_properties
      {
        id: @ticket_id,
        agent_id: @agent_id,
        suggested_tickets: suggested_tickets,
        acl_applied_tickets: acl_applied_tickets
      }
    end

    def suggested_tickets
      {
        resolved: process_suggested_ticket_ids(@ml_response[:resolved_similar_tickets]),
        unresolved: process_suggested_ticket_ids(@ml_response[:unresolved_similar_tickets])
      }
    end

    def acl_applied_tickets
      {
        resolved: ticket_ids(@acl_applied[:resolved]),
        unresolved: ticket_ids(@acl_applied[:unresolved])
      }
    end

    # To Do: Remove the check process_suggested_ticket_ids once Freddy stops suggesting input ticket_id as suggested_similar_tickets.
    def process_suggested_ticket_ids(ticket_hsh)
      ticket_hsh.reject { |hsh| hsh['ticket_id'].to_i == @ticket_id }
                .sort_by { |hsh| -hsh['score'] }
                .map { |hsh| hsh['ticket_id'].to_i }
    end

    def ticket
      @_ticket ||= Account.current.tickets.find_by(id: @ticket_id)
    end

    def ticket_ids(display_ids)
      Account.current.tickets.where(display_id: display_ids).map(&:id)
    end
  end
end
