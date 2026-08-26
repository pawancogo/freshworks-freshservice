# frozen_string_literal: true
module Itil
  class TicketTaskFieldsController < Task::ApplicationController
    include Task::ItTaskFieldsConcern

    private

    # Overridden
    def parent_module
      :ticket
    end
  end
end
