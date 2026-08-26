# frozen_string_literal: true

module Ticket
  class SuggestAgentController < Ticket::ApplicationController
    include Ticket::TicketObjectLoader

    before_action :load_object, only: [:suggest]

    def suggest
      service = Ticket::AgentSuggestionService.new(
        workspace: @item.workspace,
        entity: @item
        )
      @response_data = service.call
      render_data(@response_data, status: :ok)
    end
  end
end
