# frozen_string_literal: true
module IntelligentAssignment
  module Policies
    class Preview < Base
      FILTERS = %w(sla_in_business_hour workspace_id group_id).freeze

      attr_reader :item, :params

      def initialize(item: nil, params: nil, options: {})
        @item = item
        @params = params
        super(validator: options[:validator], delegator: options[:delegator])
      end

      def call
        return false if invalid_params? || invalid_db_data?
        populate_response
      end

      private

      def ticket
        @ticket ||= Account.current.tickets.permissible(User.current).find_by(display_id: params[:ticket_id])
      end

      def populate_response
        suggestion_service = IntelligentAssignment::Public::AgentSuggestionPreviewService.new(
          workspace: ticket.workspace,
          entity: ticket,
          policy: item,
          blueprint: Ticket::TicketBlueprint,
          filters: FILTERS
        )

        @response = suggestion_service.call
        success(response: @response)
      end

      def action
        :preview
      end
    end
  end
end
